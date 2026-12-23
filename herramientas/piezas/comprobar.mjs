// comprobar.mjs — la parte de COMPROBAR LAS PIEZAS que necesita un navegador (PLAN.md §10.12 b). Lo llama
// comprobar_piezas.jl; no se usa solo.
//
//   node comprobar.mjs <raíz del códice> <pruebas.json> <salida.json>
//
// pruebas.json: [{id, linea, codigo, carpeta, idioma, captura}]: la línea «:::pieza …», el fichero de una pieza propia
// que aún no está en el códice (o null), la carpeta desde la que se leen sus datos (la del capítulo), el idioma y
// dónde dejar su captura (o null). Cada una se monta sola en una página de prueba (con todo lo del códice: tema.js,
// sus scripts propios) y se mira: si se monta, si dice algo en rojo, los errores de JavaScript, si dibuja algo más que
// los ejes, qué hace cada deslizador en sus extremos (si cambia el dibujo, si da errores, cuánto tarda) y, si cuenta
// un algoritmo, sus pasos hasta el final. Salida: [{id, montada, aviso, errores: [{fase, texto}], lienzos, color,
// deslizadores: [{nombre, cambia, ms}], pasos, captura}].
//
// Chrome: el de siempre, o el de la variable CHROME. Necesita conexión (markdeep viene de su CDN).
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { createServer } from 'node:net';

const [raiz, ficheroPruebas, ficheroSalida] = process.argv.slice(2);
if (!ficheroSalida) { console.error('Uso: node comprobar.mjs <raíz> <pruebas.json> <salida.json>'); process.exit(2); }
const pruebas = JSON.parse(readFileSync(ficheroPruebas, 'utf8'));
const candidatos = [process.env.CHROME,
  'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser'];
const CHROME = candidatos.find(c => c && existsSync(c));
if (!CHROME) { console.error('No encuentro Chrome: indica su ruta en la variable CHROME'); process.exit(2); }

