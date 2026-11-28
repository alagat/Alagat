-- =====================================================================
-- 0013 — الفهارس (CREATE INDEX CONCURRENTLY) + بحث نصي عربي (pg_trgm)
-- المرحلة: A — في أي وقت (لا تقفل الكتابة)
-- ⚠️ CONCURRENTLY لا يعمل داخل معاملة (transaction). لا تشغّل هذا الملف عبر
--    `supabase db push` ولا ككتلة واحدة في محرر SQL. شغّله عبر psql هكذا:
--      psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/20261123001300_indexes.sql
--    (psql ينفّذ كل أمر في معاملة مستقلة). أو انسخ كل أمر وحده في محرر SQL.
--    استخدم اتصال Session/Direct (منفذ 5432) لا Transaction pooler (6543).
-- ---------------------------------------------------------------------
-- الفهارس الحالية: غير معروفة (استعلام pg_indexes فشل). لذلك كل أمر IF NOT EXISTS؛ وإن كان
-- هناك فهرس مكافئ باسم آخر فسيُنشأ مكرراً — شغّل Q-I1 أولاً واحذف من هنا ما يكرر الموجود.
-- إن فشل أمر CONCURRENTLY يبقى فهرس INVALID: احذفه بـ DROP INDEX CONCURRENTLY ثم أعد المحاولة.
-- ما الذي قد ينكسر:
--   * الفهارس الفريدة (UNIQUE) تفشل إن وُجدت تكرارات حالية — شغّل Q-U1..Q-U6 أولاً.
--   * زيادة مساحة التخزين وبطء طفيف في الإدراج (مقبول).
-- الاختبار: بعد الإنشاء:
--   explain analyze select id from requests where status='open' order by created_at desc, id desc limit 50;
--   → يجب أن يظهر Index Scan على requests_open_created_idx.
--   select indexrelid::regclass, indisvalid from pg_index where not indisvalid;  → لا صفوف.
-- =====================================================================

-- pg_trgm مثبّت فعلاً في المخطط public (دواله ظاهرة في pg_proc) — مؤكد
create extension if not exists pg_trgm with schema public;

-- ---------- requests (القائمة الرئيسية: status='open' مرتبة بالأحدث) ----------
create index concurrently if not exists requests_open_created_idx
  on public.requests (created_at desc, id desc) where status = 'open';
create index concurrently if not exists requests_open_category_created_idx
  on public.requests (category, created_at desc, id desc) where status = 'open';
create index concurrently if not exists requests_open_city_created_idx
  on public.requests (city, created_at desc, id desc) where status = 'open';
create index concurrently if not exists requests_open_nooffers_idx
  on public.requests (created_at desc, id desc) where status = 'open' and offers_count = 0;
create index concurrently if not exists requests_open_views_idx
  on public.requests (views_count desc, id desc) where status = 'open';
create index concurrently if not exists requests_user_created_idx
  on public.requests (user_id, created_at desc);
create index concurrently if not exists requests_created_idx
  on public.requests (created_at);                       -- الأرشفة + get_hot_categories
create unique index concurrently if not exists requests_ad_number_uidx
  on public.requests (ad_number) where ad_number is not null;
-- البحث: ilike '%كلمة%' على العنوان والوصف (الواجهة الحالية) يستفيد مباشرة من GIN trigram
create index concurrently if not exists requests_title_trgm_idx
  on public.requests using gin (title gin_trgm_ops);
create index concurrently if not exists requests_description_trgm_idx
  on public.requests using gin (description gin_trgm_ops);

-- ---------- offers ----------
create index concurrently if not exists offers_request_created_idx
  on public.offers (request_id, created_at desc);
create index concurrently if not exists offers_provider_created_idx
  on public.offers (provider_id, created_at desc);
create unique index concurrently if not exists offers_one_accepted_per_request_uidx
  on public.offers (request_id) where status = 'accepted';
create index concurrently if not exists offer_contacts_offer_idx
  on public.offer_contacts (offer_id);
create index concurrently if not exists offer_replies_offer_created_idx
  on public.offer_replies (offer_id, created_at);

-- ---------- messages ----------
create index concurrently if not exists messages_receiver_created_idx
  on public.messages (receiver_id, created_at desc);
create index concurrently if not exists messages_sender_created_idx
  on public.messages (sender_id, created_at desc);
create index concurrently if not exists messages_pair_created_idx
  on public.messages (sender_id, receiver_id, created_at desc);
create index concurrently if not exists messages_receiver_unread_idx
  on public.messages (receiver_id, sender_id) where is_read = false;

