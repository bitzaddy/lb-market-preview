import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, role, verificationStatus, admin } = await requireUser(req);
    const body = await req.json();
    const listingId = String(body.listing_id ?? "");
    const decision = String(body.decision ?? "");
    if (!listingId || !["submit", "publish", "reject"].includes(decision)) {
      return json({ error: "Invalid listing or decision" }, 400);
    }
    const { data: listing, error: readError } = await admin.from("listings")
      .select("id,user_id,status").eq("id", listingId).single();
    if (readError || !listing) return json({ error: "Listing not found" }, 404);

    if (decision === "submit") {
      if (listing.user_id !== user.id) return json({ error: "You can only submit your own advert" }, 403);
      if (verificationStatus !== "approved") return json({ error: "Identity verification must be approved before advert review" }, 403);
      if (!["draft", "rejected"].includes(listing.status)) return json({ error: "This advert cannot be submitted from its current status" }, 409);
      const { data, error } = await admin.from("listings")
        .update({ status: "pending_review", moderation_note: null })
        .eq("id", listingId).select("id,status").single();
      if (error) throw error;
      return json({ listing: data });
    }

    if (role !== "admin") return json({ error: "Administrator access required" }, 403);
    if (listing.status !== "pending_review") return json({ error: "Only adverts awaiting review can be moderated" }, 409);
    const update = decision === "publish"
      ? { status: "published", published_at: new Date().toISOString(), moderation_note: null }
      : { status: "rejected", moderation_note: String(body.moderation_note ?? "Please review and correct your advert").slice(0,1000) };
    const { data, error } = await admin.from("listings")
      .update(update).eq("id", listingId).select("id,status,published_at,moderation_note").single();
    if (error) throw error;
    return json({ listing: data });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to process advert" }, 400);
  }
});
