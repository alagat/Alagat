-- استعلامات قراءة فقط (SELECT) لتشغّلها أنت في محرر SQL وترسل النتائج. لا تغيّر شيئاً.
-- ===== profiles / reports / storage (غير مراجعة رسمياً) =====
-- Q-P1: سياسات profiles
select policyname, cmd, roles, qual, with_check from pg_policies where schemaname='public' and tablename='profiles' limit 1000;
-- Q-P2: صلاحيات الأعمدة على profiles
select grantee, privilege_type, column_name from information_schema.column_privileges where table_schema='public' and table_name='profiles' and grantee in ('anon','authenticated') order by 1,2,3 limit 1000;
-- Q-R1: سياسات reports
select policyname, cmd, roles, qual, with_check from pg_policies where schemaname='public' and tablename='reports' limit 1000;
-- Q-S1: إعداد الـ buckets (عام؟ حد الحجم؟ الأنواع؟)
select id, name, public, file_size_limit, allowed_mime_types from storage.buckets limit 1000;
-- Q-S2: سياسات storage.objects
select policyname, cmd, roles, qual, with_check from pg_policies where schemaname='storage' and tablename='objects' limit 1000;
-- Q-S3: عدد الملفات وأحجامها
select bucket_id, count(*) files, pg_size_pretty(sum((metadata->>'size')::bigint)) total from storage.objects group by 1 limit 1000;
-- ===== غير معروف سابقاً =====
-- Q-C1: القيود (constraints)
select conrelid::regclass tbl, conname, contype, pg_get_constraintdef(oid) def from pg_constraint where connamespace='public'::regnamespace order by 1,2 limit 1000;
-- Q-I1: الفهارس الحالية (قبل 0013)
select tablename, indexname, indexdef from pg_indexes where schemaname='public' order by 1,2 limit 1000;
-- Q-T1: المشغّلات الحالية
select event_object_table tbl, trigger_name, action_timing, event_manipulation, action_statement from information_schema.triggers where trigger_schema in ('public','auth') order by 1,2 limit 1000;
-- Q-F1: مالكو الدوال وخصائص الأمان
select p.proname, pg_get_userbyid(p.proowner) owner, p.prosecdef, p.proconfig from pg_proc p where pronamespace='public'::regnamespace and p.prokind='f' order by 1 limit 1000;
-- Q-F2: تعريف generate_ad_number (لقرار 0019)
select pg_get_functiondef('public.generate_ad_number'::regproc) limit 1000;
-- Q-F3: توقيع email_exists (لقرار 0020)
select oid::regprocedure from pg_proc where proname='email_exists' limit 1000;
-- ===== فحوص ما قبل التطبيق (البيانات الحالية) =====
-- Q-U1: مكرّرات ستمنع الفهارس الفريدة في 0013 (يجب أن تُرجع صفراً من الصفوف)
select 'follows' t, follower_id::text a, following_id::text b, count(*) from follows group by 2,3 having count(*)>1
union all select 'blocks', blocker_id::text, blocked_id::text, count(*) from blocks group by 2,3 having count(*)>1
union all select 'saved', user_id::text, request_id::text, count(*) from saved_requests group by 2,3 having count(*)>1
union all select 'alerts', user_id::text, category, count(*) from category_alerts group by 2,3 having count(*)>1
union all select 'reviews', reviewer_id::text, provider_id::text||'/'||request_id::text, count(*) from reviews where request_id is not null group by 2,3 having count(*)>1
union all select 'accepted', request_id::text, '', count(*) from offers where status='accepted' group by 2 having count(*)>1
union all select 'ad_number', ad_number::text, '', count(*) from requests where ad_number is not null group by 2 having count(*)>1
union all select 'username', lower(username), '', count(*) from profiles group by 2 having count(*)>1 limit 1000;
-- Q-X1: صفوف قديمة لا تطابق قيود 0012
select id, media_urls from requests where not public.is_safe_media_list(media_urls) limit 1000;   -- بعد تطبيق 0012 فقط
select id, avatar_color from profiles where avatar_color is not null and avatar_color !~ '^#[0-9A-Fa-f]{3,8}$' and avatar_color !~ '^linear-gradient' limit 1000;
select id, attachment_url from messages where attachment_url is not null and attachment_url !~ '^https://' limit 1000;
-- Q-D1: أقصى أطوال حالية (لقيود NOT VALID في 0003/0005/0008/0009)
select 'requests.title' c, max(length(title)) from requests union all select 'requests.description', max(length(description)) from requests
union all select 'messages.content', max(length(content)) from messages union all select 'offers.offer_text', max(length(offer_text)) from offers
union all select 'reviews.comment', max(length(comment)) from reviews limit 1000;
-- Q-D2: قيم status الموجودة
select 'requests' t, status, count(*) from requests group by 2 union all select 'offers', status, count(*) from offers group by 2 union all select 'reports', status, count(*) from reports group by 2 limit 1000;
-- Q-O1: هل في offers.phone بيانات؟ (لـ 0015)
select count(*) filter (where phone is not null and phone<>'') phones, count(*) total from offers limit 1000;
-- Q-N1: أنواع الإشعارات الحالية (للتأكد من توافق 0010)
select type, count(*) from notifications group by 1 limit 1000;
