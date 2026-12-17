import { corsHeaders, json, requireUser, isOptions } from "../_shared/security.ts";

Deno.serve(async (req) => {
  if (isOptions(req)) return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const { user, role, admin } = await requireUser(req);
    if (role !== "admin") return json({ error: "Administrator access required" }, 403);
    const body = await req.json();
    if (!body.completion_id || !["verified", "rejected"].includes(body.decision)) {
      return json({ error: "Invalid task completion decision" }, 400);
    }
    const { data: completion, error: readError } = await admin.from("reward_task_completions")
      .select("id,user_id,task_id,completion_status").eq("id", body.completion_id).single();
    if (readError || !completion) return json({ error: "Task completion not found" }, 404);

    if (body.decision === "rejected") {
      if (completion.completion_status !== "submitted") return json({ error: "Completion has already been reviewed" }, 409);
      const { data, error } = await admin.from("reward_task_completions").update({
        completion_status: "rejected", verified_by: user.id, verified_at: new Date().toISOString(),
      }).eq("id", completion.id).eq("completion_status", "submitted")
        .select("id,completion_status").single();
      if (error) throw error;
      return json({ completion: data });
    }

    const { data: task, error: taskError } = await admin.from("reward_tasks")
      .select("id,reward_type,reward_payload").eq("id", completion.task_id).single();
    if (taskError || !task) throw new Error("Reward task not found");

    if (completion.completion_status === "submitted") {
      const { error } = await admin.from("reward_task_completions").update({
        completion_status: "verified", verified_by: user.id, verified_at: new Date().toISOString(),
      }).eq("id", completion.id).eq("completion_status", "submitted");
      if (error) throw error;
    } else if (completion.completion_status !== "verified") {
      return json({ error: "Rejected completion cannot be verified" }, 409);
    }

    const { error: rewardError } = await admin.from("reward_transactions").upsert({
      user_id: completion.user_id,
      reward_type: task.reward_type,
      source: "task",
      source_reference: completion.id,
      status: "earned",
      benefit_payload: task.reward_payload ?? {},
    }, { onConflict: "source,source_reference", ignoreDuplicates: true });
    if (rewardError) throw rewardError;
    return json({ completion_id: completion.id, reward_issued: true });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unable to review task completion" }, 400);
  }
});
