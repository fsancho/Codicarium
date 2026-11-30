/* nav.js — LA BARRA DE NAVEGACIÓN del panel, la misma en todas sus páginas (PLAN_PANEL.md, fase 7).
   Cada página la carga en su cabecera: <header><h1>…</h1> … <script src="/nav.js"></script></header>
   y aquí se pone, a la derecha, con la página actual marcada. Las zonas principales, a la vista; los editores de cada
   registro y la lista de todas las tareas, bajo «Herramientas». */
(function () {
  'use strict';
  const ZONAS = [
    ['/', 'Estado', 'El libro como una cadena de piezas: qué está al día y qué no, y «Poner al día»'],
    ['/escribir', 'Escribir', 'Los capítulos: el texto y, al lado, cómo se ve'],
    ['/revisar', 'Revisar', 'Todo lo que espera tu revisión, en una cola'],
    ['/publicar', 'Publicar', 'Lista previa, guardar en el repositorio y preparar la publicación'],
    ['/cursos', 'Cursos', 'Los cursos que usan el libro: datos e itinerario'],
    ['/indice', 'Índice', 'Partes y capítulos, en orden'],
    ['/configuracion', 'Configuración', 'libro.toml y tu llm.toml'],
  ];
  const HERRAMIENTAS = [
    ['/herramientas', 'Todas las tareas', 'Cada tarea por separado, con sus datos; las páginas con bloques ejecutables; la documentación'],
    ['/itinerarios', 'Itinerarios', 'El catálogo de itinerarios y sus textos de enlace'],
    ['/autoevaluacion', 'Autoevaluación', 'Las preguntas de autoevaluación, capítulo a capítulo'],
    ['/referencias', 'Referencias', 'El registro de referencias: verificar, pegar BibTeX'],
    ['/imagenes', 'Imágenes', 'Los créditos de las imágenes'],
    ['/presentacion', 'Presentación', 'Cómo funciona el sistema, en diapositivas, con los datos de este libro'],
    ['/?primeros=1', 'Primeros pasos', 'Lo que conviene hacer el primer día, en la página Estado'],
    ['/libro/herramientas/tutorial/index.html', 'Tutorial', 'Hacer un libro con este sistema, paso a paso'],
  ];
  const aqui = location.pathname === '/estado' ? '/' : location.pathname.replace(/\/$/, '') || '/';
  const estilo = document.createElement('style');
  estilo.textContent = `
    nav.panel-nav { margin-left: auto; display: flex; gap: .2em; align-items: baseline; flex-wrap: wrap; font-size: .95em; }
    nav.panel-nav a { color: #1d3a5f; text-decoration: none; padding: .15em .55em; border-radius: 4px; }
    nav.panel-nav a:hover { background: #eef2f7; }
    nav.panel-nav a[aria-current] { background: #1d3a5f; color: #fff; }
    nav.panel-nav details { position: relative; }
    nav.panel-nav summary { cursor: pointer; color: #1d3a5f; padding: .15em .55em; border-radius: 4px; list-style: none; }
    nav.panel-nav summary::-webkit-details-marker { display: none; }
    nav.panel-nav summary:hover, nav.panel-nav details[open] summary { background: #eef2f7; }
    nav.panel-nav summary.actual { background: #1d3a5f; color: #fff; }
    nav.panel-nav .menu { position: absolute; right: 0; top: 1.9em; background: #fff; border: 1px solid #dde2ea; border-radius: 6px;
                          box-shadow: 0 4px 14px rgba(0,0,0,.12); padding: .3em; z-index: 50; min-width: 15em; }
    nav.panel-nav .menu a { display: block; padding: .35em .6em; }
    nav.panel-nav .menu small { display: block; color: #888; font-size: .78em; }
    @media print { nav.panel-nav { display: none; } }`;
  document.head.append(estilo);
  const enlace = ([ruta, nombre, que], conDescripcion) =>
    `<a href="${ruta}" title="${que}" ${ruta === aqui ? 'aria-current="page"' : ''}>${nombre}${conDescripcion ? `<small>${que}</small>` : ''}</a>`;
  const nav = document.createElement('nav');
  nav.className = 'panel-nav';
  nav.setAttribute('aria-label', 'Zonas del panel');
  const enHerramientas = HERRAMIENTAS.some(([r]) => r === aqui);
  nav.innerHTML = ZONAS.map(z => enlace(z)).join('') +
    `<details><summary class="${enHerramientas ? 'actual' : ''}">Herramientas ▾</summary><div class="menu">${HERRAMIENTAS.map(h => enlace(h, true)).join('')}</div></details>`;
  // (el menú se cierra al pulsar fuera o con Esc)
  document.addEventListener('click', e => { const d = nav.querySelector('details'); if (d.open && !d.contains(e.target)) d.open = false; });
  document.addEventListener('keydown', e => { if (e.key === 'Escape') nav.querySelector('details').open = false; });
  const cabecera = document.currentScript.closest('header') || document.querySelector('header');
  cabecera.append(nav);
  ponerControlLibro(nav);
  ponerTituloLibro(cabecera);

  /* EL TÍTULO DEL LIBRO (libro.toml; lo pone aquí panel.jl al servir este fichero): delante del título de la página y en la
     pestaña del navegador (con el nombre en clave, más corto), para saber de qué libro es cada panel si hay varios. */
  function ponerTituloLibro(cabecera) {
    const libro = "__LIBRO__";
    if (!libro || typeof libro !== 'object' || !libro.titulo) return;
    const corto = libro.clave || libro.titulo;
    if (!document.title.startsWith(corto)) document.title = `${corto} · ${document.title}`;
    const est = document.createElement('style');
    est.textContent = `
      .panel-libro { flex-basis: 100%; margin: 0 0 -.35em; font-size: .78em; letter-spacing: .06em; text-transform: uppercase;
                     color: #6a7686; font-weight: 600; }
      .panel-libro .clave { font-weight: normal; letter-spacing: 0; text-transform: none; margin-left: .5em; color: #98a2ae; }`;
    document.head.append(est);
    const rotulo = document.createElement('div');
    rotulo.className = 'panel-libro';
    rotulo.title = 'El libro que mantiene este panel (libro.toml)';
    // (si el panel lo ha abierto «Mis libros», la vuelta a la lista de libros)
    if (libro.biblioteca) {
      const v = document.createElement('a');
      v.href = libro.biblioteca;
      v.className = 'volver';
      v.textContent = '← Mis libros';
      v.title = 'La lista de tus libros';
      rotulo.append(v);
      est.textContent += `.panel-libro a.volver { margin-right: .9em; color: #1d3a5f; text-decoration: none; letter-spacing: 0;
                                                  text-transform: none; font-weight: normal; }
                          .panel-libro a.volver:hover { text-decoration: underline; }`;
    }
    rotulo.append(libro.titulo);
    if (libro.clave && libro.clave !== libro.titulo) {
      const c = document.createElement('span');
      c.className = 'clave';
      c.textContent = libro.clave;
      rotulo.append(c);
    }
    cabecera.prepend(rotulo);
  }

  /* EL SERVIDOR DEL LIBRO, desde el panel: «Libro ●» en la barra (verde = en marcha, ámbar = arrancando, gris = parado),
     con un menú para abrirlo, arrancarlo, pararlo o reiniciarlo (panel.jl, /api/libro). Mientras está en marcha, los
     enlaces del panel al libro (/libro/…, la copia de solo lectura) se abren en él, con los bloques ejecutables. */
  function ponerControlLibro(nav) {
    const clave = () => (typeof CLAVE !== 'undefined' ? CLAVE : '');     // (la declara cada página, tras esta barra)
    const pedir = (metodo, cuerpo) => fetch('/api/libro', {method: metodo, headers: {'X-Panel-Clave': clave(), 'Content-Type': 'application/json'},
                                                          body: cuerpo ? JSON.stringify(cuerpo) : undefined}).then(r => r.json());
    const est = document.createElement('style');
    est.textContent = `
      nav.panel-nav .libro-luz { display: inline-block; width: .6em; height: .6em; border-radius: 50%; background: #aab; margin-left: .35em; }
      nav.panel-nav .libro-luz.si { background: #2e9b4f; }
      nav.panel-nav .libro-luz.arrancando { background: #e0a020; animation: libro-latido 1s infinite alternate; }
      @keyframes libro-latido { to { opacity: .35; } }
      nav.panel-nav .menu.libro { min-width: 22em; padding: .6em .7em; }
      nav.panel-nav .menu.libro p { margin: .2em 0 .5em; font-size: .9em; color: #333; }
      nav.panel-nav .menu.libro button { margin: 0 .3em .3em 0; font: inherit; font-size: .9em; padding: .2em .7em; cursor: pointer; }
      nav.panel-nav .menu.libro a.abrir { display: inline-block; padding: .2em .7em; background: #1d3a5f; color: #fff; margin: 0 .3em .3em 0; }
      nav.panel-nav .menu.libro pre { max-height: 12em; overflow: auto; background: #f5f6f8; font-size: .75em; padding: .4em; margin: .3em 0 0;
                                      white-space: pre-wrap; }`;
    document.head.append(est);
    const d = document.createElement('details');
    d.innerHTML = `<summary title="El servidor del libro: el libro con sus bloques ejecutables">Libro<span class="libro-luz"></span></summary>
                   <div class="menu libro"></div>`;
    nav.append(d);
    const luz = d.querySelector('.libro-luz'), menu = d.querySelector('.menu');
    let estado = null, ocupado = false, reloj = null;
    function pintar() {
      const e = estado;
      if (!e) { menu.innerHTML = '<p>Consultando…</p>'; return; }
      luz.className = 'libro-luz' + (e.en_marcha ? ' si' : e.arrancando ? ' arrancando' : '');
      let texto, botones = '';
      if (e.en_marcha) {
        texto = `En marcha en <code>${e.url}</code>${e.propio ? ', arrancado desde el panel' : ', arrancado fuera del panel (se para en su ventana)'}` +
                `${e.asistente ? '; con el modelo del asistente' : ''}. Tras regenerar algo, basta con recargar la página del libro.`;
        botones = `<a class="abrir" href="${e.url}/index.html" target="_blank">Abrir el libro ↗</a>` +
                  (e.propio ? '<button data-a="reiniciar" title="Hace falta si cambia el código del propio servidor (Julia/Servidor)">⟳ Reiniciar</button><button data-a="parar">■ Parar</button>' : '');
      } else if (e.arrancando) {
        texto = `Arrancando… (${e.segundos} s; suele tardar menos de un minuto, sobre todo en cargar Plots)`;
        botones = '<button data-a="parar">■ Cancelar</button>';
      } else {
        texto = 'Parado. Arráncalo para ver el libro con sus bloques ejecutables (y el asistente, si tienes llm.toml); se para al cerrar el panel.' +
                (e.terminado !== null && e.terminado !== undefined && e.terminado !== 0 ? ` <b>La última vez terminó con error (${e.terminado}): mira su salida.</b>` : '');
        botones = '<button data-a="arrancar">▶ Arrancar</button>';
      }
      menu.innerHTML = `<p>${texto}</p><div>${botones}</div>` + (e.salida && (e.arrancando || e.propio || e.terminado) ? `<pre>${e.salida.replace(/[&<>]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;'})[c])}</pre>` : '');
      menu.querySelectorAll('button').forEach(b => b.disabled = ocupado);
    }
    function consultar() {
      return pedir('GET').then(e => { if (!e.error) estado = e; pintar(); programar(); }).catch(() => programar());
    }
    function programar() {                 // a menudo mientras arranca o con el menú abierto; si no, de vez en cuando
      clearTimeout(reloj);
      reloj = setTimeout(consultar, estado && estado.arrancando ? 1500 : d.open ? 4000 : 20000);
    }
    menu.addEventListener('click', ev => {
      const b = ev.target.closest('button[data-a]');
      if (!b) return;
      ocupado = true; pintar();
      pedir('POST', {accion: b.dataset.a}).then(e => {
        ocupado = false;
        if (e.error) alert(e.error); else estado = e;
        pintar(); programar();
      }).catch(() => { ocupado = false; consultar(); });
    });
    d.addEventListener('toggle', () => { if (d.open) consultar(); });
    document.addEventListener('click', ev => { if (d.open && !d.contains(ev.target)) d.open = false; });
    document.addEventListener('keydown', ev => { if (ev.key === 'Escape') d.open = false; });
    // Los enlaces del panel a su copia del libro (/libro/…) se abren en el servidor del libro si está en marcha
    document.addEventListener('click', ev => {
      const a = ev.target.closest('a[href^="/libro/"]');
      if (!a || !estado || !estado.en_marcha || a.closest('nav.panel-nav')) return;
      ev.preventDefault();
      window.open(estado.url + a.getAttribute('href').replace(/^\/libro/, ''), a.target || '_blank');
    }, true);
    pintar();
    consultar();
  }
})();
