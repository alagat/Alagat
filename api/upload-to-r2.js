// ====== Vercel Function: رفع صورة/فيديو إلى Cloudflare R2 (نسخة محصّنة) ======
// المسار: POST /api/upload-to-r2   الجسم: ملف خام   الترويسات: Authorization: Bearer <JWT>
// التحصين: مصادقة JWT عبر Supabase، هوية المستخدم من التوكن لا من الترويسة، تحديد معدل،
// فحص نوع الملف الحقيقي بالبايتات الأولى (magic bytes) ورفض SVG/HTML، اسم عشوائي uid/uuid.ext،
// وحد حجم 4MB لأن حد جسم الطلب في Vercel هو 4.5MB (الرفع الأكبر يحتاج presigned URL — قرار في التقرير).
const crypto = require('crypto');
const { S3Client, PutObjectCommand } = require('@aws-sdk/client-s3');
const C = require('./_lib/common');

const BUCKET_NAME = 'alagat-media';
const MAX_FILE_SIZE = 4 * 1024 * 1024;

let s3 = null;
function client() {
  if (!s3) s3 = new S3Client({
    region: 'auto',
    endpoint: process.env.R2_ENDPOINT,
    credentials: { accessKeyId: process.env.R2_ACCESS_KEY_ID, secretAccessKey: process.env.R2_SECRET_ACCESS_KEY },
  });
  return s3;
}

module.exports.config = { api: { bodyParser: false } };

function readRawBody(req, max) {
  return new Promise((resolve, reject) => {
    const chunks = []; let size = 0;
    req.on('data', (c) => { size += c.length; if (size > max) { reject(Object.assign(new Error('too large'), { code: 413 })); req.destroy(); } else chunks.push(c); });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

// يحدّد النوع الحقيقي من البايتات الأولى؛ null إن لم يكن مسموحاً
function sniff(b) {
  if (b.length < 12) return null;
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return { mime: 'image/jpeg', ext: 'jpg', kind: 'image' };
  if (b.slice(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return { mime: 'image/png', ext: 'png', kind: 'image' };
  if (b.slice(0, 4).toString('latin1') === 'RIFF' && b.slice(8, 12).toString('latin1') === 'WEBP') return { mime: 'image/webp', ext: 'webp', kind: 'image' };
  const h6 = b.slice(0, 6).toString('latin1');
  if (h6 === 'GIF87a' || h6 === 'GIF89a') return { mime: 'image/gif', ext: 'gif', kind: 'image' };
  if (b.slice(4, 8).toString('latin1') === 'ftyp') {
    const brand = b.slice(8, 12).toString('latin1');
    if (brand === 'qt  ') return { mime: 'video/quicktime', ext: 'mov', kind: 'video' };
    if (/^(heic|heix|mif1|msf1)$/.test(brand)) return null; // HEIC غير مدعوم في المتصفحات
    return { mime: 'video/mp4', ext: 'mp4', kind: 'video' };
  }
  if (b[0] === 0x1a && b[1] === 0x45 && b[2] === 0xdf && b[3] === 0xa3) return { mime: 'video/webm', ext: 'webm', kind: 'video' };
  return null;
}

module.exports = async function handler(req, res) {
  C.cors(req, res);
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method !== 'POST') { res.setHeader('Allow', 'POST'); return res.status(405).json({ error: 'Method not allowed' }); }
  try {
    if (!process.env.R2_ENDPOINT || !process.env.R2_PUBLIC_URL) return res.status(503).json({ error: 'التخزين غير مُعدّ' });
    const user = await C.verifyUser(req);
    if (!user) return res.status(401).json({ error: 'يجب تسجيل الدخول' });
    if (!(await C.rateLimit('upload:' + user.id, 30, 3600)) || !(await C.rateLimit('upload-ip:' + C.clientIp(req), 60, 3600))) {
      return res.status(429).json({ error: 'تجاوزت حد الرفع، حاول لاحقاً' });
    }
    const declared = Number(req.headers['content-length'] || 0);
    if (declared > MAX_FILE_SIZE) return res.status(413).json({ error: 'حجم الملف أكبر من 4 ميجابايت' });
    const buf = await readRawBody(req, MAX_FILE_SIZE);
    if (buf.length === 0) return res.status(400).json({ error: 'الملف فاضي' });
    const kind = sniff(buf);
    if (!kind) return res.status(400).json({ error: 'نوع الملف غير مسموح (صور JPG/PNG/WebP/GIF أو فيديو MP4/WebM/MOV فقط)' });

    const key = user.id + '/' + crypto.randomUUID() + '.' + kind.ext;
    await client().send(new PutObjectCommand({
      Bucket: BUCKET_NAME, Key: key, Body: buf, ContentType: kind.mime,
      CacheControl: 'public, max-age=31536000, immutable',
      ContentDisposition: 'inline',
    }));
    C.log('info', 'upload.ok', { uid: user.id, bytes: buf.length, mime: kind.mime });
    return res.status(200).json({ ok: true, url: process.env.R2_PUBLIC_URL.replace(/\/$/, '') + '/' + key, type: kind.kind });
  } catch (err) {
    if (err && err.code === 413) return res.status(413).json({ error: 'حجم الملف أكبر من 4 ميجابايت' });
    C.log('error', 'upload.exception', { msg: String(err && err.message) });
    return res.status(500).json({ error: 'تعذر رفع الملف، حاول مرة أخرى' });
  }
};
