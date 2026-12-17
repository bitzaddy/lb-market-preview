import { createClient, SupabaseClient, User } from "npm:@supabase/supabase-js@2";

export const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") ?? "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

export function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing required environment variable: ${name}`);
  return value;
}

export function serviceClient(): SupabaseClient {
  return createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function requireUser(req: Request): Promise<{
  user: User;
  role: string;
  verificationStatus: string;
  admin: SupabaseClient;
}> {
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) throw new Error("Authentication required");
  const url = env("SUPABASE_URL");
  const anon = env("SUPABASE_ANON_KEY");
  const userClient = createClient(url, anon, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await userClient.auth.getUser();
  if (error || !data.user) throw new Error("Invalid or expired session");
  const admin = serviceClient();
  const { data: profile, error: profileError } = await admin
    .from("profiles")
    .select("role,verification_status")
    .eq("id", data.user.id)
    .single();
  if (profileError || !profile) throw new Error("Advertiser profile not found");
  return {
    user: data.user,
    role: profile.role,
    verificationStatus: profile.verification_status,
    admin,
  };
}

export function isOptions(req: Request) {
  return req.method === "OPTIONS";
}
