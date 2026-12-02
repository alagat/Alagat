-- =====================================================================
-- 0004 — notifications: توحيد السياسات المكررة + حصر التعديل في عمود is_read
-- المرحلة: A (آمنة قبل النشر — الواجهة تعدّل is_read فقط)
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد من pg_policies):
--   SELECT مكرر: notifications_select (authenticated) + notifs_read (public)
--   UPDATE مكرر: notifications_update (authenticated) + notifs_update (public)، كلاهما بلا WITH CHECK
--   → يستطيع المستخدم نقل إشعاره لمستخدم آخر (تغيير user_id) أو تعديل title/body.
--   السياسات المتساهلة المتعددة تُقيَّم كلها لكل صف (أبطأ).
-- الإصلاح:
--   * سياسة واحدة لكل عملية، لدور authenticated فقط، مع (select auth.uid()) لتحسين الأداء.
--   * UPDATE: USING + WITH CHECK على user_id، وصلاحية عمودية: is_read فقط.
--   * INSERT يبقى كما هو هنا (check true)؛ يُغلق في 0017 بعد نقل الإنشاء لمشغّلات (0010).
-- ما الذي قد ينكسر:
--   * أي كود يعدّل أعمدة غير is_read في notifications (لم أجد في المستودع).
--   * الزوار غير المسجلين لم يكونوا يرون شيئاً أصلاً (auth.uid() = null).
-- الاختبار:
--   1) كمستخدم: PATCH /rest/v1/notifications?id=eq.<id> body {"is_read":true} → ينجح.
--   2) PATCH body {"title":"x"} → يفشل (permission denied for column).
--   3) PATCH body {"user_id":"<آخر>"} → يفشل.
--   4) الواجهة: فتح الإشعارات، "تحديد الكل كمقروء"، الشارة تتحدث.
-- =====================================================================

drop policy if exists notifs_read          on public.notifications;
drop policy if exists notifs_update        on public.notifications;
drop policy if exists notifications_select on public.notifications;
drop policy if exists notifications_update on public.notifications;

create policy notifications_select on public.notifications
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy notifications_update on public.notifications
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke update on public.notifications from anon, authenticated;
grant update (is_read) on public.notifications to authenticated;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop policy if exists notifications_select on public.notifications;
-- drop policy if exists notifications_update on public.notifications;
-- create policy notifications_select on public.notifications for select to authenticated using (user_id = auth.uid());
-- create policy notifs_read on public.notifications for select to public using (auth.uid() = user_id);
-- create policy notifications_update on public.notifications for update to authenticated using (user_id = auth.uid());
-- create policy notifs_update on public.notifications for update to public using (auth.uid() = user_id);
-- grant update on public.notifications to anon, authenticated;
-- =====================================================================
