// El panel, página Tareas: las tareas de mantenimiento, una a una (hasta la consola de abajo)
await esperar(3000); await hasta(() => !document.body.innerText.includes('Trabajando'), 30000); await esperar(1000);
const con = qq('*').find(e => e.children.length === 0 && /^Consola:/.test(e.textContent.trim()));
const caja = con ? (con.closest('[id*="consola"], [class*="consola"]') || con.parentElement) : null;
marco(0, 0, innerWidth - 16, caja ? caja.getBoundingClientRect().top - 2 : innerHeight);
