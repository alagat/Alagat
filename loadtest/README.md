# اختبارات الحمل (k6)

**ممنوع تشغيلها على الإنتاج.** `common.js` يرفض التشغيل إن أشار SUPABASE_URL لمشروع الإنتاج.

التحضير: أنشئ Supabase Branch/مشروعاً نسخة، طبّق عليه الـ migrations، واستعمل نشر Vercel Preview. عطّل تأكيد الإيميل وCAPTCHA في النسخة فقط.

```
k6 run -e SUPABASE_URL=https://<staging>.supabase.co -e SUPABASE_ANON_KEY=<anon> read_list.js
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... search.js
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... signup.js
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... -e TOKEN=<jwt> -e USER_ID=<uuid> post_request.js
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... -e BASE_URL=https://<preview>.vercel.app -e TOKEN=<jwt> upload.js
```

النتائج المتوقعة (تقديرية، غير مقاسة — لم تُشغَّل): قائمة الطلبات p95 < 400ms و بحث p95 < 600ms بعد 0013 على حجم بيانات حقيقي؛ نشر الطلبات يُرفض بعد 5/ساعة لكل مستخدم؛ الرفع يُرفض 429 بعد 30/ساعة. سقف الاتصالات والـ CPU لخطة Supabase المستخدمة هو العامل الحاسم عند 300 VU — راقب لوحة Reports أثناء الاختبار.
