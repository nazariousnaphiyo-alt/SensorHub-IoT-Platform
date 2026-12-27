import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "https://sensorhub-neon.vercel.app",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: cors });
}

function numeric(value: unknown): value is number {
  return value !== null && value !== undefined && value !== "" && Number.isFinite(Number(value));
}

function summarize(values: number[]) {
  if (!values.length) return { count: 0, mean: null, min: null, max: null, standard_deviation: null, outliers_3sigma: 0 };
  const mean = values.reduce((a, b) => a + b, 0) / values.length;
  const variance = values.reduce((a, b) => a + (b - mean) ** 2, 0) / values.length;
  const sd = Math.sqrt(variance);
  return { count: values.length, mean, min: Math.min(...values), max: Math.max(...values), standard_deviation: sd, outliers_3sigma: sd ? values.filter(v => Math.abs(v - mean) > 3 * sd).length : 0 };
}

function slopePerHour(points: Array<{ t: number; v: number }>) {
  if (points.length < 2) return null;
  const x = points.map(p => (p.t - points[0].t) / 3600000), y = points.map(p => p.v);
  const mx = x.reduce((a, b) => a + b, 0) / x.length, my = y.reduce((a, b) => a + b, 0) / y.length;
  const den = x.reduce((a, v) => a + (v - mx) ** 2, 0);
  return den ? x.reduce((a, v, i) => a + (v - mx) * (y[i] - my), 0) / den : 0;
}

