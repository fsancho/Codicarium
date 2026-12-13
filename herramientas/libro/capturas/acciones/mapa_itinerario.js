// El mapa, con «Mediana» añadida al itinerario: el panel del itinerario, con sus requisitos en orden de estudio
await hasta(() => document.body.innerText.includes('Enfoque'), 20000); await esperar(2000);
const ley = qq('summary, .leyenda h4, .leyenda-titulo, *').find(e => e.children.length === 0 && /^\s*▾?\s*Leyenda\s*$/i.test(e.textContent));
if (ley) { ley.click(); await esperar(600); }
pulsar('Añadir al itinerario', 'button'); await esperar(1500);
pulsar(qq('button, a, [role=tab], li').find(e => /^\s*Itinerario/.test(e.textContent) && e.offsetParent)); await esperar(2000);
const rec = qq('label').find(l => /requisitos recomendables/.test(l.textContent) && l.closest('*') && l.getBoundingClientRect().left > innerWidth / 2);
if (rec) { rec.click(); await esperar(2000); }
marco(0, 0, innerWidth, innerHeight);
