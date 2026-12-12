// La ayuda emergente: el ratón sobre una función de la librería, en un bloque
await hasta(() => qq('pre .ayuda-nombre').length, 20000); await esperar(1000);
const s = qq('pre .ayuda-nombre').find(e => e.textContent === 'media');
s.scrollIntoView({block: 'center'}); await esperar(300);
s.dispatchEvent(new MouseEvent('mouseover', {bubbles: true}));
const pop = await hasta(() => { const p = q('.ayuda-pop'); return p && !p.hidden && p; }, 5000); await esperar(800);
marcoDe([s.closest('.ej') || s.closest('pre'), pop], {izq: 15, der: 15, arr: 15, aba: 15});
