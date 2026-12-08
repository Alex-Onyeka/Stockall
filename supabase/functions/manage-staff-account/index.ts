import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const STAFF_PIN_SECRET =
  Deno.env.get("STAFF_PIN_SECRET") || SUPABASE_SERVICE_ROLE_KEY;

const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function deriveStaffPassword(userId: string, pin: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(STAFF_PIN_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(`${userId}:${pin}`));
  const hex = Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
  return `Stk!${hex.slice(0, 28)}`;
}

async function verifyCallerInShop(shopId: number, callerId: string) {
  const { data: shop, error } = await supabaseAdmin
    .from("shops")
    .select("shop_id, user_id, employees")
    .eq("shop_id", shopId)
    .maybeSingle();

  if (error || !shop) return null;
  const employees: string[] = Array.isArray(shop.employees)
    ? shop.employees.map(String)
    : [];
  const inShop = shop.user_id === callerId || employees.includes(callerId);
  return inShop ? { shop, employees } : null;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace(/^Bearer\s+/i, "").trim();
    if (!token) {
      return jsonResponse({ ok: false, code: "unauthorized", error: "Missing authorization token." }, 401);
    }

    const { data: callerData, error: callerErr } = await supabaseAdmin.auth.getUser(token);
    if (callerErr || !callerData?.user) {
      return jsonResponse({ ok: false, code: "unauthorized", error: "Invalid session." }, 401);
    }
    const callerId = callerData.user.id;

    const body = await req.json();
    const action = String(body.action ?? "").trim();
    const targetUserId = String(body.target_user_id ?? "").trim();

    if (!action || !targetUserId) {
      return jsonResponse({ ok: false, code: "missing_fields", error: "Action and target_user_id are required." }, 400);
    }

    const { data: targetUser, error: targetErr } = await supabaseAdmin
      .from("users")
      .select("*")
      .eq("user_id", targetUserId)
      .maybeSingle();

    if (targetErr || !targetUser) {
      return jsonResponse({ ok: false, code: "user_not_found", error: "Staff account not found." }, 404);
    }

    if (action === "change_pin") {
      const newPin = String(body.new_pin ?? "").trim();
      if (!/^\d{4}$/.test(newPin)) {
        return jsonResponse({ ok: false, code: "invalid_pin", error: "PIN must be 4 digits." }, 400);
      }

      const isSelf = callerId === targetUserId;
      if (!isSelf) {
        const shopId = Number(body.shop_id);
        const shopCtx = shopId ? await verifyCallerInShop(shopId, callerId) : null;
        if (!shopCtx || (!shopCtx.employees.includes(targetUserId) && shopCtx.shop.user_id !== targetUserId)) {
          return jsonResponse({ ok: false, code: "forbidden", error: "Not authorized to change this user's PIN." }, 403);
        }
      }

      // If this is a PIN-only staff account, sync the underlying auth.users password
      if (targetUser.is_staff_account === true) {
        const derivedPassword = await deriveStaffPassword(targetUserId, newPin);
        const { error: authUpdErr } = await supabaseAdmin.auth.admin.updateUserById(
          targetUserId,
          { password: derivedPassword }
        );
        if (authUpdErr) {
          return jsonResponse({ ok: false, code: "auth_update_failed", error: authUpdErr.message }, 500);
        }
      }

      const { error: dbUpdErr } = await supabaseAdmin
        .from("users")
        .update({
          pin: newPin,
          failed_pin_attempts: 0,
          pin_locked_until: null,
        })
        .eq("user_id", targetUserId);

      if (dbUpdErr) {
        return jsonResponse({ ok: false, code: "db_update_failed", error: dbUpdErr.message }, 500);
      }

      return jsonResponse({ ok: true, message: "PIN updated successfully." });
    }

    if (action === "set_active") {
      const shopId = Number(body.shop_id);
      const isActive = Boolean(body.is_active);
      if (!shopId) {
        return jsonResponse({ ok: false, code: "missing_fields", error: "shop_id is required." }, 400);
      }
      if (targetUserId === callerId) {
        return jsonResponse({ ok: false, code: "forbidden", error: "You cannot suspend your own account." }, 400);
      }

      const shopCtx = await verifyCallerInShop(shopId, callerId);
      if (!shopCtx || !shopCtx.employees.includes(targetUserId)) {
        return jsonResponse({ ok: false, code: "forbidden", error: "Not authorized to manage this staff." }, 403);
      }

      const { error: updErr } = await supabaseAdmin
        .from("users")
        .update({ is_active: isActive })
        .eq("user_id", targetUserId);

      if (updErr) {
        return jsonResponse({ ok: false, code: "db_update_failed", error: updErr.message }, 500);
      }

      return jsonResponse({ ok: true, is_active: isActive });
    }

    if (action === "delete_staff") {
      const shopId = Number(body.shop_id);
      if (!shopId) {
        return jsonResponse({ ok: false, code: "missing_fields", error: "shop_id is required." }, 400);
      }
      if (targetUserId === callerId) {
        return jsonResponse({ ok: false, code: "forbidden", error: "You cannot delete your own account here." }, 400);
      }

      const shopCtx = await verifyCallerInShop(shopId, callerId);
      if (!shopCtx || shopCtx.shop.user_id === targetUserId) {
        return jsonResponse({ ok: false, code: "forbidden", error: "Not authorized to delete this staff." }, 403);
      }

      const updatedEmployees = shopCtx.employees.filter((id) => id !== targetUserId);
      const { error: shopErr } = await supabaseAdmin
        .from("shops")
        .update({ employees: updatedEmployees })
        .eq("shop_id", shopId);

      if (shopErr) {
        return jsonResponse({ ok: false, code: "shop_update_failed", error: shopErr.message }, 500);
      }

      // Delete both the users row and auth account for PIN-created staff
      const isPinStaff =
        targetUser.is_staff_account === true ||
        (Boolean(targetUser.username) && !targetUser.email);
      if (isPinStaff) {
        const { error: delUserErr } = await supabaseAdmin
          .from("users")
          .delete()
          .eq("user_id", targetUserId);

        if (delUserErr) {
          return jsonResponse({
            ok: false,
            code: "user_delete_failed",
            error: delUserErr.message,
          }, 500);
        }

        const { error: authDelErr } =
          await supabaseAdmin.auth.admin.deleteUser(targetUserId);
        if (authDelErr && !authDelErr.message.toLowerCase().includes("not found")) {
          return jsonResponse({
            ok: false,
            code: "auth_delete_failed",
            error: authDelErr.message,
          }, 500);
        }
      }

      return jsonResponse({ ok: true, message: "Staff removed successfully." });
    }

    return jsonResponse({ ok: false, code: "unknown_action", error: `Unsupported action: ${action}` }, 400);
  } catch (err) {
    return jsonResponse({
      ok: false,
      code: "server_error",
      error: err instanceof Error ? err.message : String(err),
    }, 500);
  }
});
