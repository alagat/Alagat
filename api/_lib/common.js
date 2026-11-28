// أدوات مشتركة لدوال Vercel (مجلد يبدأ بـ _ لا يصبح مساراً عاماً)
const SUPABASE_URL = process.env.SUPABASE_URL || 'https://ohkgmzwpzijxcttqytrq.supabase.co';
// مفتاح anon عام بطبيعته (يظهر في الواجهة أيضاً)
const ANON_KEY = process.env.SUPABASE_ANON_KEY || 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9oa2dtendwemlqeGN0dHF5dHJxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODExNzA1ODgsImV4cCI6MjA5Njc0NjU4OH0.Qx2paUh-d7LTTHFSljt7cnoenOdzOdcno9PGobtRb_g';
const SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || null;
const ALLOWED_ORIGINS = ['https://alagat.com', 'https://www.alagat.com'];

// سجل منظّم بصيغة JSON سطر واحد (يُقرأ في Vercel Logs ويُمرَّر لأي مزوّد لاحقاً)
function log(level, event, data) {
  const line = JSON.stringify(Object.assign({ ts: new Date().toISOString(), level, event }, data || {}));
  (level === 'error' ? console.error : console.log)(line);
}

function clientIp(req) {
  const xf = String(req.headers['x-forwarded-for'] || '').split(',')[0].trim();
  return xf || String(req.headers['x-real-ip'] || '') || 'unknown';
}

function cors(req, res) {
  const origin = req.headers.origin;
  if (origin && ALLOWED_ORIGINS.includes(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Vary', 'Origin');
  }
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, x-file-name, x-file-type');
}

// عدّاد بالذاكرة كاحتياط عند غياب مفتاح الخدمة (لكل نسخة دالة فقط، حماية جزئية)
const mem = new Map();
function memHit(bucket, limit, windowS) {
  const now = Date.now();
  const rec = mem.get(bucket);
  if (!rec || now - rec.t > windowS * 1000) { mem.set(bucket, { t: now, n: 1 }); if (mem.size > 5000) mem.clear(); return true; }
  rec.n++;
  return rec.n <= limit;
}

// يرجع true إن كان الطلب مسموحاً. المصدر الأساسي: الدالة public.api_rate_limit (migration 0001)
async function rateLimit(bucket, limit, windowS) {
  if (!SERVICE_KEY) return memHit(bucket, limit, windowS);
  try {
    const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/api_rate_limit`, {
      method: 'POST',
      headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ p_bucket: bucket, p_limit: limit, p_window_seconds: windowS }),
    });
    if (!r.ok) return memHit(bucket, limit, windowS); // الدالة غير موجودة بعد → احتياط
    return (await r.json()) === true;
  } catch (e) {
    return memHit(bucket, limit, windowS);
  }
}

// يتحقق من JWT المستخدم عبر Supabase Auth ويرجع {id,email} أو null
async function verifyUser(req) {
  const h = String(req.headers.authorization || '');
  if (!/^Bearer\s+[\w-]+\.[\w-]+\.[\w-]+$/.test(h)) return null;
  try {
    const r = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: ANON_KEY, Authorization: h } });
    if (!r.ok) return null;
    const u = await r.json();
    return u && u.id ? { id: u.id, email: u.email } : null;
  } catch (e) { return null; }
}

function readJson(req, maxBytes) {
  return new Promise((resolve, reject) => {
    if (req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) return resolve(req.body);
    if (typeof req.body === 'string') { try { return resolve(JSON.parse(req.body)); } catch (e) { return reject(e); } }
    let size = 0; const chunks = [];
    req.on('data', (c) => { size += c.length; if (size > maxBytes) { reject(new Error('too large')); req.destroy(); } else chunks.push(c); });
    req.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}')); } catch (e) { reject(e); } });
    req.on('error', reject);
  });
}

const str = (v, max) => String(v == null ? '' : v).slice(0, max);
const isUuidOrInt = (v) => /^(\d{1,18}|[0-9a-fA-F-]{36})$/.test(String(v));

module.exports = { SUPABASE_URL, ANON_KEY, SERVICE_KEY, log, clientIp, cors, rateLimit, verifyUser, readJson, str, isUuidOrInt };
