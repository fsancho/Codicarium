// portal/motor/recursos/portada.js — LA PORTADA de una biblioteca de códices (paginas/bibliotheca.html): el campo de
// conceptos con su buscador, las piezas de «Pruébalo» y el estante. Los datos: window.PORTADA (los pone portada.jl en la
// página), portada.json y definiciones.json. Los textos, {{tjs:…}}: generar.jl los pone en el idioma de la página.
(() => {
const Q = window.PORTADA, $ = s => document.querySelector(s), quieto = matchMedia('(prefers-reduced-motion: reduce)').matches;
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const fmt = (s, o) => s.replace(/\{(\w+)\}/g, (_, k) => o[k]);
const llano = s => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const pide = f => fetch(Q.raiz + f + '?v=' + Q.version).then(r => { if (!r.ok) throw new Error(f); return r.json(); });
// los códices que tienen conceptos en el campo, por su número en él (l)
const LIB = []; Q.libros.forEach(b => { if (b.l >= 0) LIB[b.l] = b; });
const COLOR = LIB.map((_, l) => Q.colores[l % Q.colores.length]), GRIS = '#5d6470', color = l => l >= 0 ? COLOR[l] : GRIS;
const N = 0, L = 1, CAP = 2, ALIAS = 3, X = 4;                      // (un concepto: nombre, códice, capítulo, alias y su sitio)
let D = null, C = [], n = 0, DEF = null, usan = [], otros = [], busca = [], centros = [], P = new Float32Array(0);
const def = pide('portada.json').then(d => { D = d; montar(); return pide('definiciones.json'); }).then(d => { DEF = d; });
def.catch(() => { if (!D) sinCampo(); });
// (el nombre y la definición de una idea, con sus fórmulas si las tiene: formulas.js; DEF, la definición en texto corriente, su
//  dirección, su nodo y, si llevan fórmulas, la definición y el nombre con ellas)
const conFormulas = window.FORMULAS || {html: (s, llano) => esc(llano ?? s), dibujar() {}}, nombre = i => conFormulas.html(DEF?.[i]?.[4] || C[i][N], C[i][N]), definicion = i => conFormulas.html(DEF[i]?.[3] || DEF[i]?.[0], DEF[i]?.[0]);
const donde = i => LIB[C[i][L]].corto + ' › ' + D.caps[C[i][CAP]];
const grado = i => usan[i].length;

// ── El campo de conceptos: puntos y líneas en un lienzo normal; la perspectiva, a mano ──
const lienzo = $('#campo'), g = lienzo.getContext('2d');
let W, H, giro = 0, reloj = 0, elegido = -1, encima = -1, marcados = null, visible = true, parado = quieto, aparece = quieto ? 1 : 0;
const cam = {x: 0, y: 0, z: 0, zoom: 1}, meta = {x: 0, y: 0, z: 0, zoom: 1};
function medir() { const r = lienzo.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1); W = r.width; H = r.height; lienzo.width = W * d; lienzo.height = H * d; g.setTransform(d, 0, 0, d, 0, 0); }
const ancho = () => innerWidth > 900;
function proyectar(x, y, z, o, k) {
  const e = aparece * (2 - aparece) * (LIB.length < 3 ? .8 : 1), cx = ancho() ? W * .725 : W / 2, r = ancho() ? Math.min(W * .325, H * .58) : Math.min(W * .5, H * .62);
  x = x * e - cam.x; y = y * e - cam.y; z = z * e - cam.z;
  const s = Math.sin(giro), c = Math.cos(giro), a = x * c + z * s, b = z * c - x * s, f = 2.6 / (2.6 + b);
  o[k] = cx + a * r * f * cam.zoom; o[k + 1] = (H - 26) / 2 + y * r * f * cam.zoom; o[k + 2] = f;
}
function pintar() {
  if (!D) return;
  g.clearRect(0, 0, W, H);
  for (let i = 0; i < n; i++) proyectar(C[i][X], C[i][X + 1], C[i][X + 2], P, i * 3);
  const foco = elegido >= 0 ? elegido : encima, vecinos = foco >= 0 ? new Set([...D.req[foco].map(r => r[0]), ...usan[foco], ...otros[foco]]) : null;
  const apagado = marcados || elegido >= 0;
  g.lineWidth = .7;
  for (let l = 0; l < COLOR.length; l++) { g.strokeStyle = COLOR[l]; g.globalAlpha = apagado ? .05 : .13; g.beginPath();
    for (let i = 0; i < n; i++) if (C[i][L] === l) for (const [j] of D.req[i]) { g.moveTo(P[i * 3], P[i * 3 + 1]); g.lineTo(P[j * 3], P[j * 3 + 1]); } g.stroke(); }
  g.strokeStyle = '#5d6470'; g.globalAlpha = apagado ? .06 : .26; g.setLineDash([2, 4]); g.beginPath();
  for (const [a, b] of D.pu) { g.moveTo(P[a * 3], P[a * 3 + 1]); g.lineTo(P[b * 3], P[b * 3 + 1]); } g.stroke(); g.setLineDash([]);
  for (let i = 0; i < n; i++) { const si = marcados && marcados.has(i), f = P[i * 3 + 2];
    g.globalAlpha = apagado && !si ? .16 : Math.min(1, .3 + (f - .7) * 1.0); g.fillStyle = COLOR[C[i][L]]; g.beginPath();
    g.arc(P[i * 3], P[i * 3 + 1], (1.1 + Math.min(3.4, grado(i) * .22)) * f * (si ? 1.7 : 1) * Math.sqrt(cam.zoom), 0, 7); g.fill(); }
  g.globalAlpha = 1; g.textBaseline = 'middle';
  if (foco >= 0) {
    const x = P[foco * 3], y = P[foco * 3 + 1];
    for (const j of vecinos) { g.strokeStyle = COLOR[C[j][L]]; g.globalAlpha = .65; g.lineWidth = 1.1; g.beginPath(); g.moveTo(x, y); g.lineTo(P[j * 3], P[j * 3 + 1]); g.stroke();
      g.globalAlpha = 1; g.fillStyle = COLOR[C[j][L]]; g.beginPath(); g.arc(P[j * 3], P[j * 3 + 1], 3.4, 0, 7); g.fill(); }
    g.fillStyle = COLOR[C[foco][L]]; g.beginPath(); g.arc(x, y, 6.5, 0, 7); g.fill(); g.strokeStyle = '#fff'; g.lineWidth = 2; g.stroke();
    const puestas = []; letrero(foco, 17, puestas);
    if (elegido >= 0) [...vecinos].sort((a, b) => grado(b) - grado(a)).slice(0, 7).forEach(j => letrero(j, 13.5, puestas));
  } else if (!marcados && aparece > .7) {
    const o = [0, 0, 0]; g.font = (ancho() ? 19 : 12.5) + 'px "Playfair Display",Georgia,serif'; g.textAlign = 'center'; g.globalAlpha = Math.min(1, (aparece - .7) * 3.4);
    centros.forEach((c, l) => { proyectar(...c, o, 0); const m = g.measureText(LIB[l].corto).width / 2 + 4; o[0] = Math.max(m, Math.min(W - m, o[0])); g.lineWidth = 5; g.strokeStyle = 'rgba(255,255,255,.92)'; g.lineJoin = 'round'; g.strokeText(LIB[l].corto, o[0], o[1]); g.fillStyle = COLOR[l]; g.fillText(LIB[l].corto, o[0], o[1]); });
    g.globalAlpha = 1;
  }
}
function letrero(i, t, puestas) {                    // (los que chocan con otro no se escriben)
  g.font = `${t}px Palatino,Georgia,serif`; let s = C[i][N]; if (s.length > 38) s = s.slice(0, 36) + '…';
  const w = g.measureText(s).width, der = P[i * 3] + w + 12 < W; g.textAlign = 'left';
  const x = der ? P[i * 3] + 10 : P[i * 3] - 10 - w, y = P[i * 3 + 1], limite = ancho() ? W * .5 - 40 : 0;
  if (puestas.length && (x < limite || y < 10 || y > H - 34 || puestas.some(q => x < q[0] + q[2] && q[0] < x + w && Math.abs(y - q[1]) < 19))) return;
  puestas.push([x, y, w]); g.lineWidth = 4; g.lineJoin = 'round'; g.strokeStyle = 'rgba(255,255,255,.93)'; g.strokeText(s, x, y); g.fillStyle = COLOR[C[i][L]]; g.fillText(s, x, y);
}
let pedido = 0;
function paso(t) {
  pedido = 0; const dt = Math.min(50, t - (paso.t || t)); paso.t = t;
  if (!parado) { reloj += dt; giro = Math.sin(reloj / 9000) * .42; }
  if (aparece < 1) aparece = Math.min(1, aparece + dt / 1500);
  let quedan = false; const k = quieto ? 1 : 1 - Math.pow(.004, dt / 1000);
  for (const q in cam) { const e = meta[q] - cam[q]; if (Math.abs(e) > .001) { cam[q] += e * k; quedan = true; } else cam[q] = meta[q]; }
  pintar();
  if (visible && (!parado || quedan || aparece < 1)) seguir(); else paso.t = 0;
}
function seguir() { if (!pedido) pedido = requestAnimationFrame(paso); }
new IntersectionObserver(e => { visible = e[0].isIntersecting; if (visible) seguir(); }).observe(lienzo);
new ResizeObserver(() => { medir(); pintar(); }).observe(lienzo);
$('#pausa').onclick = e => { parado = !parado; e.target.textContent = parado ? {{tjs:Reanudar el movimiento}} : {{tjs:Parar el movimiento}}; seguir(); };
// (los datos llegan después que la página: el campo aparece al llegar)
function montar() {
  C = D.c; n = C.length; if (!n) return sinCampo();
  P = new Float32Array(n * 3); usan = C.map(() => []); otros = C.map(() => []);
  D.req.forEach((rs, i) => rs.forEach(([j]) => usan[j].push(i)));
  D.pu.forEach(([a, b]) => { otros[a].push(b); otros[b].push(a); });
  busca = C.map(c => [llano(c[N]), llano(c[ALIAS])]);
  centros = LIB.map((_, l) => { const m = [0, 0, 0]; let k = 0; C.forEach(c => { if (c[L] === l) { k++; for (let j = 0; j < 3; j++) m[j] += c[X + j]; } }); return m.map(v => v / (k || 1)); });
  $('#leyenda').textContent = fmt({{tjs:Cada punto, una de las {n} ideas que explican los códices; cada línea, una que necesita otra.}}, {n});
  $('#pausa').hidden = false; if (parado) $('#pausa').textContent = {{tjs:Mover el grafo}};   // (con las animaciones quitadas en el equipo, empieza quieto)
  $('#sugerencias').hidden = !Q.ejemplos.length;
  medir(); pintar(); seguir(); if (caja.value) caja.dispatchEvent(new Event('input'));
}
function sinCampo() { $('#entrada').classList.add('sin-campo'); }
function cerca(e) { const r = lienzo.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top; let m = 200, q = -1;
  for (let i = 0; i < n; i++) { const d = (P[i * 3] - x) ** 2 + (P[i * 3 + 1] - y) ** 2; if (d < m) { m = d; q = i; } } return q; }
lienzo.addEventListener('pointermove', e => { const q = cerca(e); if (q !== encima) { encima = q; lienzo.style.cursor = q >= 0 ? 'pointer' : ''; seguir(); if (parado) pintar(); } });
lienzo.addEventListener('pointerleave', () => { encima = -1; seguir(); });
lienzo.addEventListener('click', e => { const q = cerca(e); if (q >= 0) elegir(q); else if (elegido >= 0) soltar(); });

// ── La ficha de una idea ──
async function elegir(i) {
  if (!D) return;
  elegido = i; marcados = null; encima = -1; Object.assign(meta, {x: C[i][X], y: C[i][X + 1], z: C[i][X + 2], zoom: 2.5});
  seguir(); try { await def; } catch { DEF ||= []; } if (elegido !== i) return;
  const c = C[i], [, url, nodo] = DEF[i] || ['', ''], lazos = js => js.map(j => `<button class="lazo" type="button" data-i="${j}">${nombre(j)}</button>`).join('');
  const antes = D.req[i].map(r => r[0]).slice(0, 4), luego = [...usan[i]].sort((a, b) => grado(b) - grado(a)).slice(0, 4), tb = otros[i].slice(0, 3);
  $('#ficha').innerHTML = `<h3>${nombre(i)}</h3><p class="donde"><span class="punto" style="--c:${COLOR[c[L]]}"></span>${esc(donde(i))}</p><p>${definicion(i)}</p>
    ${antes.length ? `<p class="rel"><b>${ {{tjs:Se apoya en}} }</b> ${lazos(antes)}</p>` : ''}${luego.length ? `<p class="rel"><b>${ {{tjs:Lleva a}} }</b> ${lazos(luego)}</p>` : ''}
    ${tb.length ? `<p class="rel"><b>${ {{tjs:En otro códice:}} }</b> ${tb.map(j => `<button class="lazo" type="button" data-i="${j}">${nombre(j)} (${esc(LIB[C[j][L]].corto)})</button>`).join('')}</p>` : ''}
    <p class="pie">${url ? `<a class="boton" href="${esc(url)}">${ {{tjs:Leer la explicación}} }</a>` : ''}${nodo && Q.indice ? `<a href="${esc(Q.indice)}?v=${encodeURIComponent(nodo)}">${ {{tjs:Ver su vecindario}} }</a>` : ''}<button class="lazo" type="button" data-cerrar>${ {{tjs:Volver a verlo todo}} }</button></p>`;
  $('#ficha').hidden = false; conFormulas.dibujar($('#ficha')); $('#sugerencias').hidden = $('.lema').hidden = true; cerrarLista(); seguir();
}
function soltar() { elegido = -1; marcados = null; $('#ficha').hidden = true; $('#sugerencias').hidden = $('.lema').hidden = false; $('#buscar').value = ''; Object.assign(meta, {x: 0, y: 0, z: 0, zoom: 1}); seguir(); }
$('#ficha').addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; if ('cerrar' in b.dataset) { soltar(); $('#buscar').focus(); } else elegir(+b.dataset.i); });
Q.ejemplos.forEach(e => { const b = document.createElement('button'); b.type = 'button'; b.textContent = e.texto; b.onclick = () => elegir(e.i); $('#sugerencias').append(b); });

