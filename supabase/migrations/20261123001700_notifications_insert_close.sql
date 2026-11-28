-- =====================================================================
-- 0017 — إغلاق إدراج الإشعارات من المتصفح + إخفاء category_alerts عن الآخرين (المرحلة B)
-- شرط مسبق: 0010 مطبّق والواجهة الجديدة منشورة (لا إدراج إشعارات من المتصفح).
-- المشكلة (مؤكد): notifications_insert للمصادَقين check(true) → تصيّد/إزعاج لأي مستخدم؛
--   وسياسة قراءة category_alerts true → اهتمامات كل المستخدمين مكشوفة لأي مسجّل.
-- الإصلاح: حذف سياسة الإدراج وسحب INSERT؛ قراءة category_alerts لصاحبها فقط.
-- ما الذي قد ينكسر: أي مسار ما زال يُدرج إشعارات من المتصفح (تحقق: grep "from('notifications').insert" → لا نتائج).
--   اسم سياسة قراءة category_alerts غير معروف لي → كتلة DO تحذف أي سياسة SELECT شرطها true.
-- الاختبار: INSERT على notifications كمستخدم → 42501؛ تقديم عرض → الإشعار يصل (مشغّل)؛ GET category_alerts يُرجع صفوفي فقط.
-- =====================================================================
drop policy if exists notifications_insert on public.notifications;
revoke insert on public.notifications from anon, authenticated;

do $$
declare p record;
begin
  for p in select policyname from pg_policies
           where schemaname='public' and tablename='category_alerts' and cmd='SELECT' and qual='true'
  loop
    execute format('drop policy %I on public.category_alerts', p.policyname);
  end loop;
end $$;
drop policy if exists category_alerts_select_own on public.category_alerts;
create policy category_alerts_select_own on public.category_alerts
  for select to authenticated using (user_id = (select auth.uid()));

-- ROLLBACK
-- drop policy if exists category_alerts_select_own on public.category_alerts;
-- create policy "read alerts" on public.category_alerts for select to authenticated using (true);
-- grant insert on public.notifications to authenticated;
-- create policy notifications_insert on public.notifications for insert to authenticated with check (true);
