-- =====================================================================
-- 0020 — [قرار يحتاج موافقتك] إغلاق email_exists أمام anon (تعداد الإيميلات)
-- المشكلة (مؤكد): الدالة SECURITY DEFINER قابلة للاستدعاء من anon → أي أحد يختبر هل إيميل مسجّل (تجميع قوائم/تصيّد).
--   الواجهة تستدعيها (index.html ≈ سطر 5244) في مسار نسيت كلمة المرور/التسجيل.
-- البديل الآمن: استخدام resetPasswordForEmail مباشرة (يرد بنفس الرسالة أياً كان الإيميل) وإزالة الاستدعاء من الواجهة.
-- ما الذي قد ينكسر: مسار الواجهة الذي يعرض "هذا الإيميل غير مسجّل" سيتعطّل/يتغير سلوكه (تغيير ظاهر للمستخدم).
-- الاختبار: select email_exists('a@b.com') كـ anon → 42501 بعد التطبيق.
-- =====================================================================
revoke execute on function public.email_exists(text) from public, anon;
grant execute on function public.email_exists(text) to authenticated, service_role;

-- ROLLBACK
-- grant execute on function public.email_exists(text) to anon, authenticated;