// ── El buscador: ideas, capítulos y códices ──
const caja = $('#buscar'), lista = $('#resultados'); let filas = [], sel = -1;
let _caps = null;
const capitulos = () => _caps ||= Q.libros.flatMap((b, k) => ((D.partes || [])[k] || []).flatMap(p => p.u.map(u => ({l: b.l, k, t: u[0], u: b.web + u[1], q: llano(u[0] + ' ' + u[2])}))));
function cerrarLista() { lista.hidden = true; caja.setAttribute('aria-expanded', 'false'); caja.removeAttribute('aria-activedescendant'); sel = -1; }
caja.addEventListener('input', () => {
  const q = llano(caja.value.trim()), ps = q.split(/\s+/); if (!D) return; if (q.length < 2) { cerrarLista(); marcados = null; if (elegido < 0) seguir(); return; }
  if (elegido >= 0) { elegido = -1; $('#ficha').hidden = true; $('.lema').hidden = $('#sugerencias').hidden = false; Object.assign(meta, {x: 0, y: 0, z: 0, zoom: 1}); }
  const hallados = [];
  busca.forEach(([a, b], i) => { const todo = a + ' ' + b; if (!ps.every(p => todo.includes(p))) return;
    hallados.push([(a === q ? 100 : a.startsWith(q) ? 60 : a.includes(q) ? 40 : 10) + Math.min(20, grado(i)) - a.length / 10, i]); });
  hallados.sort((a, b) => b[0] - a[0]); marcados = new Set(hallados.map(h => h[1])); 
  const caps = capitulos().filter(c => ps.every(p => c.q.includes(p))).slice(0, 2), libs = Q.libros.map((b, k) => ({b, k})).filter(({b}) => ps.every(p => llano(b.busca).includes(p))).sort((x, y) => llano(y.b.titulo).includes(q) - llano(x.b.titulo).includes(q)).slice(0, 2);
  filas = [...libs.map(({b, k}) => ({l: b.l, t: b.titulo, s: {{tjs:Códice}}, ir: () => { cerrarLista(); if (b.aparte) location.href = b.web; else abrir(k, true); }})), ...hallados.slice(0, 7).map(([, i]) => ({l: C[i][L], t: C[i][N], s: donde(i), ir: () => { caja.value = C[i][N]; elegir(i); }})),
           ...caps.map(c => ({l: c.l, t: c.t, s: fmt({{tjs:Capítulo de {codice}}}, {codice: Q.libros[c.k].titulo}), ir: () => { location.href = c.u; }}))];
  lista.innerHTML = filas.map((f, k) => `<li role="option" id="r${k}" aria-selected="false"><span class="punto" style="--c:${color(f.l)}"></span>${esc(f.t)}<small>${esc(f.s)}</small></li>`).join('')
    || `<li class="nada">${ {{tjs:Ninguna idea con ese nombre. Prueba con una palabra más general, o mira los códices más abajo.}} }</li>`;
  lista.hidden = false; caja.setAttribute('aria-expanded', 'true'); sel = -1; seguir(); if (parado) pintar();
});
caja.addEventListener('keydown', e => {
  if (e.key === 'Escape') { cerrarLista(); soltar(); return; } if (lista.hidden || !filas.length) return;
  if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); sel = (sel + (e.key === 'ArrowDown' ? 1 : filas.length + (sel < 0 ? 0 : -1))) % filas.length;
    [...lista.children].forEach((li, k) => li.setAttribute('aria-selected', k === sel)); caja.setAttribute('aria-activedescendant', 'r' + sel); lista.children[sel].scrollIntoView({block: 'nearest'}); }
  if (e.key === 'Enter') { e.preventDefault(); filas[Math.max(0, sel)].ir(); }
});
lista.addEventListener('mousedown', e => { const li = e.target.closest('[role=option]'); if (li) { e.preventDefault(); filas[[...lista.children].indexOf(li)].ir(); } });
caja.addEventListener('blur', () => setTimeout(cerrarLista, 120));