const puerto = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
const perfil = mkdtempSync(join(tmpdir(), 'codice-piezas-'));
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${puerto}`, `--user-data-dir=${perfil}`,
  '--allow-file-access-from-files', '--window-size=1000,1400', '--no-first-run', '--no-default-browser-check',
  ...(process.env.CI ? ['--no-sandbox'] : []), 'about:blank'], { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
const acabar = codigo => { try { chrome.kill(); } catch { }
  setTimeout(() => { try { rmSync(perfil, { recursive: true, force: true }); } catch { } process.exit(codigo); }, 400); };

let lista;
for (let i = 0; i < 120 && !lista; i++) { try { lista = await (await fetch(`http://127.0.0.1:${puerto}/json`)).json(); } catch { await espera(250); } }
if (!lista || !lista.some(t => t.type === 'page')) { console.error('Chrome no ha respondido en 30 s.'); acabar(1); }
const ws = new WebSocket(lista.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let n = 0; const pend = {};
let fase = 'carga', errores = [];
const pedidos = {};
const cmd = (method, params = {}) => new Promise(r => { const id = ++n; pend[id] = r; ws.send(JSON.stringify({ id, method, params })); });
ws.onmessage = m => {
  const d = JSON.parse(m.data);
  if (d.id && pend[d.id]) { pend[d.id](d.result ?? { error: d.error }); delete pend[d.id]; return; }
  // los errores de la página: excepciones, console.error y ficheros del códice que no se pueden leer (no los intentos de
  // md/servidor.js de encontrar el servidor, que en una prueba no está: esos son http://)
  if (d.method === 'Runtime.exceptionThrown') {
    const e = d.params.exceptionDetails;
    errores.push({ fase, texto: (e.exception?.description || e.text || '').split('\n').slice(0, 3).join(' | ') });
  } else if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') {
    errores.push({ fase, texto: d.params.args.map(a => a.value ?? a.description ?? '').join(' ').slice(0, 300) });
  } else if (d.method === 'Network.requestWillBeSent') {
    pedidos[d.params.requestId] = d.params.request.url;
  } else if (d.method === 'Network.loadingFailed' && /^file:/.test(pedidos[d.params.requestId] || '')) {
    errores.push({ fase, texto: `No se puede leer ${decodeURIComponent(pedidos[d.params.requestId])} (${d.params.errorText})` });
  }
};
const evaluar = async expr => {
  const r = await cmd('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true, timeout: 60000 });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result?.value;
};
await cmd('Runtime.enable'); await cmd('Network.enable'); await cmd('Page.enable');

// (en la página: la huella de lo dibujado en los lienzos de la pieza y cuántos píxeles tienen COLOR —los ejes, la
// rejilla y los números son grises—)
const MIRAR = `(() => {
  const d = document.querySelector('.pieza'); let huella = 0, color = 0;
  d.querySelectorAll('canvas').forEach(c => {
    if (!c.width || !c.height) return;
    const px = c.getContext('2d').getImageData(0, 0, c.width, c.height).data;
    for (let i = 0; i < px.length; i += 16) {
      huella = (huella * 31 + px[i] * 7 + px[i + 1] * 3 + px[i + 2] + px[i + 3]) % 1000000007;
      if (px[i + 3] > 40 && Math.max(px[i], px[i + 1], px[i + 2]) - Math.min(px[i], px[i + 1], px[i + 2]) > 24) color++;
    }
  });
  // (y lo que dice su tabla de datos, si la tiene: un deslizador puede cambiar solo la tabla; sin las fórmulas, que
  //  MathJax dibuja un momento después)
  d.querySelectorAll('table.pieza-datos td:not([data-tex])').forEach(c => {
    for (const ch of c.textContent) huella = (huella * 31 + ch.charCodeAt(0)) % 1000000007;
  });
  return {huella, color};
})()`;

const carpetaTmp = mkdtempSync(join(tmpdir(), 'codice-piezas-paginas-'));
const tema = pathToFileURL(join(raiz, 'md', 'tema.js')).href;
const salida = [];
for (const [k, p] of pruebas.entries()) {
  errores = []; fase = 'carga';
  const r = { id: p.id, montada: false, aviso: null, errores, lienzos: 0, color: 0, deslizadores: [], pasos: null, animacion: null, tabla: null, formulas: null, captura: null };
  try {
    const base = pathToFileURL(join(p.carpeta || raiz, '/')).href;
    // (la pieza propia que se prueba, si la hay: en cuanto existe la librería de piezas, antes de que monte la página)
    const cargar = p.codigo ? `<script>(function w() { if (window.libroPiezas) { var s = document.createElement('script');
      s.src = ${JSON.stringify(pathToFileURL(p.codigo).href)}; document.head.append(s); } else { setTimeout(w, 5); } })();</script>` : '';
    const html = `<meta charset="utf-8" lang="${p.idioma || 'es'}"><base href="${base}">${cargar}` +
      `<script src="${tema}" markdeep="2"></script><plaintext>\n# ·\n\n${p.linea}\n`;
    const pagina = join(carpetaTmp, `p${k}.html`);
    writeFileSync(pagina, html);
    await cmd('Page.navigate', { url: pathToFileURL(pagina).href });
    // montada: la pieza ya ha puesto algo dentro (una pieza que no existe dice que no existe a los 3 s)
    for (let i = 0; i < 100; i++) {
      await espera(100);
      try { if (await evaluar(`!!document.querySelector('.pieza.pieza-montada') && document.querySelector('.pieza').children.length > 0`)) { r.montada = true; break; } } catch { }
    }
    if (r.montada) {
      // (y con las letras de la página ya llegadas: si llegan mientras se mueve un deslizador, el dibujo cambia por ellas)
      try { await evaluar(`document.fonts.ready.then(() => true)`); } catch { }
      await espera(300);
      r.aviso = await evaluar(`document.querySelector('.pieza .pieza-aviso')?.textContent || null`);
      r.lienzos = await evaluar(`document.querySelectorAll('.pieza canvas').length`);
      const inicio = r.lienzos ? await evaluar(MIRAR) : null;
      r.color = inicio ? inicio.color : 0;
      // cada deslizador, a su mínimo y a su máximo (y de vuelta a como estaba)
      const nombres = await evaluar(`[...document.querySelectorAll('.pieza .pieza-control')].map(l => l.querySelector('.pieza-nombre')?.textContent || '?')`);
      // (lo que llega a la página después de montarse la pieza —letras, estilos— cambia el dibujo siguiente: se
      //  redibuja hasta que dos dibujos seguidos coinciden, para que no cuente como un cambio del deslizador)
      if (nombres.length && inicio) {
        fase = 'estable';
        const redibujar = `(() => { const e = document.querySelector('.pieza .pieza-control input'); e.dispatchEvent(new Event('input')); })()`;
        let antes = null;
        for (let i = 0; i < 16; i++) {
          await evaluar(redibujar);
          const h = (await evaluar(MIRAR)).huella;
          if (h === antes) break;
          antes = h;
          await espera(250);
        }
      }
      for (const [j, nombre] of nombres.entries()) {
        const s = { nombre, cambia: false, ms: 0 };
        // (se compara lo que se ve en el mínimo, en el máximo y de vuelta como estaba, todo DESPUÉS de tocar el
        //  deslizador una vez sin moverlo: algunas piezas cambian algo al redibujar por primera vez, y lo de antes no vale
        //  de referencia)
        const huellas = new Set();
        fase = `${nombre}: de partida`;
        await evaluar(`(() => { const e = document.querySelectorAll('.pieza .pieza-control input')[${j}];
          e.dataset.antes = e.value; e.dispatchEvent(new Event('input')); })()`);
        for (const extremo of ['min', 'max']) {
          fase = `${nombre} = ${extremo === 'min' ? 'mín' : 'máx'}`;
          const ms = await evaluar(`(() => { const e = document.querySelectorAll('.pieza .pieza-control input')[${j}];
            e.value = e.${extremo}; const t0 = performance.now(); e.dispatchEvent(new Event('input')); return performance.now() - t0; })()`);
          s.ms = Math.max(s.ms, Math.round(ms));
          if (inicio) huellas.add((await evaluar(MIRAR)).huella);
        }
        fase = `${nombre}: vuelta`;
        await evaluar(`(() => { const e = document.querySelectorAll('.pieza .pieza-control input')[${j}];
          e.value = e.dataset.antes; e.dispatchEvent(new Event('input')); })()`);
        if (inicio) huellas.add((await evaluar(MIRAR)).huella);
        s.cambia = huellas.size > 1;
        r.deslizadores.push(s);
      }
      // si se anima (▶): que la animación cambie el dibujo, y pararla (la captura, como estaba)
      if (inicio && await evaluar(`!!document.querySelector('.pieza .pieza-animar')`)) {
        fase = 'animación';
        const antesAnim = (await evaluar(MIRAR)).huella;
        await evaluar(`document.querySelector('.pieza .pieza-animar').click()`);
        await espera(800);
        const durante = (await evaluar(MIRAR)).huella;
        await evaluar(`(() => { const b = document.querySelector('.pieza .pieza-animar'); if (b.classList.contains('andando')) b.click();
          const e = b.parentElement.querySelector('input'); e.value = e.dataset.antes || e.value; e.dispatchEvent(new Event('input')); })()`);
        r.animacion = { cambia: durante !== antesAnim };
      }
      // si cuenta un algoritmo paso a paso: hasta el final, y vuelta al principio (la captura, del primero)
      if (await evaluar(`!!document.querySelector('.pieza .pieza-pasos')`)) {
        fase = 'pasos';
        r.pasos = await evaluar(`(() => { const b = document.querySelectorAll('.pieza .pieza-pasos .pieza-boton'); let k = 1;
          while (!b[2].disabled && k < 5000) { b[2].click(); k++; } b[0].click(); return k; })()`);
      }
      // la tabla de datos (cuántas filas) y las fórmulas TeX: con errores de MathJax, o sin dibujar (tras esperarlo)
      r.tabla = await evaluar(`(() => { const t = document.querySelector('.pieza table.pieza-datos'); return t ? t.tBodies[0].rows.length : null; })()`);
      if (await evaluar(`!!document.querySelector('.pieza [data-tex]')`)) {
        fase = 'fórmulas';
        for (let i = 0; i < 40; i++) {
          await espera(250);
          r.formulas = await evaluar(`(() => { const d = document.querySelector('.pieza');
            const malas = [...d.querySelectorAll('mjx-merror')].map(e => e.getAttribute('data-mjx-error') || e.textContent).slice(0, 3);
            const crudas = [...d.querySelectorAll('[data-tex]')].filter(e => /\\\\\\(|\\\\\\[/.test(e.textContent)).map(e => e.textContent.slice(0, 60)).slice(0, 3);
            return {malas, crudas}; })()`);
          if (!r.formulas.crudas.length) break;
        }
      }
      if (p.captura) {
        fase = 'captura';
        const caja = await evaluar(`(() => { const d = document.querySelector('.pieza'); d.scrollIntoView(); const q = d.getBoundingClientRect();
          return {x: q.left + scrollX, y: q.top + scrollY, w: q.width, h: q.height}; })()`);
        const foto = await cmd('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true,
          clip: { x: Math.max(0, caja.x - 8), y: Math.max(0, caja.y - 8), width: caja.w + 16, height: caja.h + 16, scale: 1 } });
        if (foto.data) { writeFileSync(p.captura, Buffer.from(foto.data, 'base64')); r.captura = p.captura; }
      }
    }
  } catch (e) {
    errores.push({ fase, texto: String(e.message || e).split('\n')[0] });
  }
  salida.push(r);
}
writeFileSync(ficheroSalida, JSON.stringify(salida, null, 1));
try { rmSync(carpetaTmp, { recursive: true, force: true }); } catch { }
acabar(0);
