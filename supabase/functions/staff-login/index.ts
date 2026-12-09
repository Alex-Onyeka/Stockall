import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || SUPABASE_SERVICE_ROLE_KEY;
const STAFF_PIN_SECRET =
  Deno.env.get("STAFF_PIN_SECRET") || SUPABASE_SERVICE_ROLE_KEY;

const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
const supabaseAuth = createClient(SUPABASE_URL, SUPABASE_ANON_KEY);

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
    const body = await req.json();
    const cleanUsername = String(body.username ?? "").trim().toLowerCase();
    const cleanPin = String(body.pin ?? "").trim();

    if (!cleanUsername || !cleanPin) {
      return jsonResponse({
        ok: false,
        code: "missing_fields",
        error: "Username and 4-digit PIN are required.",
      }, 400);
    }

    if (!/^\d{4}$/.test(cleanPin)) {
      return jsonResponse({
        ok: false,
        code: "invalid_pin",
        error: "PIN must be 4 digits.",
      }, 400);
    }

    const { data: user, error: userErr } = await supabaseAdmin
      .from("users")
      .select("*")
      .ilike("username", cleanUsername)
      .maybeSingle();

    if (userErr || !user) {
      return jsonResponse({
        ok: false,
        code: "invalid_credentials",
        error: "Invalid username or PIN.",
      }, 401);
    }

    if (user.is_active === false) {
      return jsonResponse({
        ok: false,
        code: "account_suspended",
        error: "Your staff account has been suspended. Please contact your manager.",
      }, 403);
    }

    if (user.pin_locked_until) {
      const lockedUntil = new Date(user.pin_locked_until).getTime();
      if (!Number.isNaN(lockedUntil) && lockedUntil > Date.now()) {
        return jsonResponse({
          ok: false,
          code: "pin_locked",
          error: "Too many failed PIN attempts. Please wait a few minutes and try again.",
        }, 429);
      }
    }

    // Fetch synthetic email from auth.users
    const { data: authUserData, error: authLookupErr } =
      await supabaseAdmin.auth.admin.getUserById(user.user_id);

    if (authLookupErr || !authUserData?.user?.email) {
      return jsonResponse({
        ok: false,
        code: "auth_missing",
        error: "Staff authentication record not found. Contact your manager.",
      }, 404);
    }

    const derivedPassword = await deriveStaffPassword(user.user_id, cleanPin);

    const { data: signInData, error: signInErr } =
      await supabaseAuth.auth.signInWithPassword({
        email: authUserData.user.email,
        password: derivedPassword,
      });

    if (signInErr || !signInData?.session) {
      const attempts = Number(user.failed_pin_attempts ?? 0) + 1;
      const shouldLock = attempts >= 5;
      await supabaseAdmin
        .from("users")
        .update({
          failed_pin_attempts: attempts,
          pin_locked_until: shouldLock
            ? new Date(Date.now() + 10 * 60 * 1000).toISOString()
            : null,
        })
        .eq("user_id", user.user_id);

      return jsonResponse({
        ok: false,
        code: shouldLock ? "pin_locked" : "invalid_credentials",
        error: shouldLock
          ? "Too many failed PIN attempts. Account locked for 10 minutes."
          : "Invalid username or PIN.",
      }, shouldLock ? 429 : 401);
    }

    // Reset failed attempts on successful login
    if ((user.failed_pin_attempts ?? 0) > 0 || user.pin_locked_until) {
      await supabaseAdmin
        .from("users")
        .update({ failed_pin_attempts: 0, pin_locked_until: null })
        .eq("user_id", user.user_id);
    }

    return jsonResponse({
      ok: true,
      session: signInData.session,
      user: {
        ...user,
        failed_pin_attempts: 0,
        pin_locked_until: null,
      },
    }, 200);
  } catch (err) {
    return jsonResponse({
      ok: false,
      code: "server_error",
      error: err instanceof Error ? err.message : String(err),
    }, 500);
  }
});
