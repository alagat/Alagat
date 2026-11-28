// نشر الطلبات. يحتاج TOKEN لمستخدم اختبار (JWT). المتوقع: 5 طلبات/ساعة للمستخدم ثم رفض RATE_LIMIT.
import http from 'k6/http'; import { check } from 'k6'; import { SUPABASE_URL, headers } from './common.js';
export const options = { vus: 20, duration: '2m', thresholds: { http_req_duration: ['p(95)<1000'] } };
export default function () {
  const token = __ENV.TOKEN, uid = __ENV.USER_ID;
  const r = http.post(`${SUPABASE_URL}/rest/v1/requests`, JSON.stringify({ user_id: uid, title: 'LT ' + Date.now(), description: 'load test', category: 'اختبار', status: 'open' }), { headers: Object.assign(headers(token), { Prefer: 'return=minimal' }) });
  check(r, { 'created or limited': (x) => x.status === 201 || x.status === 400 || x.status === 409 });
}
