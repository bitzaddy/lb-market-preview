import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, admin } = await requireUser(req);
    const body = await req.json();
    if (!body.task_id) return json({ error: "Task is required" }, 400);

    const { data: premium } = await admin.from("membership_subscriptions")
      .select("id").eq("user_id", user.id).eq("plan", "premium")
      .eq("status", "active").gt("ends_at", new Date().toISOString()).limit(1);
    if (premium?.length) return json({ error: "Premium members already receive included benefits without promotional tasks" }, 403);

    const { data: task, error: taskError } = await admin.from("reward_tasks")
      .select("id,title,status,starts_at,ends_at").eq("id", body.task_id).eq("status", "active").single();
    if (taskError || !task) return json({ error: "Task is not available" }, 404);
    const now = Date.now();
    if ((task.starts_at && new Date(task.starts_at).getTime() > now) ||
        (task.ends_at && new Date(task.ends_at).getTime() < now)) {
      return json({ error: "Task is outside its active period" }, 409);
    }

    const { data, error } = await admin.from("reward_task_completions").insert({
      task_id: task.id,
      user_id: user.id,
      completion_status: "submitted",
      evidence_reference: typeof body.evidence_reference === "string" ? body.evidence_reference.slice(0,500) : null,
    }).select("id,completion_status,submitted_at").single();
    if (error?.code === "23505") return json({ error: "You have already submitted this task" }, 409);
    if (error) throw error;
    return json({ completion: data }, 201);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to submit task" }, 400);
  }
});
