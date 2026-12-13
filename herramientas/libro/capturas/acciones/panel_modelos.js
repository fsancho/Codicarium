// El panel, página Configuración: la sección [modelos] de libro.toml (qué modelo hace cada tarea). No la de llm.toml.
await esperar(3000); await hasta(() => document.body.innerText.includes('[modelos]') || document.body.innerText.includes('modelos'), 30000); await esperar(1000);
const hs = qq('h2, h3, legend, summary');
const i = hs.findIndex(x => /modelos/i.test(x.textContent) && !/llm/i.test(x.textContent));
const a = hs[i], b = hs[i + 1];
a.scrollIntoView({block: 'start'}); await esperar(400);
const y = a.getBoundingClientRect().top + scrollY - 12;
const caja = a.closest('section, fieldset, .caja, .tarjeta') || a.parentElement, cr = caja.getBoundingClientRect();
marco(cr.left - 8, y, cr.width + 16, Math.min((b ? b.getBoundingClientRect().top + scrollY - 10 : y + 600) - y, 900));
