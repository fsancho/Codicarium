// El panel, página Cursos: los datos del curso y su itinerario
await esperar(2500); await hasta(() => document.body.innerText.includes('Itinerario'), 30000); await esperar(1000);
const fin = qq('button').find(b => b.textContent.includes('Agrupar como las partes'));
marco(0, 0, innerWidth, fin.getBoundingClientRect().bottom + scrollY + 25);
