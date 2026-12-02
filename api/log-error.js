// POST /api/log-error — استقبال أخطاء المتصفح بدل الكتابة المباشرة على error_logs
// يحدّ المعدل (20/دقيقة لكل IP) ويقصّ الحقول ويُنظّف السجلات القديمة انتهازياً.
const C = require('./_lib/common');

module.exports = async (req, res) => {
  C.cors(req, res);
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method !== 'POST') { res.setHeader('Allow', 'POST'); return res.status(405).json({ error: 'Method not allowed' }); }
  const ip = C.clientIp(req);
  try {
    if (!(await C.rateLimit('log-error:' + ip, 20, 60))) return res.status(429).json({ error: 'rate limited' });
    const b = await C.readJson(req, 16 * 1024);
    const row = {
      message: C.str(b.message, 2000),
      stack: C.str(b.stack, 4000),
      page_url: C.str(b.page_url, 500),
      user_agent: C.str(req.headers['user-agent'], 300),
    };
    const user = await C.verifyUser(req);
    if (user) row.user_id = user.id;
    if (!C.SERVICE_KEY) { C.log('warn', 'log-error.no-service-key', row); return res.status(202).json({ ok: true, stored: false }); }
    const r = await fetch(`${C.SUPABASE_URL}/rest/v1/error_logs`, {
      method: 'POST',
      headers: { apikey: C.SERVICE_KEY, Authorization: `Bearer ${C.SERVICE_KEY}`, 'Content-Type': 'application/json', Prefer: 'return=minimal' },
      body: JSON.stringify(row),
    });
    if (!r.ok) { C.log('error', 'log-error.insert-failed', { status: r.status }); return res.status(502).json({ error: 'store failed' }); }
    // تنظيف انتهازي (≈1% من الطلبات): حذف ما هو أقدم من 30 يوماً
    if (Math.random() < 0.01) {
      fetch(`${C.SUPABASE_URL}/rest/v1/rpc/purge_old_error_logs`, {
        method: 'POST',
        headers: { apikey: C.SERVICE_KEY, Authorization: `Bearer ${C.SERVICE_KEY}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ p_days: 30 }),
      }).catch(() => {});
    }
    return res.status(201).json({ ok: true });
  } catch (e) {
    C.log('error', 'log-error.exception', { msg: String(e && e.message) });
    return res.status(400).json({ error: 'bad request' });
  }
};
