import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

const statuses = ["new", "awaiting_contact", "contacted", "follow_up", "converted", "unsuccessful"];
const activities = ["call", "whatsapp", "email", "note", "status_change", "follow_up"];

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, role, admin } = await requireUser(req);
    if (!["sales", "admin"].includes(role)) return json({ error: "Sales team access required" }, 403);
    const body = await req.json();
    if (!body.lead_id || !["claim", "update", "log_activity", "assign"].includes(body.action)) {
      return json({ error: "Invalid lead action" }, 400);
    }

    const { data: lead, error: leadError } = await admin.from("sales_leads")
      .select("id,assigned_to,lead_status").eq("id", body.lead_id).single();
    if (leadError || !lead) return json({ error: "Lead not found" }, 404);

    if (body.action === "claim") {
      if (lead.assigned_to && lead.assigned_to !== user.id && role !== "admin") {
        return json({ error: "Lead is already assigned" }, 409);
      }
      const { data, error } = await admin.from("sales_leads")
        .update({ assigned_to: user.id, lead_status: "awaiting_contact" })
        .eq("id", lead.id).select("id,assigned_to,lead_status").single();
      if (error) throw error;
      return json({ lead: data });
    }

    if (body.action === "assign") {
      if (role !== "admin" || !body.assigned_to) return json({ error: "Only administrators can assign leads to staff" }, 403);
      const { data: staff, error: staffError } = await admin.from("profiles")
        .select("id,role").eq("id", body.assigned_to).single();
      if (staffError || !staff || !["sales", "admin"].includes(staff.role)) {
        return json({ error: "Selected assignee is not an authorised staff member" }, 400);
      }
      const { data, error } = await admin.from("sales_leads")
        .update({ assigned_to: staff.id, lead_status: "awaiting_contact" })
        .eq("id", lead.id).select("id,assigned_to,lead_status").single();
      if (error) throw error;
      return json({ lead: data });
    }

    if (role === "sales" && lead.assigned_to !== user.id) return json({ error: "Claim this lead before updating it" }, 403);

    if (body.action === "update") {
      if (!statuses.includes(body.lead_status)) return json({ error: "Invalid lead status" }, 400);
      const { data, error } = await admin.from("sales_leads").update({
        lead_status: body.lead_status,
        next_follow_up_at: body.next_follow_up_at ?? null,
      }).eq("id", lead.id).select("id,lead_status,next_follow_up_at").single();
      if (error) throw error;
      return json({ lead: data });
    }

    if (!activities.includes(body.activity_type)) return json({ error: "Invalid activity type" }, 400);
    const { data, error } = await admin.from("sales_lead_activities").insert({
      lead_id: lead.id,
      actor_id: user.id,
      activity_type: body.activity_type,
      outcome: typeof body.outcome === "string" ? body.outcome.slice(0,200) : null,
      notes: typeof body.notes === "string" ? body.notes.slice(0,2000) : null,
    }).select("id,activity_type,outcome,created_at").single();
    if (error) throw error;
    return json({ activity: data }, 201);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to update sales lead" }, 400);
  }
});
