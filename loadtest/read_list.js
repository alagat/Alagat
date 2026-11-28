// قراءة قائمة الطلبات (الصفحة الرئيسية) — keyset مقابل offset.
import http from 'k6/http'; import { check } from 'k6'; import { SUPABASE_URL, headers } from './common.js';
export const options = { stages: [{ target: 100, duration: '1m' }, { target: 300, duration: '3m' }, { target: 0, duration: '30s' }],
  thresholds: { http_req_failed: ['rate<0.01'], http_req_duration: ['p(95)<400'] } };
export default function () {
  const q = 'select=id,title,category,city,created_at,offers_count,views_count&status=eq.open&order=created_at.desc,id.desc&limit=50';
  const r = http.get(`${SUPABASE_URL}/rest/v1/requests?${q}`, { headers: headers() });
  check(r, { 200: (x) => x.status === 200 });
  const rows = r.json();
  if (rows && rows.length) {
    const last = rows[rows.length - 1].created_at;
    const r2 = http.get(`${SUPABASE_URL}/rest/v1/requests?${q}&created_at=lt.${encodeURIComponent(last)}`, { headers: headers() });
    check(r2, { 'page2 200': (x) => x.status === 200 });
  }
}