// ── «Pruébalo»: unas piezas de la colección (pruebalo.toml), al azar entre las activas; una de cada tipo, si puede ser ──
const mesa = $('#pruebalo'), HECHAS = {}; let puestas = [];
const azar = xs => xs[Math.floor(Math.random() * xs.length)];
function escoger() {
  const pedida = new URLSearchParams(location.search).get('prueba'), activas = Q.piezas.filter(p => p.activa || p.id === pedida);
  let antes = []; try { antes = JSON.parse(localStorage.getItem('biblioteca-pruebalo')) || []; } catch {}
  const salen = [], de = xs => { const nuevas = xs.filter(p => !antes.includes(p.id)); return azar(nuevas.length ? nuevas : xs); };
  const tipos = [...new Set(activas.map(p => p.tipo))];
  if (Q.cuantas < tipos.length) tipos.sort(() => Math.random() - .5);
  for (const t of tipos.slice(0, Q.cuantas)) salen.push(activas.find(p => p.id === pedida && p.tipo === t) || de(activas.filter(p => p.tipo === t)));
  while (salen.length < Math.min(Q.cuantas, activas.length)) salen.push(de(activas.filter(p => !salen.includes(p))));
  if (pedida) salen.sort((a, b) => (b.id === pedida) - (a.id === pedida)); else salen.sort((a, b) => Q.piezas.indexOf(a) - Q.piezas.indexOf(b));
  try { localStorage.setItem('biblioteca-pruebalo', JSON.stringify(salen.map(p => p.id))); } catch {}
  return salen;
}
function ponerMesa() {
  puestas = escoger(); mesa.hidden = !puestas.length; if (mesa.hidden) return;
  mesa.querySelector('.modos').innerHTML = puestas.map((p, k) => `<button role="tab" id="m${k}" aria-controls="p${k}"><b>${esc(p.pestana)}</b><span>${esc(p.subtitulo)}</span></button>`).join('');
  mesa.querySelector('.tablero').innerHTML = puestas.map((p, k) => `<div role="tabpanel" id="p${k}" aria-labelledby="m${k}" hidden><div class="pieza"></div>
    <p class="pasa">${p.texto} ${p.enlace ? `<a hidden data-i="${p.i}">${p.enlace}</a>` : ''}</p></div>`).join('');
  const bs = [...mesa.querySelectorAll('.modos button')];
  bs.forEach((b, k) => { b.onclick = () => modo(k); b.onkeydown = e => { const d = {ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1}[e.key]; if (d) { e.preventDefault(); modo((k + d + bs.length) % bs.length, true); } }; });
  $('#otras').hidden = Q.piezas.filter(p => p.activa).length <= puestas.length && !puestas.some(p => p.destinos?.length > 1);
  def.then(() => mesa.querySelectorAll('.pasa a[data-i]').forEach(a => { const u = DEF[+a.dataset.i]?.[1]; if (u) { a.href = u; a.hidden = false; } })).catch(() => {});
  if (ponerMesa.cerca) modo(0);
}
function modo(k, foco) {
  mesa.querySelectorAll('.modos button').forEach((b, i) => { b.setAttribute('aria-selected', i === k); b.tabIndex = i === k ? 0 : -1; $('#p' + i).hidden = i !== k; if (foco && i === k) b.focus(); });
  const caja = $('#p' + k + ' .pieza'); if (caja.dataset.hecha) return; caja.dataset.hecha = 1;
  ({figura, codigo, camino})[puestas[k].tipo](caja, puestas[k]);
}
// lo que usan las figuras (pruebalo/<figura>.js): el punto rojo, el arrastre (con el ratón, el dedo o las flechas) y los números
const U = {esc, numero: (v, k) => v.toFixed(k).replace('.', document.documentElement.lang === 'en' ? '.' : ','),
  punto(h, x, y, cv) { const r = cv.width / (cv.clientWidth || cv.width); h.beginPath(); h.arc(x, y, 8 * Math.max(1, r * .95), 0, 7); h.fillStyle = '#b3261e'; h.fill(); h.lineWidth = 2.5 * Math.max(1, r); h.strokeStyle = '#fff'; h.stroke(); },
  arrastrar(cv, mover, flecha) {
    let tira = false, sig = null;
    const aqui = (e, empieza) => { const r = cv.getBoundingClientRect(), q = [(e.clientX - r.left) / r.width, (e.clientY - r.top) / r.height, empieza];
      if (empieza) return mover(...q); if (!sig) requestAnimationFrame(() => { mover(...sig); sig = null; }); sig = q; };
    cv.onpointerdown = e => { tira = true; cv.setPointerCapture(e.pointerId); aqui(e, true); }; cv.onpointermove = e => tira && aqui(e, false); cv.onpointerup = cv.onpointercancel = () => { tira = false; };
    cv.onkeydown = e => { const d = {ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1]}[e.key]; if (d) { e.preventDefault(); flecha(...d); } };
  }};
