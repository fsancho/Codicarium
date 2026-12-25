// portal/motor/pruebalo/positivo.js — figura de la colección «Pruébalo»: una prueba médica y mil personas. En rojo, las
// enfermas; con un cuadro, las que dan positivo; debajo, solo estas. Dos puntos: cuántas enferman y cuánto falla la prueba.
// Sin azar: se dibuja lo que se espera, en personas enteras (la prueba detecta el 99 % de las enfermas).
(window.PRUEBALO ||= {})['positivo'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="500" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Mil personas y una prueba médica: arrastra los puntos, o usa las flechas (arriba y abajo, para cambiar de punto)}})}"></canvas><figcaption>${ {{tjs:Arrastra los dos puntos rojos.}} } <output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output');
  const COL = 50, Q = 12.4, X0 = 10, X1 = 630, Y = [430, 486], T0 = 24, T1 = 616;      // (Y, la altura de cada regla)
  // las dos reglas, de 0 a 1: enfermas de cada mil (de 1 a 500, multiplicando) y sanas que dan positivo (del 0 al 20 %)
  const v = [0, .25]; let cual = 0;
  const enfermas = () => Math.round(500 ** v[0]), falla = () => Math.round(20 * v[1]);
  function persona(x, y, q, enferma, positiva) {
    h.beginPath(); h.arc(x + q / 2, y + q / 2, q * (enferma ? .36 : .3), 0, 7); h.fillStyle = enferma ? '#b3261e' : '#c3ccd6'; h.fill();
    if (positiva) { h.strokeStyle = '#222'; h.lineWidth = 1.3; h.strokeRect(x + .8, y + .8, q - 1.6, q - 1.6); }
  }
  function dibujar() {
    const n = enfermas(), si = Math.round(.99 * n), no = Math.round((1000 - n) * falla() / 100), total = si + no;
    const e = Math.max(1, Math.min(1.65, .8 * 640 / (cv.clientWidth || 640)));          // (en un móvil, las letras más grandes)
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 500);
    // (los positivos de las sanas, repartidos entre ellas)
    for (let i = 0, van = 0; i < 1000; i++) { let p = i < si; if (i >= n) { const t = Math.floor((i - n + 1) * no / (1000 - n)); p = t > van; van = t; }
      persona(X0 + i % COL * Q, 4 + Math.floor(i / COL) * Q, Q, i < n, p); }
    h.font = 16 * e + 'px Georgia, serif'; h.fillStyle = '#333'; h.textAlign = 'left'; h.fillText({{tjs:Solo quienes dan positivo:}}, X0, 284);
    const col = Math.max(COL, Math.ceil(total / 5)), q = 620 / col;
    for (let i = 0; i < total; i++) persona(X0 + i % col * q, 294 + Math.floor(i / col) * q, q, i < si, false);
    [ {{tjs:Enfermas: {n} de cada 1000}}.replace('{n}', n), {{tjs:Sanas que dan positivo: {n} %}}.replace('{n}', falla()) ].forEach((t, k) => {
      h.beginPath(); h.moveTo(T0, Y[k]); h.lineTo(T1, Y[k]); h.strokeStyle = '#8b8b8b'; h.lineWidth = 2; h.stroke();
      h.fillStyle = '#333'; h.fillText(t, X0, Y[k] - 16); U.punto(h, T0 + v[k] * (T1 - T0), Y[k], cv); });
    dice.textContent = (total === 1 ? {{tjs:Da positivo una sola persona, y está enferma.}} : si === 1 ? {{tjs:Dan positivo {a} personas y solo 1 está enferma: el {c} %.}} : {{tjs:Dan positivo {a} personas y {b} están enfermas: el {c} %.}})
      .replace('{a}', total).replace('{b}', si).replace('{c}', U.numero(100 * si / total, 0));
  }
  const poner = x => { v[cual] = Math.max(0, Math.min(1, x)); dibujar(); };
  dibujar();
  U.arrastrar(cv, (x, y, empieza) => { if (empieza) cual = y * 500 > Y[0] + 12 ? 1 : 0; poner((x * 640 - T0) / (T1 - T0)); },
    (dx, dy) => { if (dy) cual = dy > 0 ? 1 : 0; else poner(v[cual] + dx * (cual ? .05 : .02)); });
};
