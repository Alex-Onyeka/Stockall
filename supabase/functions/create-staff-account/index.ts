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
    const {
      shop_id,
      name,
      last_name = null,
      username,
      pin,
      role,
      phone = null,
      department_uuids = [],
      department_uuid = null,
      department_name = null,
      access = [],
    } = body;

    const cleanName = String(name ?? "").trim();
    const cleanUsername = String(username ?? "").trim().toLowerCase();
    const cleanPin = String(pin ?? "").trim();
    const cleanRole = String(role ?? "").trim();
    const cleanShopId = Number(shop_id);

    if (!cleanShopId || !cleanName || !cleanUsername || !cleanPin || !cleanRole) {
      return jsonResponse({
        ok: false,
        code: "missing_fields",
        error: "Shop, name, username, PIN, and role are required.",
      }, 400);
    }

    if (!/^[a-z0-9._-]{3,30}$/.test(cleanUsername)) {
      return jsonResponse({
        ok: false,
        code: "invalid_username",
        error: "Username must be 3-30 characters (letters, numbers, ., _, or -).",
      }, 400);
    }

    if (!/^\d{4}$/.test(cleanPin)) {
      return jsonResponse({
        ok: false,
        code: "invalid_pin",
        error: "PIN must be exactly 4 digits.",
      }, 400);
    }

    // Verify shop exists and caller belongs to the shop
    const { data: shop, error: shopErr } = await supabaseAdmin
      .from("shops")
      .select("shop_id, user_id, employees")
      .eq("shop_id", cleanShopId)
      .maybeSingle();

    if (shopErr || !shop) {
      return jsonResponse({ ok: false, code: "shop_not_found", error: "Shop not found." }, 404);
    }

    const currentEmployees: string[] = Array.isArray(shop.employees)
      ? shop.employees.map(String)
      : [];
    const isAuthorized =
      shop.user_id === callerId || currentEmployees.includes(callerId);

    if (!isAuthorized) {
      return jsonResponse({
        ok: false,
        code: "forbidden",
        error: "You are not authorized to add staff to this shop.",
      }, 403);
    }

    // Check username availability (case-insensitive)
    const { data: existingUser } = await supabaseAdmin
      .from("users")
      .select("user_id")
      .ilike("username", cleanUsername)
      .maybeSingle();

    if (existingUser) {
      return jsonResponse({
        ok: false,
        code: "username_taken",
        error: `Username "${cleanUsername}" is already taken. Please choose another.`,
      }, 409);
    }

    // Pre-generate userId so we can derive deterministic password
    const newUserId = crypto.randomUUID();
    const syntheticEmail = `staff_${newUserId.replace(/-/g, "")}@staff.stockall.internal`;
    const derivedPassword = await deriveStaffPassword(newUserId, cleanPin);

    const { data: authCreated, error: authCreateErr } =
      await supabaseAdmin.auth.admin.createUser({
        id: newUserId,
        email: syntheticEmail,
        password: derivedPassword,
        email_confirm: true,
        user_metadata: {
          is_staff_account: true,
          username: cleanUsername,
          shop_id: cleanShopId,
        },
      });

    if (authCreateErr || !authCreated?.user) {
      return jsonResponse({
        ok: false,
        code: "auth_create_failed",
        error: authCreateErr?.message ?? "Failed to create staff auth account.",
      }, 500);
    }

    const userRow = {
      user_id: newUserId,
      auth_user_id: newUserId,
      name: cleanName,
      last_name: last_name ? String(last_name).trim() : null,
      username: cleanUsername,
      email: null,
      password: null,
      pin: cleanPin,
      phone: phone ? String(phone).trim() : null,
      role: cleanRole,
      department_uuids: Array.isArray(department_uuids) ? department_uuids : [],
      department_uuid: department_uuid ?? null,
      department_name: department_name ?? null,
      access: Array.isArray(access) ? access : [],
      is_staff_account: true,
      is_active: true,
      failed_pin_attempts: 0,
      pin_locked_until: null,
    };

    const { data: insertedUser, error: insertErr } = await supabaseAdmin
      .from("users")
      .insert(userRow)
      .select()
      .single();

    if (insertErr) {
      // Roll back auth user to avoid orphan
      await supabaseAdmin.auth.admin.deleteUser(newUserId);
      return jsonResponse({
        ok: false,
        code: "user_insert_failed",
        error: insertErr.message,
      }, 500);
    }

    if (!currentEmployees.includes(newUserId)) {
      const updatedEmployees = [...currentEmployees, newUserId];
      const { error: shopUpdateErr } = await supabaseAdmin
        .from("shops")
        .update({ employees: updatedEmployees })
        .eq("shop_id", cleanShopId);

      if (shopUpdateErr) {
        await supabaseAdmin.from("users").delete().eq("user_id", newUserId);
        await supabaseAdmin.auth.admin.deleteUser(newUserId);
        return jsonResponse({
          ok: false,
          code: "shop_update_failed",
          error: shopUpdateErr.message,
        }, 500);
      }
    }

    return jsonResponse({ ok: true, user: insertedUser }, 200);
  } catch (err) {
    return jsonResponse({
      ok: false,
      code: "server_error",
      error: err instanceof Error ? err.message : String(err),
    }, 500);
  }
});
