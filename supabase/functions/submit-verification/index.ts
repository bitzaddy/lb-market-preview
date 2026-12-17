import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, admin } = await requireUser(req);
    const body = await req.json();
    const allowed = ["nin_slip", "national_id", "passport", "drivers_licence", "voters_card", "cac_certificate", "other"];
    if (!allowed.includes(body.document_type) || typeof body.document_path !== "string") {
      return json({ error: "Invalid document type or path" }, 400);
    }
    const path = body.document_path as string;
    if (!path.startsWith(user.id + "/") || path.includes("..")) {
      return json({ error: "Document must be uploaded into your own private folder" }, 400);
    }
    // Confirm object metadata without downloading sensitive document bytes.
    const segments = path.split("/");
    if (segments.length !== 2 || !segments[1]) return json({ error: "Invalid private document path" }, 400);
    const { data: objects, error: storageError } = await admin.storage
      .from("identity-documents").list(user.id, { search: segments[1], limit: 100 });
    if (storageError || !objects?.some((object) => object.name === segments[1])) {
      return json({ error: "Private document upload not found" }, 400);
    }
    const { data, error } = await admin.from("advertiser_verifications").insert({
      user_id: user.id,
      document_type: body.document_type,
      document_path: path,
      representative_full_name: typeof body.representative_full_name === "string" ? body.representative_full_name.slice(0,160) : null,
      review_status: "pending",
    }).select("id,review_status,submitted_at").single();
    if (error) throw error;
    return json({ verification: data }, 201);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to submit verification" }, 400);
  }
});