-- ---------- notifications ----------
create index concurrently if not exists notifications_user_created_idx
  on public.notifications (user_id, created_at desc);
create index concurrently if not exists notifications_user_unread_idx
  on public.notifications (user_id) where is_read = false;

-- ---------- علاقات المستخدمين ----------
create unique index concurrently if not exists follows_pair_uidx
  on public.follows (follower_id, following_id);
create index concurrently if not exists follows_following_idx
  on public.follows (following_id);
create unique index concurrently if not exists blocks_pair_uidx
  on public.blocks (blocker_id, blocked_id);
create index concurrently if not exists blocks_blocked_idx
  on public.blocks (blocked_id);
create unique index concurrently if not exists saved_requests_pair_uidx
  on public.saved_requests (user_id, request_id);
create index concurrently if not exists saved_requests_request_idx
  on public.saved_requests (request_id);
create unique index concurrently if not exists category_alerts_pair_uidx
  on public.category_alerts (user_id, category);
create index concurrently if not exists category_alerts_category_idx
  on public.category_alerts (category);

-- ---------- reviews / reports / logs / profiles ----------
create index concurrently if not exists reviews_provider_created_idx
  on public.reviews (provider_id, created_at desc);
create index concurrently if not exists reviews_reviewer_idx
  on public.reviews (reviewer_id);
create unique index concurrently if not exists reviews_once_per_deal_uidx
  on public.reviews (reviewer_id, provider_id, request_id) where request_id is not null;
create index concurrently if not exists reports_request_idx
  on public.reports (request_id);
create index concurrently if not exists reports_status_created_idx
  on public.reports (status, created_at desc);
create index concurrently if not exists error_logs_created_idx
  on public.error_logs (created_at);
create index concurrently if not exists search_terms_count_idx
  on public.search_terms (search_count desc);
create unique index concurrently if not exists profiles_username_lower_uidx
  on public.profiles (lower(username));

-- =====================================================================
-- ROLLBACK (كل أمر منفصل، خارج معاملة)
-- ---------------------------------------------------------------------
-- drop index concurrently if exists public.requests_open_created_idx;
-- drop index concurrently if exists public.requests_open_category_created_idx;
-- drop index concurrently if exists public.requests_open_city_created_idx;
-- drop index concurrently if exists public.requests_open_nooffers_idx;
-- drop index concurrently if exists public.requests_open_views_idx;
-- drop index concurrently if exists public.requests_user_created_idx;
-- drop index concurrently if exists public.requests_created_idx;
-- drop index concurrently if exists public.requests_ad_number_uidx;
-- drop index concurrently if exists public.requests_title_trgm_idx;
-- drop index concurrently if exists public.requests_description_trgm_idx;
-- drop index concurrently if exists public.offers_request_created_idx;
-- drop index concurrently if exists public.offers_provider_created_idx;
-- drop index concurrently if exists public.offers_one_accepted_per_request_uidx;
-- drop index concurrently if exists public.offer_contacts_offer_idx;
-- drop index concurrently if exists public.offer_replies_offer_created_idx;
-- drop index concurrently if exists public.messages_receiver_created_idx;
-- drop index concurrently if exists public.messages_sender_created_idx;
-- drop index concurrently if exists public.messages_pair_created_idx;
-- drop index concurrently if exists public.messages_receiver_unread_idx;
-- drop index concurrently if exists public.notifications_user_created_idx;
-- drop index concurrently if exists public.notifications_user_unread_idx;
-- drop index concurrently if exists public.follows_pair_uidx;
-- drop index concurrently if exists public.follows_following_idx;
-- drop index concurrently if exists public.blocks_pair_uidx;
-- drop index concurrently if exists public.blocks_blocked_idx;
-- drop index concurrently if exists public.saved_requests_pair_uidx;
-- drop index concurrently if exists public.saved_requests_request_idx;
-- drop index concurrently if exists public.category_alerts_pair_uidx;
-- drop index concurrently if exists public.category_alerts_category_idx;
-- drop index concurrently if exists public.reviews_provider_created_idx;
-- drop index concurrently if exists public.reviews_reviewer_idx;
-- drop index concurrently if exists public.reviews_once_per_deal_uidx;
-- drop index concurrently if exists public.reports_request_idx;
-- drop index concurrently if exists public.reports_status_created_idx;
-- drop index concurrently if exists public.error_logs_created_idx;
-- drop index concurrently if exists public.search_terms_count_idx;
-- drop index concurrently if exists public.profiles_username_lower_uidx;
-- =====================================================================
