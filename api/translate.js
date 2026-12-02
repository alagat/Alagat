// api/translate.js
// ترجمة عنوان/وصف طلب للإنجليزية مع تخزين مؤقت (كاش) بقاعدة البيانات
// كل طلب يُترجم مرة واحدة فقط طوال عمره — أي طلب لاحق لنفس المعرّف يرجع من الكاش مباشرة

const SUPABASE_URL = 'https://ohkgmzwpzijxcttqytrq.supabase.co';
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9oa2dtendwemlqeGN0dHF5dHJxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODExNzA1ODgsImV4cCI6MjA5Njc0NjU4OH0.Qx2paUh-d7LTTHFSljt7cnoenOdzOdcno9PGobtRb_g';
// مفتاح Service Role — مُضاف كمتغيّر بيئة بـ Vercel باسم SUPABASE_SERVICE_ROLE_KEY
const SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || null;

const C = require('./_lib/common');
module.exports = async (req, res) => {
  // CORS مقيّد بنطاقات الموقع بدل '*'
  C.cors(req, res);
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  if (req.method !== 'POST') { res.status(405).json({ error: 'Method not allowed' }); return; }
  try {
    // تحديد المعدل: 30 طلب/دقيقة لكل IP (الترجمة الجديدة تستدعي خدمات خارجية محدودة الحصة)
    if (!(await C.rateLimit('translate:' + C.clientIp(req), 30, 60))) { res.status(429).json({ error: 'rate limited' }); return; }
    const body = await C.readJson(req, 4 * 1024);
    const requestId = body.requestId;
    if (!requestId || !C.isUuidOrInt(requestId)) { res.status(400).json({ error: 'requestId invalid' }); return; }
    // 1) اقرأ الصف — لو الترجمة موجودة بالكاش أصلاً، رجّعها فوراً بدون أي استدعاء خارجي
    const readRes = await fetch(
      `${SUPABASE_URL}/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}&select=title,description,title_en,description_en`,
      { headers: { apikey: SUPABASE_ANON_KEY, Authorization: `Bearer ${SUPABASE_ANON_KEY}` } }
    );
    const rows = await readRes.json();
    if (!Array.isArray(rows) || rows.length === 0) { res.status(404).json({ error: 'not found' }); return; }
    const row = rows[0];

    if (row.title_en && row.description_en) {
      res.status(200).json({ title_en: row.title_en, description_en: row.description_en, cached: true });
      return;
    }

    // 2) ترجم العنوان والوصف بالتوازي
    const [title_en, description_en] = await Promise.all([
      translateText(row.title || ''),
      translateText(row.description || '')
    ]);

    // 3) احفظ بالكاش (لو متوفر مفتاح service role)
    if (SERVICE_KEY) {
      try {
        const writeRes = await fetch(`${SUPABASE_URL}/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
          method: 'PATCH',
          headers: {
            apikey: SERVICE_KEY,
            Authorization: `Bearer ${SERVICE_KEY}`,
            'Content-Type': 'application/json',
            Prefer: 'return=minimal'
          },
          body: JSON.stringify({ title_en, description_en })
        });
        if (!writeRes.ok) {
          console.error('translate cache write failed with status:', writeRes.status, await writeRes.text());
        }
      } catch (cacheErr) {
        console.error('translate cache write failed:', cacheErr);
      }
    }

    res.status(200).json({ title_en, description_en, cached: false });
  } catch (e) {
    console.error('translate handler error:', e);
    res.status(500).json({ error: 'translation failed' });
  }
};

// يحاول MyMemory أولاً (حصة مجانية معلنة رسمياً)، ولو فشل ينتقل لـ Google غير الرسمي كبديل
async function translateText(text) {
  if (!text || !text.trim()) return '';
  try {
    return await translateWithMyMemory(text);
  } catch (e1) {
    console.error('MyMemory failed, falling back:', e1 && e1.message);
    try {
      return await translateWithGoogleUnofficial(text);
    } catch (e2) {
      console.error('Google fallback failed too:', e2 && e2.message);
      throw new Error('all translation providers failed');
    }
  }
}

async function translateWithMyMemory(text) {
  const url = `https://api.mymemory.translated.net/get?q=${encodeURIComponent(text)}&langpair=ar|en`;
  const r = await fetch(url);
  const d = await r.json();
  const translated = d && d.responseData && d.responseData.translatedText;
  if (!translated || (d.responseStatus && d.responseStatus !== 200)) throw new Error('MyMemory returned no translation');
  return translated;
}

async function translateWithGoogleUnofficial(text) {
  const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=ar&tl=en&dt=t&q=${encodeURIComponent(text)}`;
  const r = await fetch(url);
  const d = await r.json();
  if (!Array.isArray(d) || !Array.isArray(d[0])) throw new Error('Google unofficial returned unexpected shape');
  return d[0].map(function (chunk) { return chunk[0]; }).join('');
}
