-- =====================================================================
-- 0005 — messages: المستلم يعدّل is_read فقط + منع المراسلة من محظور + حد طول المحتوى
-- المرحلة: A (آمنة قبل النشر — الواجهة تعدّل is_read فقط)
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد):
--   messages_update  UPDATE to public  using(auth.uid() = receiver_id)  بلا WITH CHECK
--   → المستلم يستطيع تغيير content / sender_id / attachment_url لأي رسالة وصلته
--     (تزوير رسائل باسم الطرف الآخر، أو حقن رابط مرفق خبيث).
--   messages_insert لا يتحقق من الحظر (blocks) — الحظر مطبّق في الواجهة فقط (index.html ~4478).
-- الإصلاح:
--   * سياسة UPDATE لـ authenticated مع USING + WITH CHECK على receiver_id.
--   * صلاحية عمودية: UPDATE (is_read) فقط → أي عمود آخر يُرفض من Postgres نفسه.
--     (بديل أبسط وأسرع من trigger، ويعمل مع PostgREST مباشرة).
--   * INSERT: المرسل = المستخدم، المستلم ≠ المرسل، والمستلم لم يحظر المرسل.
--   * قيد طول المحتوى 5000 حرف (NOT VALID).
-- ما الذي قد ينكسر:
--   * المحظور لن يستطيع إرسال رسالة لمن حظره (تغيير سلوك مقصود ويتوافق مع منطق الواجهة).
--   * سياسة blocks_insert الحالية لدور authenticator (انظر 0006) — إن كانت لا تعمل فلا
--     توجد صفوف حظر جديدة أصلاً، فلن يتأثر أحد.
--   * الرسائل الأطول من 5000 حرف ستُرفض (الواجهة لا تحدد طولاً؛ غير معروف إن وُجدت حالياً).
-- الاختبار:
--   1) كمستلم: PATCH messages?id=eq.<id> {"is_read":true} → ينجح؛ {"content":"x"} → يفشل.
--   2) كمرسل: PATCH {"is_read":true} على رسالة أرسلها → 0 صفوف (ليس المستلم).
--   3) احظر مستخدماً ثم حاول الإرسال منه إليك → يفشل.
--   4) الواجهة: فتح محادثة يجعل الرسائل مقروءة، والإرسال العادي يعمل.
-- =====================================================================

drop policy if exists messages_update on public.messages;
create policy messages_update on public.messages
  for update to authenticated
  using (receiver_id = (select auth.uid()))
  with check (receiver_id = (select auth.uid()));

revoke update on public.messages from anon, authenticated;
grant update (is_read) on public.messages to authenticated;

drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages
  for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and receiver_id is not null
    and receiver_id <> sender_id
    and not exists (
      select 1 from public.blocks b
      where b.blocker_id = messages.receiver_id
        and b.blocked_id = messages.sender_id
    )
  );

alter table public.messages
  add constraint messages_content_len check (char_length(content) <= 5000) not valid;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- alter table public.messages drop constraint if exists messages_content_len;
-- drop policy if exists messages_insert on public.messages;
-- create policy messages_insert on public.messages for insert to public with check (auth.uid() = sender_id);
-- drop policy if exists messages_update on public.messages;
-- create policy messages_update on public.messages for update to public using (auth.uid() = receiver_id);
-- grant update on public.messages to anon, authenticated;
-- =====================================================================
