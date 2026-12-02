// رفع صور عبر /api/upload-to-r2 (Preview فقط، bucket اختبار). TOKEN مطلوب. المتوقع: 30 رفعة/ساعة/مستخدم ثم 429.
import http from 'k6/http'; import { check } from 'k6'; import { BASE_URL } from './common.js';
const png = open('./sample.png', 'b');
export const options = { vus: 10, duration: '2m', thresholds: { http_req_duration: ['p(95)<3000'] } };
export default function () {
  const r = http.post(`${BASE_URL}/api/upload-to-r2`, png, { headers: { Authorization: 'Bearer ' + __ENV.TOKEN, 'Content-Type': 'application/octet-stream' } });
  check(r, { 'ok or limited': (x) => x.status === 200 || x.status === 429 });
}
