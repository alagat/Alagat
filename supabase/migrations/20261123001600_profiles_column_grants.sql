-- =====================================================================
-- 0016 — profiles: أعمدة محمية (المرحلة B بعد نشر الواجهة الجديدة)
-- المشكلة (مؤكد): سياسة update للمستخدم بلا WITH CHECK وعلى كل الأعمدة → يستطيع كتابة rating وdeals_count
--   وfollowers_count (سمعة مزيّفة). وعمود hidden_conversations (قائمة محادثات خاصة) وlast_seen مقروءان للجميع.
--   سياسات profiles قُرئت في الاستعلام 12 ويُنصح بإعادة التأكيد بـ Q-P1.
-- الإصلاح:
--   * UPDATE/INSERT على أعمدة آمنة فقط (rating/deals_count/followers_count يحدّثها المشغّلات SECURITY DEFINER).
--   * SELECT على الأعمدة العامة فقط؛ hidden_conversations عبر get_my_hidden_conversations() (0007).
--   * last_seen يبقى عاماً (الواجهة تعرضه في العروض) — قرار خصوصية في التقرير.
-- ما الذي قد ينكسر: select('*') على profiles (غُيّرت في الواجهة)، admin.html وصفحات قديمة (تحقق بـ grep)،
--   الدوال SECURITY DEFINER لا تتأثر. أي عمود جديد لن يُقرأ حتى يُمنح.
-- الاختبار: PATCH {"rating":5} كمستخدم → 42501؛ PATCH {"full_name":"x"} → ينجح؛ GET ?select=hidden_conversations → 42501؛
--   إخفاء محادثة من الواجهة ثم إعادة فتحها → تبقى مخفية.
-- =====================================================================
revoke update, insert on public.profiles from anon, authenticated;
grant update (username, full_name, avatar_color, avatar_letter, tagline, city, work_type, is_provider, last_seen, hidden_conversations)
  on public.profiles to authenticated;
grant insert (id, username, full_name, avatar_color, avatar_letter, tagline, city, work_type, is_provider)
  on public.profiles to authenticated;

revoke select on public.profiles from anon, authenticated;
grant select (id, username, full_name, avatar_color, avatar_letter, tagline, city, work_type, rating, deals_count,
              followers_count, is_provider, last_seen, created_at)
  on public.profiles to anon, authenticated;

-- ROLLBACK
-- grant select, insert, update on public.profiles to anon, authenticated;
