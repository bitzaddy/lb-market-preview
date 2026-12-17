import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, role, admin } = await requireUser(req);
    if (role !== "admin") return json({ error: "Administrator access required" }, 403);
    const body = await req.json();
    if (!body.verification_id || !["approved", "rejected"].includes(body.review_status)) {
      return json({ error: "Invalid verification decision" }, 400);
    }
    const { data, error } = await admin.from("advertiser_verifications").update({
      review_status: body.review_status,
      reviewer_id: user.id,
      review_note: String(body.review_note ?? "").slice(0,1000),
      reviewed_at: new Date().toISOString(),
    }).eq("id", body.verification_id).eq("review_status", "pending")
      .select("id,user_id,review_status,reviewed_at").single();
    if (error) throw error;
    return json({ verification: data });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to review verification" }, 400);
  }
});
