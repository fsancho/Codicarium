// El panel, página Publicar: «Guardar en el repositorio» (qué ha cambiado y el mensaje del commit)
await esperar(3000); await hasta(() => document.body.innerText.includes('Guardar en el repositorio') && !document.body.innerText.includes('Trabajando'), 60000); await esperar(1500);
const hs = qq('h2, h3'), i = hs.findIndex(h => h.textContent.includes('Guardar en el repositorio'));
const y = hs[i].getBoundingClientRect().top + scrollY - 12;
marco(0, y, innerWidth, Math.min(hs[i + 1].getBoundingClientRect().top + scrollY - 10 - y, 900));