function figura(caja, p) {
  const ya = () => window.PRUEBALO[p.figura](caja, U); if (window.PRUEBALO?.[p.figura]) return ya();
  const s = document.createElement('script'); s.src = 'pruebalo/' + p.figura + '.js?v=' + Q.version; s.onload = ya; s.onerror = () => { caja.textContent = {{tjs:No se ha podido cargar la figura.}}; }; document.head.append(s);
}
// el código: se ejecuta de verdad, en un Worker (si no acaba en 2 s, se para)
function codigo(caja, p) {
  caja.innerHTML = `<div class="codigo"><div class="editor"><textarea class="fuente" spellcheck="false" rows="13" aria-label="${esc({{tjs:Código de JavaScript, editable}})}"></textarea>
      <div class="botones"><button class="boton" type="button">${ {{tjs:Ejecutar}} }</button><span class="reglas">${esc(p.grupo_botones)} ${p.botones.map((b, k) => `<button type="button" data-k="${k}">${esc(b.texto)}</button>`).join('')}</span></div></div>
    <figure><canvas width="482" height="300" role="img" aria-label="${esc({{tjs:Lo que dibuja el código}})}"></canvas><figcaption role="status"></figcaption></figure></div>`;
  const f = caja.querySelector('textarea'), cv = caja.querySelector('canvas'), dice = caja.querySelector('figcaption'); f.value = p.fuente; let obrero;
  const src = `let F=[];const fila=f=>Array.from(f,x=>x?1:0),pinta=f=>{if(Array.isArray(f[0]))F=f.map(fila);else if(F.length<600)F.push(fila(f))};onmessage=e=>{try{new Function('pinta','paint',e.data)(pinta,pinta);postMessage({F})}catch(x){postMessage({F,error:String(x.message)})}}`;
  function ejecutar() {
    obrero?.terminate(); dice.textContent = {{tjs:Ejecutando…}}; const h = cv.getContext('2d');
    obrero = new Worker(URL.createObjectURL(new Blob([src], {type: 'text/javascript'})));
    const fin = setTimeout(() => { obrero.terminate(); dice.textContent = {{tjs:Lo he parado: llevaba más de 2 segundos. ¿Un bucle que no acaba?}}; }, 2000);
    obrero.onmessage = ({data: {F, error}}) => { clearTimeout(fin); const an = Math.max(1, ...F.map(x => x.length)), k = Math.max(1, Math.floor(482 / an));
      cv.width = an * k; cv.height = Math.max(1, F.length) * k; h.fillStyle = '#fff'; h.fillRect(0, 0, cv.width, cv.height); h.fillStyle = '#1d3a5f';
      F.forEach((x, y) => x.forEach((v, j) => { if (v) h.fillRect(j * k, y * k, k, k); }));
      dice.textContent = error ? {{tjs:Error:}} + ' ' + error : F.length === 1 ? {{tjs:1 fila.}} : fmt({{tjs:{n} filas, de arriba abajo.}}, {n: F.length}); };
    obrero.postMessage(f.value);
  }
  caja.querySelector('.boton').onclick = ejecutar; f.onkeydown = e => { if (e.key === 'Enter' && (e.ctrlKey || e.metaKey || e.shiftKey)) { e.preventDefault(); ejecutar(); } };
  caja.querySelectorAll('.reglas button').forEach(b => b.onclick = () => { const q = p.botones[+b.dataset.k]; f.value = f.value.replace(new RegExp(q.busca), () => q.pon); ejecutar(); });
  ejecutar();
}
// el camino mínimo hasta una idea, con los requisitos del mapa
async function camino(caja, p) {
  try { await def; } catch { return; }
  // (una idea de su lista, al azar: ninguna se repite hasta que han salido todas)
  let vistas = []; try { vistas = JSON.parse(localStorage.getItem('biblioteca-caminos')) || []; } catch {}
  let quedan = p.destinos.filter(d => !vistas.includes(d.texto)); if (!quedan.length) { quedan = p.destinos.filter(d => d.texto !== vistas[vistas.length - 1]); vistas = vistas.slice(-1); }
  const meta = azar(quedan.length ? quedan : p.destinos), destino = meta.i, l = LIB[C[destino][L]];
  try { localStorage.setItem('biblioteca-caminos', JSON.stringify([...vistas, meta.texto])); } catch {}
  let sabidos = new Set(), abierto = destino;
  caja.innerHTML = `<p class="meta">${ {{tjs:Quiero llegar a}} } <strong>${esc(meta.texto)}</strong> <span lang="${esc(l.idioma)}">${esc(l.titulo)}</span></p><p class="nota"></p><ol class="camino"></ol>${Q.itinerarios ? `<p class="nota"><a href="itinera.html">${ {{tjs:Itinerarios preparados, de un códice a otro}} }</a></p>` : ''}`;
  const nota = caja.querySelector('.nota'), lista = caja.querySelector('ol');
  const hasta = i => { const o = [], v = new Set(); (function ir(k) { if (v.has(k) || (sabidos.has(k) && k !== i)) return; v.add(k); D.req[k].filter(r => r[1]).forEach(r => ir(r[0])); o.push(k); })(i); return o; };
  function pintarlo() {
    const pasos = hasta(destino), k = pasos.length - 1;
    nota.textContent = (k > 1 ? fmt({{tjs:Antes hacen falta {n} ideas, en este orden.}}, {n: k}) : k ? {{tjs:Antes hace falta una idea.}} : {{tjs:Ya puedes ir directamente.}}) + ' ';
    if (sabidos.size) { const b = document.createElement('button'); b.className = 'lazo'; b.textContent = {{tjs:Empezar de nuevo}}; b.onclick = () => { sabidos.clear(); pintarlo(); }; nota.append(b); }
    lista.innerHTML = pasos.map(i => `<li><button type="button" class="paso" data-i="${i}" aria-expanded="${i === abierto}">${nombre(i)}</button>${i === destino ? '' : `<button type="button" class="se" data-se="${i}" aria-label="${esc(fmt({{tjs:Ya sé: {idea}}}, {idea: C[i][N]}))}">${ {{tjs:ya lo sé}} }</button>`}
      ${i === abierto ? `<p>${definicion(i)} <a href="${esc(DEF[i][1])}">${ {{tjs:Leerlo}} }</a></p>` : ''}</li>`).join('');
    conFormulas.dibujar(lista);
  }
  lista.onclick = e => { const b = e.target.closest('button'); if (!b) return; if (b.dataset.se) sabidos.add(+b.dataset.se); else abierto = abierto === +b.dataset.i ? -1 : +b.dataset.i; pintarlo(); };
  pintarlo();
}
$('#otras').onclick = () => { ponerMesa(); mesa.querySelector('.modos button').focus(); };
// (la primera pieza se hace al acercarse a ella)
new IntersectionObserver((e, o) => { if (e[0].isIntersecting) { o.disconnect(); ponerMesa.cerca = true; if (puestas.length) modo(0); } }, {rootMargin: '400px'}).observe(mesa);
ponerMesa();

