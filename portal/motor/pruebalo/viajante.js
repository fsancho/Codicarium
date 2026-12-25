// portal/motor/pruebalo/viajante.js — figura de la colección «Pruébalo»: el problema del viajante. Diez ciudades; el lector
// las une en el orden que quiera (pulsando o arrastrando por encima) y, al cerrar la vuelta, se compara con la mejor, que se
// calcula exacta (Held y Karp: de cada grupo de ciudades y cada final, el camino más corto).
(window.PRUEBALO ||= {})['viajante'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="440" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Diez ciudades: pulsa en ellas en el orden en que las visitarías (con el teclado: izquierda y derecha, para elegir; abajo, para ir; arriba, para deshacer)}})}"></canvas><figcaption><output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output');
  const C = [[86, 92], [214, 48], [196, 214], [330, 128], [96, 352], [286, 372], [402, 262], [470, 66], [572, 190], [536, 368]], N = C.length;
  const d = (i, j) => Math.hypot(C[i][0] - C[j][0], C[i][1] - C[j][1]), largo = r => r.reduce((s, c, k) => s + d(c, r[(k + 1) % N]), 0);
  // la mejor vuelta, desde la ciudad 0: M[grupo][final] = [longitud, de dónde se viene]
  const mejor = (() => {
    const M = Array.from({length: 1 << N}, () => []); M[1][0] = [0, -1];
    for (let g = 1; g < 1 << N; g += 2) for (let i = 0; i < N; i++) if (M[g][i]) for (let j = 1; j < N; j++) if (!(g >> j & 1)) {
      const t = M[g][i][0] + d(i, j), s = g | 1 << j; if (!M[s][j] || t < M[s][j][0]) M[s][j] = [t, i]; }
    let g = (1 << N) - 1, i = 1; for (let j = 2; j < N; j++) if (M[g][j][0] + d(j, 0) < M[g][i][0] + d(i, 0)) i = j;
    const r = []; while (i >= 0) { r.push(i); const a = M[g][i][1]; g ^= 1 << i; i = a; } return r;
  })();
  const MIN = largo(mejor); let ruta = [], cual = 0, foco = false;
  function linea(r, cierra, color, ancho, trazos) {
    h.beginPath(); r.forEach((c, k) => h[k ? 'lineTo' : 'moveTo'](...C[c])); if (cierra) h.closePath();
    h.setLineDash(trazos); h.strokeStyle = color; h.lineWidth = ancho; h.stroke(); h.setLineDash([]);
  }
  function dibujar() {
    const lleno = ruta.length === N, km = lleno ? largo(ruta) : 0, e = Math.max(1, Math.min(1.7, 640 / (cv.clientWidth || 640)));
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 440);
    if (lleno && km > MIN + .01) linea(mejor, true, '#c9a227', 9, []);
    if (ruta.length) linea(ruta, lleno, '#1d3a5f', 3, []);
    C.forEach((c, i) => {
      if (ruta[ruta.length - 1] === i && !lleno) return U.punto(h, ...c, cv);
      h.beginPath(); h.arc(...c, 8 * e, 0, 7); h.fillStyle = ruta.includes(i) ? '#1d3a5f' : '#fff'; h.fill(); h.lineWidth = 2.5; h.strokeStyle = '#1d3a5f'; h.stroke(); });
    if (foco) { h.beginPath(); h.arc(...C[cual], 15 * e, 0, 7); h.strokeStyle = '#b3261e'; h.lineWidth = 2; h.stroke(); }
    dice.textContent = !ruta.length ? {{tjs:Pulsa en las ciudades en el orden en que las visitarías.}}
      : !lleno ? (ruta.length === N - 1 ? {{tjs:Te queda 1 ciudad, y volver a casa.}} : {{tjs:Te quedan {n} ciudades, y volver a casa.}}).replace('{n}', N - ruta.length)
      : km < MIN + .01 ? {{tjs:¡Es la más corta de las 181 440 vueltas posibles! Pulsa en una ciudad para empezar otra.}}
      : {{tjs:A tu vuelta le sobra un {n} %. En ocre, la más corta de las 181 440 posibles. Pulsa en una ciudad para probar otra vez.}}.replace('{n}', Math.max(1, Math.round(100 * (km / MIN - 1))));
  }
  function ir(i, empieza) {
    if (ruta.length === N) { if (empieza) ruta = [i]; }
    else if (!ruta.includes(i)) ruta.push(i);
    else if (empieza && ruta[ruta.length - 1] === i) ruta.pop();              // (pulsar en la última la deshace)
    dibujar();
  }
  dibujar();
  U.arrastrar(cv, (u, v, empieza) => {
    foco = false; const x = u * 640, y = v * 440, i = C.reduce((a, c, k) => Math.hypot(c[0] - x, c[1] - y) < Math.hypot(C[a][0] - x, C[a][1] - y) ? k : a, 0);
    if (Math.hypot(C[i][0] - x, C[i][1] - y) < (empieza ? 48 : 26)) ir(i, empieza);
  }, (dx, dy) => {
    foco = true; if (dx) { cual = (cual + dx + N) % N; dibujar(); } else if (dy > 0) ir(cual, true); else { ruta.pop(); dibujar(); }
  });
};
