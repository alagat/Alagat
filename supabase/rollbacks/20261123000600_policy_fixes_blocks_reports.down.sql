-- Rollback for 20261123000600_policy_fixes_blocks_reports
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop policy if exists blocks_insert on public.blocks;
create policy blocks_insert on public.blocks for insert to authenticator with check (blocker_id = auth.uid());
create policy "only admin can delete reports" on public.reports for delete to public
  using (auth.email() = 'alagatsa.com@gmail.com'::text);
