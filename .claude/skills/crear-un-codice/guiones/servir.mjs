// servir.mjs <carpeta> <puerto>: sirve una carpeta como web estática (como la verá el lector sin servidor de cálculo).
import http from 'http'; import fs from 'fs'; import path from 'path';
const R = process.argv[2], T = {'.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.woff2': 'font/woff2'};
http.createServer((q, r) => { let p = path.join(R, decodeURIComponent(q.url.split('?')[0])); if (p.endsWith(path.sep)) p += 'index.html';
  fs.readFile(p, (e, d) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, {'Content-Type': T[path.extname(p)] || 'application/octet-stream'}); r.end(d); }); }).listen(+process.argv[3], '127.0.0.1');
