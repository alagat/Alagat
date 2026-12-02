-- 0021 — contact_phone للمصادقين فقط، بعد نشر الواجهة ذات الأعمدة الصريحة.
-- ما قد ينكسر: SELECT * كزائر. الصفحات العامة تختار الأعمدة المسموحة ولا تكاش الهاتف.
-- اختبار: anon يستطيع SELECT id,title ولا يستطيع SELECT contact_phone؛ authenticated يستطيع الهاتف.
-- لا تُغيّر سياسات الصفوف أو بيانات الطلبات، ولا صلاحيات الكتابة.
revoke select on public.requests from public, anon;
revoke select (contact_phone) on public.requests from public, anon;
grant select (id,user_id,title,description,category,budget_min,budget_max,budget_text,duration,work_type,is_urgent,offers_count,status,created_at,media_urls,ad_number,city,views_count,title_en,description_en) on public.requests to anon;
grant select (contact_phone) on public.requests to authenticated;
-- ROLLBACK: supabase/rollbacks/20261123002100_requests_contact_phone.down.sql
-- grant select on public.requests to anon;
