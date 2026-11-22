#!/usr/bin/env node
// فحص صياغة JavaScript داخل صفحات HTML ودوال api/ (بديل خطوة "build" لأن الموقع ثابت بلا أداة بناء)
// التشغيل: npm run check
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.join(__dirname, '..');
const HTML = ['index.html', 'admin.html', 'about.html', 'privacy.html', 'terms.html', '404.html', '500.html'];
let failed = 0;

function check(code, label) {
  try {
    new vm.Script(code, { filename: label });
  } catch (e) {
    failed++;
    console.error('✗ ' + label + ': ' + e.message);
  }
}

for (const f of HTML) {
  const p = path.join(ROOT, f);
  if (!fs.existsSync(p)) continue;
  const s = fs.readFileSync(p, 'utf8');
  const re = /<script(?![^>]*\bsrc=)(?![^>]*application\/ld\+json)[^>]*>([\s\S]*?)<\/script>/g;
  let m, i = 0;
  while ((m = re.exec(s))) check(m[1], f + '#script' + (i++));
}

function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name.endsWith('.js')) {
      // دوال Vercel بصيغة CommonJS: نلفّها بدالة لتقبل return/require
      check('(function(require,module,exports){' + fs.readFileSync(p, 'utf8') + '\n})', path.relative(ROOT, p));
    }
  }
}
walk(path.join(ROOT, 'api'));

if (failed) { console.error(failed + ' ملف/مقطع فيه أخطاء صياغة'); process.exit(1); }
console.log('✓ لا توجد أخطاء صياغة');
