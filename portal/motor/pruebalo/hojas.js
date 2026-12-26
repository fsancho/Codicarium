// portal/motor/pruebalo/hojas.js — figura de la colección «Pruébalo»: dos dibujos cifrados con el MISMO cuaderno de números
// sorteados. Cada hoja, sola, es ruido. Al arrastrar una sobre la otra se suman sin llevar: donde encajan, el cuaderno se va.
(window.PRUEBALO ||= {})['hojas'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="440" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Dos hojas de ruido: arrastra la de la derecha, o muévela con las flechas, hasta ponerla sobre la otra}})}"></canvas><figcaption><output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output'), N = 44, P = 7, L = N * P;
  const hoja = (f, cx = 0, cy = 0, e = 1) => Array.from({length: N * N}, (_, i) => f((((i % N) + .5) / N * 2 - 1 - cx) / e, ((Math.floor(i / N) + .5) / N * 2 - 1 - cy) / e) ? 1 : 0);
  const cara = hoja((x, y) => { const r = Math.hypot(x, y); return Math.abs(r - .84) < .07 || Math.hypot(Math.abs(x) - .32, y + .28) < .12 || (y > .12 && Math.abs(r - .5) < .08); }, -.41, -.41, .57);   // (cada dibujo en su esquina: juntos se reconocen los dos)
  const candado = hoja((x, y) => (Math.abs(x) < .5 && y > -.02 && y < .72 && !(Math.abs(x) < .09 && y > .2 && y < .5)) || (y <= 0 && Math.abs(Math.hypot(x, y + .12) - .37) < .08), .5, .43, .62);
  const cuaderno = hoja(() => Math.random() < .5), A = cara.map((v, i) => v ^ cuaderno[i]), B = candado.map((v, i) => v ^ cuaderno[i]);
  const X = 14, Y = 66;                                                   // (dónde está la hoja quieta, en puntos)
  let i = 41, j = 2;                                                      // (la que se mueve, en cuadritos respecto a ella)
  function dibujar() {
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 440);
    const en = (M, a, b) => a >= 0 && b >= 0 && a < N && b < N ? M[b * N + a] : -1, junto = i === 0 && j === 0;
    h.fillStyle = '#f3efe3'; h.fillRect(X, Y, L, L); h.fillRect(X + i * P, Y + j * P, L, L);
    for (let b = Math.min(0, j); b < N + Math.max(0, j); b++) for (let a = Math.min(0, i); a < N + Math.max(0, i); a++) {
      const u = en(A, a, b), v = en(B, a - i, b - j);
      if (u < 0 && v < 0) continue;
      if (u >= 0 && v >= 0 ? u ^ v : Math.max(u, v)) { h.fillStyle = u >= 0 && v >= 0 ? (junto ? '#b3261e' : '#6d4a73') : v < 0 ? '#1d3a5f' : '#a87415'; h.fillRect(X + a * P, Y + b * P, P, P); }
    }
    h.lineWidth = 2; h.strokeStyle = '#1d3a5f'; h.strokeRect(X, Y, L, L); h.strokeStyle = '#a87415'; h.strokeRect(X + i * P, Y + j * P, L, L);
    dice.textContent = junto ? {{tjs:El ruido era el mismo en las dos, y se ha anulado. Quedan los dos dibujos.}} : {{tjs:Cada hoja, sola, no dice nada. Pon una justo encima de la otra.}};
  }
  // (cerca de encajar, encaja: en un móvil un cuadrito mide menos de cuatro píxeles)
  const pon = (a, b, iman) => { i = Math.max(-2, Math.min(45, Math.round(a))); j = Math.max(-9, Math.min(9, Math.round(b))); if (iman && Math.abs(i) < 2 && Math.abs(j) < 2) i = j = 0; dibujar(); };
  dibujar();
  U.arrastrar(cv, (u, v) => pon((u * 640 - X - L / 2) / P, (v * 440 - Y - L / 2) / P, true), (dx, dy) => pon(i + dx, j + dy));
};
