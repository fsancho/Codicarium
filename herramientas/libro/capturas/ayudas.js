// ayudas.js — lo que comparten las acciones de capturas.jl (van, con la acción, dentro de una función asíncrona)
//
//   esperar(ms), hasta(condición, ms)   esperar un tiempo, o a que algo ocurra (devuelve su valor, o null)
//   q(css), qq(css)                     un elemento, o la lista de todos
//   pulsar(elemento | texto, [css])     un clic (por el texto: el primer botón o enlace que lo contiene)
//   marco(x, y, ancho, alto)            el recuadro de la página que se captura (#__marco)
//   marcoDe(elementos, {izq, der, arr, aba, max})   el recuadro que abarca esos elementos, con margen
//
// navegador.mjs captura el elemento con 10 px de margen alrededor: marco() ya los descuenta.
// (el botón flotante del asistente no sale en las capturas, salvo en la suya: SIN_ASISTENTE = false)
let SIN_ASISTENTE = true;
const esperar = ms => new Promise(r => setTimeout(r, ms));
async function hasta(cond, max = 60000) {
  const t = Date.now();
  while (Date.now() - t < max) { try { const v = cond(); if (v) return v; } catch (e) {} await esperar(250); }
  return null;
}
const q = s => document.querySelector(s), qq = s => [...document.querySelectorAll(s)];
function pulsar(x, css = 'button, a, summary, label') {
  const e = typeof x === 'string' ? qq(css).find(b => b.textContent.includes(x)) : x;
  if (!e) throw new Error('No encuentro: ' + x);
  e.click(); return e;
}
function marco(x, y, w, h) {
  if (SIN_ASISTENTE && !q('#__sin_asistente')) {
    const st = document.createElement('style'); st.id = '__sin_asistente';
    st.textContent = '.asis-flotantes, .asis-boton { visibility: hidden !important; }'; document.body.appendChild(st);
  }
  let m = q('#__marco');
  if (!m) { m = document.createElement('div'); m.id = '__marco'; m.style.cssText = 'position:absolute;pointer-events:none;z-index:-1'; document.body.appendChild(m); }
  Object.assign(m.style, {left: (x + 10) + 'px', top: (y + 10) + 'px', width: Math.max(0, w - 20) + 'px', height: Math.max(0, h - 20) + 'px'});
  return [x, y, w, h];
}
function marcoDe(els, o = {}) {
  els = [].concat(els).filter(Boolean);
  const bs = els.map(e => e.getBoundingClientRect());
  const x = Math.min(...bs.map(b => b.left)) - (o.izq || 0), y = Math.min(...bs.map(b => b.top)) + scrollY - (o.arr || 0);
  const x2 = Math.max(...bs.map(b => b.right)) + (o.der || 0), y2 = Math.max(...bs.map(b => b.bottom)) + scrollY + (o.aba || 0);
  return marco(Math.max(0, x), Math.max(0, y), x2 - Math.max(0, x), Math.min(y2 - Math.max(0, y), o.max || 3000));
}
// Como marcoDe, pero el recuadro va DENTRO del contenedor (que pasa a position: relative): se mueve con él si lo de
// encima cambia de alto después de medir (las salidas de los bloques anteriores, que se ejecutan antes)
function marcoDentro(cont, els, o = {}) {
  if (SIN_ASISTENTE && !q('#__sin_asistente')) marco(0, 0, 0, 0);
  els = [].concat(els).filter(Boolean);
  if (getComputedStyle(cont).position === 'static') cont.style.position = 'relative';
  const c = cont.getBoundingClientRect(), bs = els.map(e => e.getBoundingClientRect());
  const x = Math.min(...bs.map(b => b.left)) - c.left - (o.izq || 0), y = Math.min(...bs.map(b => b.top)) - c.top - (o.arr || 0);
  const x2 = Math.max(...bs.map(b => b.right)) - c.left + (o.der || 0), y2 = Math.max(...bs.map(b => b.bottom)) - c.top + (o.aba || 0);
  let m = q('#__marco'); if (m) m.remove();
  m = document.createElement('div'); m.id = '__marco'; m.style.cssText = 'position:absolute;pointer-events:none;z-index:-1';
  Object.assign(m.style, {left: (x + 10) + 'px', top: (y + 10) + 'px', width: (x2 - x - 20) + 'px', height: (y2 - y - 20) + 'px'});
  cont.appendChild(m);
}
