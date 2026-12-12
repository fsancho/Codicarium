// El panel, página Publicar: la lista previa (lo que falta antes de publicar)
await esperar(3000); await hasta(() => document.body.innerText.includes('Guardar en el repositorio') && !document.body.innerText.includes('Trabajando'), 60000); await esperar(1000);
const dos = qq('h2, h3').find(h => h.textContent.includes('Guardar en el repositorio'));
marco(0, 0, innerWidth, dos.getBoundingClientRect().top + scrollY - 10);
