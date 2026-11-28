-- Rollback for 20261123001800_storage_policies
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop policy if exists chat_attach_insert_own_folder on storage.objects;
drop policy if exists request_media_insert_own_folder on storage.objects;
drop policy if exists chat_attach_select_own on storage.objects;
drop policy if exists attach_delete_own on storage.objects;
-- (أعد السياسات الأصلية يدوياً من نتيجة Q-S2 المحفوظة قبل التطبيق)
update storage.buckets set file_size_limit = null, allowed_mime_types = null where id in ('chat-attachments','request-media');
