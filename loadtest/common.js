// إعدادات مشتركة. ⚠️ لا تشغّل على الإنتاج. استخدم مشروع Supabase نسخة (Branch) ونشر Vercel Preview منفصل.
export const SUPABASE_URL = __ENV.SUPABASE_URL;      // https://<staging>.supabase.co
export const ANON_KEY = __ENV.SUPABASE_ANON_KEY;     // مفتاح anon للنسخة
export const BASE_URL = __ENV.BASE_URL;              // رابط Preview لـ Vercel
if (!SUPABASE_URL || /ohkgmzwpzijxcttqytrq/.test(SUPABASE_URL)) {
  throw new Error('رفض التشغيل: SUPABASE_URL غير مضبوط أو يشير لمشروع الإنتاج');
}
export const headers = (token) => ({ apikey: ANON_KEY, Authorization: 'Bearer ' + (token || ANON_KEY), 'Content-Type': 'application/json' });
