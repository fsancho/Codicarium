// El panel, página Estado: la cadena de piezas (sin la tarjeta de Primeros pasos)
await esperar(3000); await hasta(() => !document.body.innerText.includes('Trabajando') && document.body.innerText.includes('Lo que se publica'), 90000); await esperar(800);
const cerrar = q('#ocultar-primeros'); if (cerrar) { cerrar.click(); await esperar(800); }
const ultima = qq('*').find(e => e.children.length === 0 && e.textContent.trim() === 'Imágenes y créditos');
let tarjeta = ultima; while (tarjeta.parentElement && tarjeta.getBoundingClientRect().height < 40) tarjeta = tarjeta.parentElement;
marco(0, 0, innerWidth, tarjeta.getBoundingClientRect().bottom + scrollY + 25);
