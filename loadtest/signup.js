// تسجيل جماعي. يتطلب تعطيل تأكيد الإيميل وCAPTCHA في مشروع النسخة فقط.
import http from 'k6/http'; import { check } from 'k6'; import { SUPABASE_URL, headers } from './common.js';
export const options = { scenarios: { s: { executor: 'ramping-arrival-rate', startRate: 1, timeUnit: '1s', preAllocatedVUs: 50,
  stages: [{ target: 10, duration: '1m' }, { target: 30, duration: '2m' }, { target: 0, duration: '30s' }] } },
  thresholds: { http_req_failed: ['rate<0.05'], http_req_duration: ['p(95)<1500'] } };
export default function () {
  const e = `lt_${__VU}_${__ITER}_${Date.now()}@example.test`;
  const r = http.post(`${SUPABASE_URL}/auth/v1/signup`, JSON.stringify({ email: e, password: 'Lt!' + Date.now(), data: { full_name: 'Load Test', username: 'lt' + __VU + __ITER } }), { headers: headers() });
  check(r, { 'signup ok or rate-limited': (x) => x.status === 200 || x.status === 429 });
}
