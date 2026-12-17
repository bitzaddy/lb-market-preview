import { corsHeaders, json, serviceClient, isOptions } from "../_shared/security.ts";

const eventTypes = ["view", "open", "whatsapp_click", "phone_click", "share"];
const sources = ["facebook", "instagram", "tiktok", "google", "whatsapp", "direct", "organic", "referral", "other"];

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const body = await req.json();
    if (!body.listing_id || !eventTypes.includes(body.event_type)) return json({ error: "Invalid event" }, 400);
    const source = sources.includes(body.source) ? body.source : "other";
    const sessionKey = typeof body.session_key === "string" && /^[a-f0-9-]{16,64}$/i.test(body.session_key)
      ? body.session_key : null;
    const db = serviceClient();
    const { data: listing, error: listingError } = await db.from("listings")
      .select("id").eq("id", body.listing_id).eq("status", "published").maybeSingle();
    if (listingError) throw listingError;
    if (!listing) return json({ error: "Published listing not found" }, 404);
    // Apply provider-level rate limiting/CAPTCHA before production traffic.
    // Never trust client-supplied prices, user IDs, or advertiser IDs for analytics.
    const { error } = await db.from("listing_events").insert({
      listing_id: listing.id,
      event_type: body.event_type,
      source,
      session_key: sessionKey,
    });
    if (error) throw error;
    return json({ recorded: true }, 202);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to record event" }, 400);
  }
});
