// بحث نصي عربي (ilike + trigram).
import http from 'k6/http'; import { check } from 'k6'; import { SUPABASE_URL, headers } from './common.js';
export const options = { stages: [{ target: 50, duration: '1m' }, { target: 150, duration: '2m' }, { target: 0, duration: '30s' }],
  thresholds: { http_req_failed: ['rate<0.01'], http_req_duration: ['p(95)<600'] } };
const words = ['سباك', 'كهربائي', 'تصميم', 'نقل', 'برمجة', 'نجارة', 'تنظيف', 'ترجمة'];
export default function () {
  const w = words[Math.floor(Math.random() * words.length)];
  const r = http.get(`${SUPABASE_URL}/rest/v1/requests?select=id,title&status=eq.open&or=(title.ilike.*${encodeURIComponent(w)}*,description.ilike.*${encodeURIComponent(w)}*)&limit=50`, { headers: headers() });
  check(r, { 200: (x) => x.status === 200 });
  http.post(`${SUPABASE_URL}/rest/v1/rpc/log_search_term`, JSON.stringify({ p_term: w }), { headers: headers() });
}
