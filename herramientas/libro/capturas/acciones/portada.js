// La portada: el título y el principio del contenido
await hasta(() => qq('a.tarjeta').length > 3, 20000); await esperar(1500);
const t = qq('a.tarjeta'), fin = t.find(a => a.textContent.includes('Escribir un capítulo')) || t[3];
marco(0, 0, innerWidth, fin.getBoundingClientRect().bottom + scrollY + 12);
