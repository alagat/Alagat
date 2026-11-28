-- =====================================================================
-- 0006 — إصلاحات سياسات: blocks (دور خاطئ)، reports (حذف مكرر)
-- المرحلة: A
-- ---------------------------------------------------------------------
-- blocks_insert (مؤكد من pg_policies): roles = {authenticator}
--   دور authenticator هو دور اتصال PostgREST، والطلبات تُنفَّذ بدور authenticated
--   الذي ليس عضواً في authenticator؛ لذا السياسة لا تنطبق على المستخدمين →
--   محتمل جداً أن زر "حظر" يفشل دائماً (RLS يرفض). يجب التأكد بالاختبار 1.
-- reports (مؤكد): سياستا DELETE مكررتان (admin_delete_reports و"only admin can delete reports").
-- ملاحظة: سياسات reports لا تُعدَّل جوهرياً هنا؛ انظر قسم "غير مراجعة" في التقرير
--   والاستعلامات Q-P* و Q-R* في supabase/review-queries.sql قبل التطبيق.
-- ما الذي قد ينكسر:
--   * بعد الإصلاح يبدأ الحظر بالعمل فعلياً؛ مع 0005 سيمنع المحظور من المراسلة.
-- الاختبار:
--   1) قبل التطبيق، من الواجهة: احظر مستخدماً → إن ظهر خطأ/لم يُحفظ صف، فالمشكلة مؤكدة.
--   2) بعد التطبيق: الحظر يُنشئ صفاً في blocks، وفك الحظر يحذفه.
--   3) admin.html: حذف بلاغ ما زال يعمل.
-- =====================================================================

drop policy if exists blocks_insert on public.blocks;
create policy blocks_insert on public.blocks
  for insert to authenticated
  with check (blocker_id = (select auth.uid()) and blocked_id <> blocker_id);

drop policy if exists "only admin can delete reports" on public.reports;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop policy if exists blocks_insert on public.blocks;
-- create policy blocks_insert on public.blocks for insert to authenticator with check (blocker_id = auth.uid());
-- create policy "only admin can delete reports" on public.reports for delete to public
--   using (auth.email() = 'alagatsa.com@gmail.com'::text);
-- =====================================================================
