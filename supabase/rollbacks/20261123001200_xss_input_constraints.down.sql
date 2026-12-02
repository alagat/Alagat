-- Rollback for 20261123001200_xss_input_constraints
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
alter table public.profiles
  drop constraint if exists profiles_avatar_color_safe, drop constraint if exists profiles_avatar_letter_len,
  drop constraint if exists profiles_full_name_len, drop constraint if exists profiles_username_len,
  drop constraint if exists profiles_tagline_len;
alter table public.messages
  drop constraint if exists messages_attachment_url_safe, drop constraint if exists messages_attachment_type_valid,
  drop constraint if exists messages_attachment_name_len;
alter table public.requests drop constraint if exists requests_media_urls_safe;
drop function if exists public.is_safe_media_list(jsonb);
drop function if exists public.is_safe_url(text);
