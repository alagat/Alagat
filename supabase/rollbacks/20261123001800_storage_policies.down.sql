-- 0018 rollback — يستعيد السياسات والإعدادات الفعلية قبل التطبيق.
drop policy if exists chat_attach_insert_own_folder on storage.objects;
drop policy if exists request_media_insert_own_folder on storage.objects;
drop policy if exists chat_attach_select_own on storage.objects;
drop policy if exists attach_delete_own on storage.objects;
create policy "allow authenticated upload and read 14tobej_0" on storage.objects for select to authenticated using ((bucket_id = 'chat-attachments'::text));
create policy "allow authenticated upload and read 14tobej_1" on storage.objects for insert to authenticated with check ((bucket_id = 'chat-attachments'::text));
create policy "allow authenticated upload and read 53s1t2_0" on storage.objects for select to authenticated using ((bucket_id = 'request-media'::text));
create policy "allow authenticated upload and read 53s1t2_1" on storage.objects for insert to authenticated with check ((bucket_id = 'request-media'::text));
update storage.buckets set file_size_limit=null, allowed_mime_types=null where id='chat-attachments';
update storage.buckets set file_size_limit=52428800, allowed_mime_types=null where id='request-media';