function pearson(a: number[], b: number[]) {
  if (a.length !== b.length || a.length < 3) return null;
  const ma = a.reduce((x, y) => x + y, 0) / a.length, mb = b.reduce((x, y) => x + y, 0) / b.length;
  const da = a.map(x => x - ma), db = b.map(x => x - mb);
  const den = Math.sqrt(da.reduce((x, y) => x + y * y, 0) * db.reduce((x, y) => x + y * y, 0));
  return den ? da.reduce((x, y, i) => x + y * db[i], 0) / den : null;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return response({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization") || "";
  const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!token) return response({ error: "A signed-in user session is required." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || (() => {
    const keys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
    return keys ? JSON.parse(keys).default : "";
  })();
  const secretKeys = Deno.env.get("SUPABASE_SECRET_KEYS");
  // Prefer the legacy JWT service-role key for supabase-js compatibility.
  // New non-JWT secret keys should be consumed through @supabase/server.
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || (secretKeys ? JSON.parse(secretKeys).default : "");
  if (!supabaseUrl || !anonKey || !serviceKey) return response({ error: "Server authentication configuration is incomplete." }, 500);

  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: "Bearer " + token } }, auth: { persistSession: false, autoRefreshToken: false } });
  const adminClient = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await adminClient.auth.getUser(token);
  if (authError || !authData.user) return response({ error: "Your session is invalid or expired." }, 401);

  let jobId: string;
  try { jobId = String((await req.json()).job_id || ""); }
  catch { return response({ error: "Request body must be valid JSON." }, 400); }
  if (!/^[0-9a-f-]{36}$/i.test(jobId)) return response({ error: "A valid analysis job ID is required." }, 400);

  const { data: job, error: jobError } = await userClient.from("analysis_jobs").select("*").eq("id", jobId).single();
  if (jobError || !job) return response({ error: "Analysis job not found or access denied." }, 404);
  if (job.requested_by !== authData.user.id) return response({ error: "Only the user who requested this job can run it." }, 403);
  if (!job.device_id) return response({ error: "Select a device before running analysis." }, 400);
  const { data: device, error: deviceError } = await userClient.from("devices").select("id,organization_id,project_id").eq("id", job.device_id).single();
  if (deviceError || !device || device.organization_id !== job.organization_id || device.project_id !== job.project_id) return response({ error: "Device does not belong to this workspace and project." }, 403);
  const { data: project, error: projectError } = await userClient.from("projects").select("analysis_enabled,analysis_config").eq("id", job.project_id).single();
  if (projectError || !project?.analysis_enabled) return response({ error: "Analysis is not enabled for this project." }, 403);
  if (job.status !== "queued") return response({ error: "This job is not queued.", status: job.status }, 409);

  await adminClient.from("analysis_jobs").update({ status: "running", started_at: new Date().toISOString(), error_message: null }).eq("id", jobId);
  try {
    const start = job.time_window_start || new Date(Date.now() - 24 * 3600000).toISOString();
    const end = job.time_window_end || new Date().toISOString();
    const { data: readings, error: readingsError } = await adminClient.from("sensor_readings").select("recorded_at,temperature,humidity,pressure,battery_voltage,signal_strength,metrics").eq("device_id", job.device_id).gte("recorded_at", start).lte("recorded_at", end).order("recorded_at", { ascending: true }).limit(5000);
    if (readingsError) throw readingsError;
    const rows = readings || [];
    if (!rows.length) throw new Error("No readings were found in the selected time window.");

    const channels: Record<string, Array<{ t: number; v: number }>> = {};
    for (const row of rows) {
      const t = new Date(row.recorded_at).getTime();
      for (const key of ["temperature", "humidity", "pressure", "battery_voltage", "signal_strength"]) if (numeric(row[key])) (channels[key] ||= []).push({ t, v: Number(row[key]) });
      if (row.metrics && typeof row.metrics === "object" && !Array.isArray(row.metrics)) for (const [key, value] of Object.entries(row.metrics)) if (!["temperature", "humidity", "pressure", "battery_voltage", "signal_strength"].includes(key) && numeric(value) && /^[a-zA-Z][a-zA-Z0-9_]{0,39}$/.test(key)) (channels[key] ||= []).push({ t, v: Number(value) });
    }
    const names = Object.keys(channels), stats = Object.fromEntries(names.map(name => [name, summarize(channels[name].map(p => p.v))]));
    const allowedModules = new Set(["trend", "stability", "anomaly", "rolling-average", "correlation", "reporting"]);
    const requested = Array.isArray(job.modules) && job.modules.length ? job.modules.filter((module: string) => allowedModules.has(module)) : ["trend", "stability", "anomaly", "rolling-average"];
    if (!requested.length) throw new Error("The analysis job does not contain any supported modules.");
    const output: Record<string, unknown> = {};
    for (const module of requested) {
      if (module === "stability") output[module] = Object.fromEntries(names.map(name => { const st = stats[name] as ReturnType<typeof summarize>; return [name, { ...st, coefficient_of_variation_percent: st.mean ? Number(st.standard_deviation) / Math.abs(Number(st.mean)) * 100 : null }]; }));
      else if (module === "trend") output[module] = Object.fromEntries(names.map(name => [name, { slope_per_hour: slopePerHour(channels[name]), sample_count: channels[name].length }]));
      else if (module === "anomaly") output[module] = Object.fromEntries(names.map(name => { const st = stats[name] as ReturnType<typeof summarize>, sd = Number(st.standard_deviation || 0), mean = Number(st.mean || 0); return [name, channels[name].flatMap(p => sd && Math.abs(p.v - mean) > 3 * sd ? [{ recorded_at: new Date(p.t).toISOString(), value: p.v, z_score: (p.v - mean) / sd }] : [])]; }));
      else if (module === "rolling-average") output[module] = Object.fromEntries(names.map(name => { const points = channels[name], n = Math.min(10, points.length); return [name, points.map((p, i) => { const slice = points.slice(Math.max(0, i - n + 1), i + 1); return { recorded_at: new Date(p.t).toISOString(), average: slice.reduce((a, b) => a + b.v, 0) / slice.length }; })]; }));
      else if (module === "correlation") { const pairs: Record<string, number | null> = {}; for (let i = 0; i < names.length; i++) for (let j = i + 1; j < names.length; j++) { const a = channels[names[i]], b = channels[names[j]]; if (a.length === b.length && a.every((p, k) => p.t === b[k].t)) pairs[names[i] + "__" + names[j]] = pearson(a.map(p => p.v), b.map(p => p.v)); } output[module] = pairs; }
      else if (module === "reporting") output[module] = { readings: rows.length, channels: names, window_start: start, window_end: end, statistics: stats };
      else output[module] = { message: "Module is not implemented in this worker.", available_channels: names };
    }

    const inserts = Object.entries(output).map(([module, result]) => ({ job_id: jobId, organization_id: job.organization_id, project_id: job.project_id, device_id: job.device_id, module, result, summary: rows.length + " readings analysed across " + names.length + " numeric channels." }));
    const { error: insertError } = await adminClient.from("analysis_results").insert(inserts);
    if (insertError) throw insertError;
    await adminClient.from("analysis_jobs").update({ status: "completed", completed_at: new Date().toISOString(), algorithm_version: "sensorhub-analysis-1.0" }).eq("id", jobId);
    return response({ ok: true, job_id: jobId, readings_analysed: rows.length, channels: names, results: output });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Analysis failed.";
    await adminClient.from("analysis_jobs").update({ status: "failed", completed_at: new Date().toISOString(), error_message: message.slice(0, 1000) }).eq("id", jobId);
    return response({ error: message }, 500);
  }
});