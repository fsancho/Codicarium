// El Scriptorium (uno aparte, con un solo códice: capturas.jl): sus pestañas, los botones de arriba y la tarjeta del
// códice. La carpeta del códice, sin el nombre de usuario («C:\Users\…\…»).
const libro = await hasta(() => q('.libro .acciones') && q('.libro'), 60000); await esperar(1500);
qq('.ruta').forEach(r => r.textContent = r.textContent.replace(/^([A-Za-z]:\\Users\\|\/home\/|\/Users\/)[^\\\/]+/, '$1…'));
marco(0, 0, innerWidth, Math.max(...[libro, q('#icono')].map(e => e.getBoundingClientRect().bottom)) + scrollY + 25);
