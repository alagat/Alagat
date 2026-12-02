-- =====================================================================
-- 0015 — إخفاء offers.phone عن العامة (المرحلة B: بعد نشر الواجهة الجديدة)
-- المشكلة (مؤكد): سياسة قراءة offers هي true وللجدول عمود phone → أي زائر (anon) يقرأ أرقام الجوال.
--   الواجهة الحالية لا تكتب هذا العمود (تحفظ الجوال في offer_contacts المحمي) فغالباً هو فارغ أو قديم:
--   تحقق بـ Q-O1 في supabase/review-queries.sql.
-- الإصلاح: سحب SELECT على الجدول ومنحه على الأعمدة ما عدا phone (+ INSERT/UPDATE بلا phone).
-- ⚠️ شرط مسبق: الواجهة الجديدة (commit "explicit columns for profiles/offers") منشورة؛ أي select('*') على offers سيفشل.
-- ما الذي قد ينكسر: لوحة admin.html أو أي صفحة قديمة تستخدم select('*') على offers (تحقق بـ grep).
--   أعمدة تُضاف مستقبلاً لا تُقرأ حتى تمنحها صراحة.
-- الاختبار: GET /rest/v1/offers?select=phone كـ anon → 401/42501؛ GET ?select=id,price → ينجح؛ صفحة الطلب تعرض العروض.
-- =====================================================================
revoke select on public.offers from anon, authenticated;
grant select (id, request_id, provider_id, offer_text, price, duration, status, created_at) on public.offers to anon, authenticated;

-- ROLLBACK
-- grant select on public.offers to anon, authenticated;
