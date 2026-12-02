// GET /api/health — فحص صحة للمراقبة الخارجية (UptimeRobot / BetterStack)
const C = require('./_lib/common');
module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  const t0 = Date.now();
  let db = 'unknown';
  try {
    const r = await fetch(`${C.SUPABASE_URL}/rest/v1/requests?select=id&limit=1`, {
      headers: { apikey: C.ANON_KEY, Authorization: `Bearer ${C.ANON_KEY}` },
      signal: AbortSignal.timeout ? AbortSignal.timeout(4000) : undefined,
    });
    db = r.ok ? 'ok' : 'error:' + r.status;
  } catch (e) { db = 'error'; }
  const ok = db === 'ok';
  res.status(ok ? 200 : 503).json({
    status: ok ? 'ok' : 'degraded',
    db,
    storage_configured: !!(process.env.R2_ENDPOINT && process.env.R2_PUBLIC_URL),
    service_key_configured: !!C.SERVICE_KEY,
    latency_ms: Date.now() - t0,
    time: new Date().toISOString(),
  });
};
