// portal/motor/pruebalo/fuego.js — figura de la colección «Pruébalo»: el fuego en un bosque. Empieza en el centro y pasa
// a los cuatro vecinos con árbol; debajo, cuánto arde según lo poblado que esté el terreno, y el punto que lo cambia.
(window.PRUEBALO ||= {})['fuego'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="645" height="450" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Un bosque que arde: arrastra el punto, o usa las flechas, para poner más o menos árboles}})}"></canvas><figcaption>${ {{tjs:Arrastra el punto rojo para poner más o menos árboles.}} } <output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output');
  const W = 129, H = 65, L = 5, N = W * H, FOCO = 32 * W + 64;
  // cada casilla tiene árbol si su número (siempre el mismo) es menor que la densidad: al arrastrar, el bosque se puebla
  let s = 5; const azar = () => (s = s * 16807 % 2147483647) / 2147483647;
  for (let k = 0; k < 20; k++) azar();
  const u = Float64Array.from({length: N}, azar), cuando = new Int32Array(N); u[FOCO] = 0;
  // quema el bosque: cuando[i] es el momento en que arde la casilla i (0, nunca); devuelve cuánto dura y qué parte arde
  function quemar(d) {
    cuando.fill(0); cuando[FOCO] = 1; const cola = [FOCO]; let hay = 0;
    for (let q = 0; q < cola.length; q++) { const i = cola[q], x = i % W;
      for (const [j, vale] of [[i - 1, x > 0], [i + 1, x < W - 1], [i - W, i >= W], [i + W, i < N - W]])
        if (vale && !cuando[j] && u[j] < d) { cuando[j] = cuando[i] + 1; cola.push(j); } }
    for (const v of u) if (v < d) hay++;
    return [cuando[cola[cola.length - 1]], cola.length / hay];
  }
  const D0 = .2, D1 = .95, X0 = 40, X1 = 625, Y0 = 422, Y1 = 344;                    // (la curva, debajo del bosque)
  const px = d => X0 + (d - D0) / (D1 - D0) * (X1 - X0), py = f => Y0 - f * (Y0 - Y1);
  const curva = Array.from({length: 151}, (_, k) => { const d = D0 + (D1 - D0) * k / 150; return [px(d), py(quemar(d)[1])]; });
  let d = .55, dura, arde, pide = 0;
  // el bosque en el momento t: sin árbol, árbol, ardiendo o quemado
  function dibujar(t) {
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 645, 450);
    for (let i = 0; i < N; i++) if (u[i] < d) { const c = cuando[i];
      h.fillStyle = !c || c > t ? '#7fa386' : c > t - 4 && t < dura ? '#e0662b' : '#4a2a20'; h.fillRect(i % W * L, Math.floor(i / W) * L, L, L); }
    const e = Math.max(1, Math.min(1.65, .8 * 645 / (cv.clientWidth || 645)));       // (en un móvil, las letras más grandes)
    h.beginPath(); h.moveTo(X0, Y1 - 6); h.lineTo(X0, Y0); h.lineTo(X1, Y0); h.strokeStyle = '#8b8b8b'; h.lineWidth = 1; h.stroke();
    h.font = 16 * e + 'px Georgia, serif'; h.fillStyle = '#555'; h.textAlign = 'right'; h.fillText({{tjs:árboles}} + ' →', X1, Y0 + 7 + 13 * e);
    h.textAlign = 'left'; h.fillText({{tjs:lo que arde}}, X0 + 10, Y1 + 8 * e);
    h.beginPath(); curva.forEach(([x, y], k) => k ? h.lineTo(x, y) : h.moveTo(x, y)); h.strokeStyle = '#1d3a5f'; h.lineWidth = 2.5; h.stroke();
    U.punto(h, px(d), py(arde), cv);
  }
  function poner(nueva) {
    cancelAnimationFrame(pide); d = Math.max(D0, Math.min(D1, nueva)); [dura, arde] = quemar(d); dibujar(dura);
    const pc = v => U.numero(100 * v, 0) + ' %';
    dice.textContent = (arde < .01 ? {{tjs:Terreno con árboles: {a}. Arde menos del 1 % de ellos.}} : {{tjs:Terreno con árboles: {a}. Arde el {b} de ellos.}}).replace('{a}', pc(d)).replace('{b}', pc(arde));
  }
  // la primera vez se ve avanzar el fuego (si no se ha pedido menos movimiento)
  poner(.64);
  if (!matchMedia('(prefers-reduced-motion: reduce)').matches) { const t0 = performance.now(), dT = 3500;
    pide = requestAnimationFrame(function paso(t) { const k = Math.min(1, Math.max(0, (t - t0) / dT)); dibujar(k * dura); if (k < 1) pide = requestAnimationFrame(paso); }); }
  U.arrastrar(cv, x => poner(D0 + (x * 645 - X0) / (X1 - X0) * (D1 - D0)), (dx, dy) => poner(d + (dx - dy) * .005));
};
