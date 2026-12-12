// El mapa de conceptos, con un concepto enfocado (#c=… en la dirección) y la leyenda plegada
await hasta(() => document.body.innerText.includes('Enfoque'), 20000); await esperar(1500);
const ley = qq('summary, .leyenda h4, .leyenda-titulo, *').find(e => e.children.length === 0 && /^\s*▾?\s*Leyenda\s*$/i.test(e.textContent));
if (ley) { ley.click(); await esperar(600); }
marco(0, 0, innerWidth, innerHeight);
