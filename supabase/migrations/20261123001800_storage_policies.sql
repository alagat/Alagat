-- =====================================================================
-- 0018 — Storage: مجلد المستخدم + حدود الحجم والأنواع (المرحلة B)  ⚠️ شغّل Q-S1..Q-S3 أولاً
-- المشكلة (مؤكد من الاستعلام 12): INSERT وSELECT لأي مصادَق على bucketي chat-attachments وrequest-media بلا قيد مسار
--   → رفع ملفات بأي اسم (استبدال/تلويث) وسرد كل الملفات. Q-S1 مؤكد: كلا الـ buckets عام؛ request-media كان حدّه 50MB وchat-attachments بلا حد.
-- الإصلاح: الإدراج فقط داخل مجلد باسم uid؛ القراءة/التعديل/الحذف لصاحب الملف؛ حد 10MB وأنواع محددة.
--   الروابط العامة (getPublicUrl) تعمل بلا سياسة SELECT إن كان الـ bucket عاماً (محتمل لأن الواجهة تستخدمه).
-- شرط مسبق: الواجهة الجديدة (مسار uid/uuid.ext). الملفات القديمة ذات الاسم uid_ts.ext تبقى مقروءة عبر الرابط العام.
-- ما الذي قد ينكسر: رفع مرفق دردشة من نسخة واجهة قديمة مخبّأة (مسار بلا مجلد) → يفشل حتى التحديث.
-- الاختبار: رفع صورة في الدردشة → ينجح؛ رفع بمسار "x.png" مباشرة عبر API → 403؛ فتح رابط مرفق قديم → يعمل.
-- =====================================================================
drop policy if exists "allow authenticated upload and read 14tobej_0" on storage.objects;
drop policy if exists "allow authenticated upload and read 14tobej_1" on storage.objects;
drop policy if exists "allow authenticated upload and read 53s1t2_0" on storage.objects;
drop policy if exists "allow authenticated upload and read 53s1t2_1" on storage.objects;
create policy "chat_attach_insert_own_folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "request_media_insert_own_folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'request-media' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "chat_attach_select_own" on storage.objects for select to authenticated
  using (bucket_id in ('chat-attachments','request-media') and owner_id = (select auth.uid())::text);
create policy "attach_delete_own" on storage.objects for delete to authenticated
  using (bucket_id in ('chat-attachments','request-media') and owner_id = (select auth.uid())::text);

update storage.buckets
   set file_size_limit = 10485760,
       allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/webm','video/quicktime','application/pdf']
 where id in ('chat-attachments','request-media');

-- ROLLBACK: الملف المقابل في supabase/rollbacks/
-- -- 0018 rollback — يستعيد السياسات والإعدادات الفعلية قبل التطبيق.
-- drop policy if exists chat_attach_insert_own_folder on storage.objects;
-- drop policy if exists request_media_insert_own_folder on storage.objects;
-- drop policy if exists chat_attach_select_own on storage.objects;
-- drop policy if exists attach_delete_own on storage.objects;
-- create policy "allow authenticated upload and read 14tobej_0" on storage.objects for select to authenticated using ((bucket_id = 'chat-attachments'::text));
-- create policy "allow authenticated upload and read 14tobej_1" on storage.objects for insert to authenticated with check ((bucket_id = 'chat-attachments'::text));
-- create policy "allow authenticated upload and read 53s1t2_0" on storage.objects for select to authenticated using ((bucket_id = 'request-media'::text));
-- create policy "allow authenticated upload and read 53s1t2_1" on storage.objects for insert to authenticated with check ((bucket_id = 'request-media'::text));
-- update storage.buckets set file_size_limit=null, allowed_mime_types=null where id='chat-attachments';
-- update storage.buckets set file_size_limit=52428800, allowed_mime_types=null where id='request-media';