// ── El estante: elegir un códice enseña lo que tiene dentro (sin JavaScript, es el enlace a su web) ──
const estanteria = $('#estanteria'), dentro = document.createElement('div'); dentro.className = 'dentro'; dentro.id = 'dentro'; let libro = -1;
const tomos = estanteria ? [...estanteria.querySelectorAll('.libro')] : [];
tomos.forEach(t => { t.setAttribute('role', 'button'); t.setAttribute('aria-expanded', 'false');
  t.onclick = e => { if (e.ctrlKey || e.metaKey || e.shiftKey) return; e.preventDefault(); abrir(+t.dataset.b); }; t.onkeydown = e => { if (e.key === ' ') { e.preventDefault(); abrir(+t.dataset.b); } }; });
// (debajo de su fila: tras el último grupo que está a su misma altura)
function colocar() { if (libro < 0) return; dentro.remove(); const mio = tomos.find(t => +t.dataset.b === libro).closest('.grupo'), gs = [...estanteria.querySelectorAll('.grupo')];
  gs.filter(x => Math.abs(x.offsetTop - mio.offsetTop) < 8).pop().after(dentro); }
addEventListener('resize', colocar);
function abrir(k, bajar) {
  const cierra = k === libro && !bajar; tomos.forEach(t => t.setAttribute('aria-expanded', +t.dataset.b === k && !cierra)); if (cierra) { libro = -1; dentro.remove(); return; } libro = k;
  const b = Q.libros[k], ps = (D?.partes || [])[k] || [], y = b.cifras.slice(0, -1).join(', '), z = b.cifras[b.cifras.length - 1];
  const abierta = ps.length > 1 && ps[0].u.length < 3 ? 1 : 0;
  dentro.innerHTML = `<div lang="${esc(b.idioma)}"><h3>${esc(b.titulo)}</h3><p class="autor">${esc(b.autor)}</p><p>${esc(b.descripcion)}</p></div>
    <div class="capitulos" lang="${esc(b.idioma)}">${ps.map((p, i) => `<details ${i === abierta ? 'open' : ''}><summary>${esc(p.t)} <span lang="${document.documentElement.lang}">${p.u.length === 1 ? {{tjs:1 capítulo}} : fmt({{tjs:{n} capítulos}}, {n: p.u.length})}</span></summary><ul>${p.u.map(u => `<li><a href="${esc(b.web + u[1])}">${esc(u[0])}</a>${u[2] ? `<small>${esc(u[2])}</small>` : ''}</li>`).join('')}</ul></details>`).join('')}</div>`;
  const pie = document.createElement('div'); pie.lang = document.documentElement.lang;
  pie.innerHTML = `${z ? `<p class="nota">${esc(y ? fmt({{tjs:{unos} y {otro}.}}, {unos: y, otro: z}) : z + '.')}</p>` : ''}
    ${b.cursos.length ? `<p class="nota">${ {{tjs:Cursos que lo usan:}} } ${b.cursos.map(c => `<a href="${esc(c[1])}">${esc(c[0])}</a>`).join(', ')}.</p>` : ''}
    <p class="acc"><a class="boton" href="${esc(b.web)}">${ {{tjs:Abrir el códice}} }</a>${b.enlaces.map(e => `<a href="${esc(e[1])}">${esc(e[0])}</a>`).join('')}</p>${b.licencia ? `<p class="nota">${ {{tjs:Licencia:}} } ${esc(b.licencia)}</p>` : ''}`;
  dentro.firstElementChild.append(pie); colocar();
  (bajar ? tomos.find(t => +t.dataset.b === k) : dentro).scrollIntoView({behavior: quieto ? 'auto' : 'smooth', block: bajar ? 'start' : 'nearest'});
}
document.fonts?.ready.then(() => { if (D) { medir(); pintar(); } });
})();
