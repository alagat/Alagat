-- =====================================================================
-- 0018 — Storage: مجلد المستخدم + حدود الحجم والأنواع (المرحلة B)  ⚠️ شغّل Q-S1..Q-S3 أولاً
-- المشكلة (مؤكد من الاستعلام 12): INSERT وSELECT لأي مصادَق على bucketي chat-attachments وrequest-media بلا قيد مسار
--   → رفع ملفات بأي اسم (استبدال/تلويث) وسرد كل الملفات. إعداد الـ buckets (public؟ حد الحجم؟ الأنواع؟) غير معروف.
-- الإصلاح: الإدراج فقط داخل مجلد باسم uid؛ القراءة/التعديل/الحذف لصاحب الملف؛ حد 10MB وأنواع محددة.
--   الروابط العامة (getPublicUrl) تعمل بلا سياسة SELECT إن كان الـ bucket عاماً (محتمل لأن الواجهة تستخدمه).
-- شرط مسبق: الواجهة الجديدة (مسار uid/uuid.ext). الملفات القديمة ذات الاسم uid_ts.ext تبقى مقروءة عبر الرابط العام.
-- ما الذي قد ينكسر: رفع مرفق دردشة من نسخة واجهة قديمة مخبّأة (مسار بلا مجلد) → يفشل حتى التحديث.
-- الاختبار: رفع صورة في الدردشة → ينجح؛ رفع بمسار "x.png" مباشرة عبر API → 403؛ فتح رابط مرفق قديم → يعمل.
-- =====================================================================
do $$
declare p record;
begin
  for p in select policyname from pg_policies
           where schemaname='storage' and tablename='objects'
             and (coalesce(qual,'') || coalesce(with_check,'')) ~ '(chat-attachments|request-media)'
  loop
    execute format('drop policy %I on storage.objects', p.policyname);
  end loop;
end $$;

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

-- ROLLBACK (الأسماء الأصلية للسياسات غير معروفة؛ أعدها من نتيجة Q-S2 المحفوظة قبل التطبيق)
-- drop policy if exists chat_attach_insert_own_folder on storage.objects;
-- drop policy if exists request_media_insert_own_folder on storage.objects;
-- drop policy if exists chat_attach_select_own on storage.objects;
-- drop policy if exists attach_delete_own on storage.objects;
-- create policy ... on storage.objects for insert to authenticated with check (bucket_id = 'chat-attachments');  -- وما يماثلها
-- update storage.buckets set file_size_limit = null, allowed_mime_types = null where id in ('chat-attachments','request-media');
