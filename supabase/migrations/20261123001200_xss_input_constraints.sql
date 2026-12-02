-- =====================================================================
-- 0012 — قيود ضد XSS المخزّن (طبقة دفاع ثانية خلف إصلاح الواجهة)
-- المرحلة: A (NOT VALID: لا تفحص الصفوف القديمة، تفحص كل إدراج/تعديل جديد)
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد من index.html): media_urls[].url و messages.attachment_url و profiles.avatar_color
--   تُدرج في innerHTML داخل src="..." و style="..." و onclick بلا تهريب. والسياسات تسمح للمالك
--   بكتابة أي قيمة عبر REST مباشرة (مثلاً url = x" onerror="...) → تنفيذ JavaScript عند كل
--   زائر يفتح الصفحة الرئيسية = سرقة جلسات (الجلسة محفوظة في localStorage).
-- الإصلاح هنا: قبول روابط https فقط بلا محارف كسر السمات، ولون بصيغة hex أو تدرّج محدد.
-- ما الذي قد ينكسر:
--   * صفوف قديمة غير مطابقة: لا تُفحص، لكن أي تعديل لاحق لنفس الصف (مثل تحديث last_seen
--     للملف الشخصي) سيفشل حتى تُصحَّح القيمة. شغّل Q-X1..Q-X3 قبل التطبيق لمعرفة عددها.
--   * روابط http:// (غير مشفّرة) سترفض. روابط R2 و Supabase Storage كلها https (محتمل؛ R2_PUBLIC_URL غير معروف لي).
-- الاختبار:
--   insert/update بقيمة media_urls = '[{"url":"https://x/a.jpg","type":"image"}]' → ينجح
--   '[{"url":"x\" onerror=\"alert(1)","type":"image"}]' → يُرفض.
--   avatar_color '#c9a227' → ينجح؛ 'red;background:url(javascript:...)' → يُرفض.
-- =====================================================================

create or replace function public.is_safe_url(p text)
returns boolean
language sql
immutable
parallel safe
set search_path = ''
as $$
  select p is not null
     and char_length(p) <= 2048
     and p ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[^\s"''<>`\\(){}]*)?$';
$$;

create or replace function public.is_safe_media_list(p jsonb)
returns boolean
language sql
immutable
parallel safe
set search_path = ''
as $$
  select p is null
     or (jsonb_typeof(p) = 'array'
         and jsonb_array_length(p) <= 10
         and not exists (
           select 1 from jsonb_array_elements(p) e
           where not (
             (jsonb_typeof(e) = 'string' and public.is_safe_url(e #>> '{}'))
             or (jsonb_typeof(e) = 'object'
                 and public.is_safe_url(e ->> 'url')
                 and coalesce(e ->> 'type', 'image') in ('image', 'video'))
           )
         ));
$$;

grant execute on function public.is_safe_url(text)        to anon, authenticated, service_role;
grant execute on function public.is_safe_media_list(jsonb) to anon, authenticated, service_role;

alter table public.requests
  add constraint requests_media_urls_safe check (public.is_safe_media_list(media_urls)) not valid;

alter table public.messages
  add constraint messages_attachment_url_safe
    check (attachment_url is null or public.is_safe_url(attachment_url)) not valid,
  add constraint messages_attachment_type_valid
    check (attachment_type is null or attachment_type in ('image', 'file')) not valid,
  add constraint messages_attachment_name_len
    check (attachment_name is null or char_length(attachment_name) <= 200) not valid;

alter table public.profiles
  add constraint profiles_avatar_color_safe check (
    avatar_color is null
    or avatar_color ~ '^#[0-9A-Fa-f]{3,8}$'
    or avatar_color ~ '^linear-gradient\(\d{1,3}deg,\s?#[0-9A-Fa-f]{3,8}(\s\d{1,3}%)?,\s?#[0-9A-Fa-f]{3,8}(\s\d{1,3}%)?\)$'
  ) not valid,
  add constraint profiles_avatar_letter_len check (avatar_letter is null or char_length(avatar_letter) <= 2) not valid,
  add constraint profiles_full_name_len     check (full_name is null or char_length(full_name) <= 80) not valid,
  add constraint profiles_username_len      check (char_length(username) between 1 and 40) not valid,
  add constraint profiles_tagline_len       check (tagline is null or char_length(tagline) <= 160) not valid;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- alter table public.profiles
--   drop constraint if exists profiles_avatar_color_safe, drop constraint if exists profiles_avatar_letter_len,
--   drop constraint if exists profiles_full_name_len, drop constraint if exists profiles_username_len,
--   drop constraint if exists profiles_tagline_len;
-- alter table public.messages
--   drop constraint if exists messages_attachment_url_safe, drop constraint if exists messages_attachment_type_valid,
--   drop constraint if exists messages_attachment_name_len;
-- alter table public.requests drop constraint if exists requests_media_urls_safe;
-- drop function if exists public.is_safe_media_list(jsonb);
-- drop function if exists public.is_safe_url(text);
-- =====================================================================
