// portal/motor/pruebalo/julia.js — figura de la colección «Pruébalo»: el punto c en el conjunto de Mandelbrot y su
// conjunto de Julia, en papel y tinta.
(window.PRUEBALO ||= {})['julia'] = (caja, U) => {
  caja.innerHTML = `<div class="julia">
    <figure><canvas width="300" height="300" tabindex="0" role="img" aria-label="${U.esc({{tjs:Conjunto de Mandelbrot: arrastra el punto, o usa las flechas}})}" class="se-arrastra"></canvas><figcaption>${ {{tjs:Arrastra el punto rojo…}} }</figcaption></figure>
    <figure><canvas width="440" height="440" role="img" aria-label="${U.esc({{tjs:Conjunto de Julia del punto elegido}})}"></canvas><figcaption>${ {{tjs:…y cambia su conjunto de Julia.}} } <output></output></figcaption></figure></div>`;
  const [mb, jl] = caja.querySelectorAll('canvas'), dice = caja.querySelector('output');
  const tinta = (t, max) => { if (t >= max) return [29, 58, 95]; const s = Math.sqrt(t / max); return [255 - 71 * s, 255 - 121 * s, 252 - 209 * s]; };
  function pinta(cv, f, max) {
    const h = cv.getContext('2d'), w = cv.width, a = cv.height, im = h.createImageData(w, a), d = im.data; let k = 0;
    for (let y = 0; y < a; y++) for (let x = 0; x < w; x++) { const q = tinta(f(x / w, y / a), max); d[k++] = q[0]; d[k++] = q[1]; d[k++] = q[2]; d[k++] = 255; }
    h.putImageData(im, 0, 0); return im;
  }
  function vueltas(x, y, a, b, max) {
    let k = 0; while (k < max && x * x + y * y < 16) { const t = x * x - y * y + a; y = 2 * x * y + b; x = t; k++; }
    return k < max && k > 0 ? Math.max(0, k + 1 - Math.log2(Math.log2(x * x + y * y) / 2)) : k;
  }
  const LADO = 2.7, X0 = -2.05, aC = (u, v) => [u * LADO + X0, (v - .5) * LADO];
  const fondo = pinta(mb, (u, v) => { const [a, b] = aC(u, v); return vueltas(0, 0, a, b, 60); }, 60);
  let c = [-.123, .745];
  function mover(a, b) {
    c = [Math.max(-2, Math.min(.6, a)), Math.max(-1.3, Math.min(1.3, b))];
    pinta(jl, (u, v) => vueltas((u - .5) * 3.2, (v - .5) * 3.2, c[0], c[1], 70), 70);
    const h = mb.getContext('2d'); h.putImageData(fondo, 0, 0);
    U.punto(h, (c[0] - X0) / LADO * 300, (c[1] / LADO + .5) * 300, mb);
    const s = v => U.numero(Math.abs(v), 3);
    dice.textContent = `c = ${c[0] < 0 ? '−' : ''}${s(c[0])} ${c[1] < 0 ? '−' : '+'} ${s(c[1])} i`;
  }
  mover(...c);
  U.arrastrar(mb, (u, v) => mover(...aC(u, v)), (dx, dy) => mover(c[0] + dx * .015, c[1] + dy * .015));
};
