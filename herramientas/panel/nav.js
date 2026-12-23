/* nav.js — LA BARRA DE NAVEGACIÓN del panel, la misma en todas sus páginas (PLAN_PANEL.md, fase 7).
   Cada página la carga en su cabecera: <header><h1>…</h1> … <script src="/nav.js"></script></header>
   y aquí se pone, a la derecha, con la página actual marcada. Las zonas principales, a la vista; los editores de cada
   registro y la lista de todas las tareas, bajo «Herramientas»; la ayuda, bajo «Ayuda»; y, al final, «Ver»: el códice
   con su servidor. «Escribir» no está en la barra: se llega desde «Contenido» (el ✎ de cada capítulo), y cuenta como
   parte de ella. Cada zona es un ICONO con su nombre en una etiqueta emergente accesible (ponerGlobo); en los menús,
   icono, nombre y qué es. */
(function () {
  'use strict';
  var t = CODICE_IDIOMA.t;

  // EN LA VENTANA DEL SCRIPTORIUM (la que abre su icono: biblioteca/ventana.html, en el repositorio del sistema), este panel
  // es una de sus pestañas: lo que aquí abriría otra pestaña con una página DEL PANEL (no el códice ni el tutorial, que
  // van al navegador) la abre allí, y «Mis códices» va a la del Scriptorium
  if (window.parent !== window && window.name === 'scriptorium-panel') {
    const decir = m => window.parent.postMessage(m, '*');
    const delPanel = u => { try { const x = new URL(u, location.href);
      return x.origin === location.origin && !/^\/(libro|tutorial|imagen)(\/|$)/.test(x.pathname) && x.href; } catch { return false; } };
    const abrirFuera = window.open.bind(window);
    window.open = (u, ...resto) => { const d = u && delPanel(u); if (!d) return abrirFuera(u, ...resto); decir({scriptorium: 'abrir', url: d}); return null; };
    document.addEventListener('click', ev => {
      const a = ev.target.closest && ev.target.closest('a[href]');
      if (!a || ev.defaultPrevented) return;
      if (a.classList.contains('al-scriptorium')) { ev.preventDefault(); decir({scriptorium: 'inicio'}); return; }
      const d = (a.target === '_blank' || ev.ctrlKey) && delPanel(a.href);
      if (d) { ev.preventDefault(); decir({scriptorium: 'abrir', url: d}); }
    });
    const titulo = () => decir({scriptorium: 'titulo', titulo: document.title});
    addEventListener('load', () => { titulo(); new MutationObserver(titulo).observe(document.querySelector('title') || document.head, {childList: true, characterData: true, subtree: true}); });
  }
  // [ruta, nombre, qué es, icono]. En la barra, cada zona es un ICONO; su nombre y qué es salen en una etiqueta
  // emergente (al pasar el ratón o al llegar con el teclado) y los lectores de pantalla leen el nombre (texto oculto).
  const ZONAS = [
    ['/', t('Estado'), t('El códice como una cadena de piezas: qué está al día y qué no, y «Poner al día»'), 'estado'],
    ['/contenido', t('Contenido'), t('Partes y capítulos, en orden; desde aquí se escribe cada capítulo (✎)'), 'contenido'],
    ['/buscar', t('Buscar'), t('Conceptos, funciones y texto del códice; y preguntas al modelo sobre él'), 'buscar'],
    ['/revisiones', t('Revisiones'), t('Todo lo que espera tu revisión, en una cola'), 'revisiones'],
    ['/cursos', t('Cursos'), t('Los cursos que usan el códice: datos e itinerario'), 'cursos'],
    ['/publicar', t('Publicar'), t('Lista previa, guardar en el repositorio y publicar la web'), 'publicar'],
    ['/configuracion', t('Configuración'), t('libro.toml y tu llm.toml'), 'configuracion'],
  ];
  const MENUS = [
    [t('Herramientas'), t('Tareas, itinerarios, autoevaluación, referencias, imágenes, migración desde LaTeX'), 'herramientas', [
      ['/tareas', t('Tareas'), t('Cada tarea por separado, con sus datos; las páginas con bloques ejecutables; la documentación'), 'tareas'],
      ['/itinerarios', t('Itinerarios'), t('El catálogo de itinerarios y sus textos de enlace'), 'itinerarios'],
      ['/autoevaluacion', t('Autoevaluación'), t('Las preguntas de autoevaluación, capítulo a capítulo'), 'autoevaluacion'],
      ['/referencias', t('Referencias'), t('El registro de referencias: verificar, pegar BibTeX'), 'referencias'],
      ['/imagenes', t('Imágenes'), t('Los créditos de las imágenes'), 'imagenes'],
      ['/migracion', t('Migración desde LaTeX'), t('De un libro en LaTeX a un códice publicado, paso a paso'), 'migracion'],
    ]],
    [t('Ayuda'), t('Primeros pasos, presentación, tutorial, acerca de'), 'ayuda', [
      ['/?primeros=1', t('Primeros pasos'), t('Lo que conviene hacer el primer día, en la página Estado'), 'primeros'],
      ['/presentacion', t('Presentación'), t('Cómo funciona el sistema, en diapositivas, con los datos de este códice'), 'presentacion'],
      ['/tutorial', t('Tutorial'), t('Hacer un códice con este sistema, paso a paso'), 'tutorial'],
      ['/acerca', t('Acerca de'), t('El sistema, su versión en este códice y sus licencias'), 'acerca'],
    ]],
  ];
  // Los iconos: trazos propios en SVG (24×24, del color del texto), sin ninguna librería
  const ICONOS = {
    estado: '<path d="M3 12h4l3-7 4 14 3-7h4"/>',
    contenido: '<path d="M9 6h11M9 12h11M9 18h11"/><circle cx="4.5" cy="6" r="1"/><circle cx="4.5" cy="12" r="1"/><circle cx="4.5" cy="18" r="1"/>',
    revisiones: '<path d="M3 13l2.5-8h13L21 13v6H3z"/><path d="M3 13h5l1.5 2.5h5L16 13h5"/><path d="M9.5 8.5l2 2 3.5-3.5"/>',
    cursos: '<path d="M2 9l10-5 10 5-10 5z"/><path d="M6 11v5c3 2.5 9 2.5 12 0v-5"/><path d="M22 9v5"/>',
    publicar: '<path d="M12 15V4M7.5 8.5L12 4l4.5 4.5"/><path d="M4 14v5h16v-5"/>',
    configuracion: '<path d="M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1"/><circle cx="15" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="18" r="2"/>',
    herramientas: '<rect x="3" y="8" width="18" height="11" rx="1.5"/><path d="M9 8V5.5h6V8M3 13h18M10 13v2h4v-2"/>',
    ayuda: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .8-1 1.5v.7"/><circle cx="12" cy="17" r=".7" fill="currentColor"/>',
    ver: '<path d="M2 12s3.5-6.5 10-6.5S22 12 22 12s-3.5 6.5-10 6.5S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    tareas: '<path d="M4 6l1.5 1.5L8 5M4 12l1.5 1.5L8 11M4 18l1.5 1.5L8 17M11 6h9M11 12h9M11 18h9"/>',
    itinerarios: '<circle cx="6" cy="18" r="2"/><circle cx="18" cy="6" r="2"/><path d="M8 18h7a3 3 0 0 0 0-6H9a3 3 0 0 1 0-6h7"/>',
    autoevaluacion: '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M9.5 9a2.5 2.5 0 1 1 3.3 2.4c-.5.2-.8.6-.8 1.1v.5"/><circle cx="12" cy="16.5" r=".7" fill="currentColor"/>',
    referencias: '<path d="M5 4.5A1.5 1.5 0 0 1 6.5 3H19v15H6.5A1.5 1.5 0 0 0 5 19.5z"/><path d="M5 19.5A1.5 1.5 0 0 0 6.5 21H19v-3"/><path d="M9 7h6"/>',
    imagenes: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8.5" cy="9.5" r="1.5"/><path d="M21 16l-5-5-9 9"/>',
    primeros: '<path d="M5 21V4M5 4h11l-2 4 2 4H5"/>',
    presentacion: '<rect x="3" y="4" width="18" height="12" rx="1"/><path d="M12 16v3M8 21l4-2 4 2M2 4h20"/>',
    tutorial: '<path d="M12 6c-2-1.5-5-2-8-1.5v13c3-.5 6 0 8 1.5 2-1.5 5-2 8-1.5v-13c-3-.5-6 0-8 1.5z"/><path d="M12 6v13"/>',
    acerca: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6"/><circle cx="12" cy="7.8" r=".7" fill="currentColor"/>',
    migracion: '<path d="M4 4h7l3 3v13H4z"/><path d="M11 4v3h3"/><path d="M14 14h6M17.5 11.5L20 14l-2.5 2.5"/><path d="M7 11h4M7 14h4"/>',
    buscar: '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5L21 21"/>',
    escribir: '<path d="M4 20l1-4.5L15.5 5a2.1 2.1 0 0 1 3 3L8 18.5z"/><path d="M13.5 7l3 3M4 20h16"/>',
  };
  const icono = id => `<svg class="ico" viewBox="0 0 24 24" aria-hidden="true" focusable="false">${ICONOS[id] || ''}</svg>`;
  window.iconoPanel = icono;      // (para que una página enseñe los mismos iconos: la guía de «Primeros pasos»)
  const esc = s => String(s).replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]));
  // (las direcciones antiguas y las páginas que cuentan como parte de otra)
  const COMO = {'/estado': '/', '/indice': '/contenido', '/escribir': '/contenido', '/revisar': '/revisiones', '/herramientas': '/tareas'};
  const ruta = location.pathname.replace(/\/$/, '') || '/';
  const aqui = COMO[ruta] || ruta;
  const estilo = document.createElement('style');
  estilo.textContent = `
    nav.panel-nav { margin-left: auto; align-self: center; display: flex; gap: .15em; align-items: center; flex-wrap: wrap; font-size: .95em; }
    nav.panel-nav .sr { position: absolute; width: 1px; height: 1px; margin: -1px; padding: 0; overflow: hidden; clip: rect(0 0 0 0);
                        white-space: nowrap; border: 0; }
    nav.panel-nav .ico { width: 1.35em; height: 1.35em; fill: none; stroke: currentColor; stroke-width: 1.8; stroke-linecap: round;
                         stroke-linejoin: round; flex: none; }
    nav.panel-nav .zona { display: inline-flex; align-items: center; gap: .1em; color: #1d3a5f; text-decoration: none;
                          padding: .32em .45em; border-radius: 6px; cursor: pointer; list-style: none; line-height: 1; }
    nav.panel-nav .zona:hover, nav.panel-nav details[open] > summary.zona { background: #eef2f7; }
    nav.panel-nav .zona[aria-current], nav.panel-nav summary.zona.actual { background: #1d3a5f; color: #fff; }
    nav.panel-nav .zona:focus-visible, nav.panel-nav .menu a:focus-visible { outline: 2px solid #1d3a5f; outline-offset: 2px; }
    nav.panel-nav .zona .flecha { font-size: .7em; opacity: .75; }
    nav.panel-nav details { position: relative; }
    nav.panel-nav summary::-webkit-details-marker { display: none; }
    nav.panel-nav .menu { position: absolute; right: 0; top: 2.3em; background: #fff; border: 1px solid #dde2ea; border-radius: 6px;
                          box-shadow: 0 4px 14px rgba(0,0,0,.12); padding: .3em; z-index: 50; min-width: 17em; }
    nav.panel-nav .menu a { display: flex; gap: .6em; align-items: flex-start; padding: .4em .6em; color: #1d3a5f;
                            text-decoration: none; border-radius: 4px; }
    nav.panel-nav .menu a:hover { background: #eef2f7; }
    nav.panel-nav .menu a[aria-current] { background: #1d3a5f; color: #fff; }
    nav.panel-nav .menu a[aria-current] small { color: #dfe6ee; }
    nav.panel-nav .menu a .ico { margin-top: .05em; }
    nav.panel-nav .menu small { display: block; color: #777; font-size: .78em; }
    #nav-globo { position: fixed; z-index: 60; max-width: 19em; background: #1e2430; color: #fff; font-size: .82em; line-height: 1.35;
                 padding: .4em .65em; border-radius: 5px; box-shadow: 0 3px 10px rgba(0,0,0,.2); font-family: inherit; }
    #nav-globo b { display: block; }
    #nav-globo span { color: #cdd6e2; }
    @media print { nav.panel-nav, #nav-globo { display: none; } }`;
  document.head.append(estilo);
  const enMenu = ([ruta, nombre, que, ic]) =>
    `<a href="${ruta}" ${ruta === aqui ? 'aria-current="page"' : ''}>${icono(ic)}<span>${esc(nombre)}<small>${esc(que)}</small></span></a>`;
  const zona = ([ruta, nombre, que, ic]) =>
    `<a class="zona" href="${ruta}" data-nombre="${esc(nombre)}" data-que="${esc(que)}" ${ruta === aqui ? 'aria-current="page"' : ''}>` +
    `${icono(ic)}<span class="sr">${esc(nombre)}</span></a>`;
  const nav = document.createElement('nav');
  nav.className = 'panel-nav';
  nav.setAttribute('aria-label', t('Zonas del panel'));
  nav.innerHTML = ZONAS.map(zona).join('') + MENUS.map(([nombre, que, ic, entradas]) =>
    `<details class="menu-zona"><summary class="zona ${entradas.some(([r]) => r === aqui) ? 'actual' : ''}" data-nombre="${esc(nombre)}" data-que="${esc(que)}">` +
    `${icono(ic)}<span class="sr">${esc(nombre)}</span><span class="flecha" aria-hidden="true">▾</span></summary>` +
    `<div class="menu">${entradas.map(enMenu).join('')}</div></details>`).join('');
  // (un menú se cierra al pulsar fuera, con Esc o al abrir otro)
  const menus = [...nav.querySelectorAll('details.menu-zona')];
  menus.forEach(d => d.addEventListener('toggle', () => { if (d.open) menus.forEach(o => { if (o !== d) o.open = false; }); }));
  document.addEventListener('click', e => menus.forEach(d => { if (d.open && !d.contains(e.target)) d.open = false; }));
  document.addEventListener('keydown', e => { if (e.key === 'Escape') menus.forEach(d => { d.open = false; }); });
  const cabecera = document.currentScript.closest('header') || document.querySelector('header');
  cabecera.append(nav);
  ponerIconoTitulo(cabecera);
  ponerTrabajando();
  // (la consola va al final de la página, que aún se está leyendo)
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', ponerConsola); else ponerConsola();
  ponerControlLibro(nav);
  ponerGlobo(nav);
  traducirTitulo();
  ponerTituloLibro(cabecera);

  /* LA CONSOLA, PLEGADA: la salida de las tareas (#consola, en las páginas que lanzan alguna) es técnica y a la mayoría de
     los autores solo le quita sitio. De entrada se ve solo su barra: qué tarea hay y cómo va. Se despliega con su botón
     (o pulsando la barra), y se recuerda, en una cookie: vale para los paneles de todos los códices, que están en puertos
     distintos y no comparten localStorage. Si una tarea FALLA se abre sola (los avisos dicen «mira la consola»), sin
     cambiar lo que el autor prefiere: con la tarea siguiente se vuelve a plegar. */
  function ponerConsola() {
    const caja = document.getElementById('consola'), titulo = document.getElementById('consola-titulo'), pre = document.getElementById('salida');
    const barra = caja && caja.querySelector('.barra, .barra-c');
    if (!barra || !titulo || !pre) return;
    const est = document.createElement('style');
    est.textContent = `
      #consola .plegar { margin-left: auto; font: inherit; background: none; border: 0; color: inherit; cursor: pointer; padding: .15em .5em; white-space: nowrap; }
      #consola .plegar:hover { background: none; text-decoration: underline; }
      #consola .barra, #consola .barra-c { cursor: pointer; }
      #consola.plegada { height: auto; background: #eef2f7; color: #44546a; box-shadow: none; border-top: 1px solid #d5dde8; }
      #consola.plegada .barra, #consola.plegada .barra-c { background: none; padding-top: .15em; padding-bottom: .15em; }
      #consola.plegada #consola-titulo { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
      #consola.plegada pre, #consola.plegada #agrandar, #consola.plegada #detener:disabled { display: none; }
      @media screen {
        body.consola-plegada { padding-bottom: 3.5em !important; }
        body.consola-plegada > main { padding-bottom: 1em !important; }
        body.consola-plegada #guia { bottom: 3em; }
      }`;
    document.head.append(est);
    const boton = document.createElement('button');
    boton.type = 'button'; boton.className = 'plegar';
    boton.setAttribute('aria-controls', 'salida');
    const cerrar = document.getElementById('cerrar-consola');
    if (cerrar) cerrar.before(boton); else barra.append(boton);
    let prefiere = /(?:^|; )panel_consola=1/.test(document.cookie), sola = false, abierta;
    function poner(abrir) {
      abierta = abrir;
      caja.classList.toggle('plegada', !abrir);
      document.body.classList.toggle('consola-plegada', !abrir);
      boton.textContent = abrir ? t('▾ Ocultar la salida') : t('▴ Ver la salida');
      boton.setAttribute('aria-expanded', abrir);
      if (abrir) pre.scrollTop = pre.scrollHeight;
    }
    barra.addEventListener('click', e => {
      if (e.target.closest('button') && !e.target.closest('.plegar')) return;       // (Detener, agrandar…)
      sola = false; prefiere = !abierta;
      document.cookie = 'panel_consola=' + (prefiere ? 1 : 0) + '; path=/; max-age=31536000; samesite=lax';
      poner(prefiere);
    });
    // (una tarea que ya había fallado al abrir la página no la despliega: solo las que fallan con el autor delante)
    let antes = titulo.textContent;
    new MutationObserver(() => {
      const ahora = titulo.textContent;
      if (ahora === antes) return;
      antes = ahora;
      if (/^✗/.test(ahora) && !abierta && navigator.userActivation?.hasBeenActive !== false) { sola = true; poner(true); }
      else if (/^⏳/.test(ahora) && sola) { sola = false; poner(prefiere); }
    }).observe(titulo, {childList: true, characterData: true, subtree: true});
    poner(prefiere);
  }

  /* «TRABAJANDO…»: si una petición al panel (/api/…) tarda, una línea que se mueve arriba del todo y un aviso con QUÉ
     está pidiendo la página y cuánto lleva, para que no parezca congelada (la primera vez que se usa cada parte del
     panel, Julia la compila y puede tardar). Se envuelve fetch: vale para todas las páginas sin tocarlas. Las tareas
     largas tienen además su consola, con la salida en directo. */
  function ponerTrabajando() {
    const QUE = {
      piezas_estado: t('mirando qué está al día en el códice'), estado: t('mirando el estado del códice'), tareas: t('leyendo la lista de tareas'),
      primeros_pasos: t('mirando los primeros pasos'), configuracion: t('leyendo la configuración del códice'), indice: t('leyendo el índice del códice'),
      capitulo: t('leyendo el capítulo'), capitulos: t('cambiando los capítulos'), bandeja: t('reuniendo lo que espera tu revisión'),
      cursos: t('leyendo los cursos'), itinerarios: t('leyendo los itinerarios'), preguntas: t('leyendo las preguntas'),
      referencias: t('leyendo las referencias'), verificar_referencia: t('comprobando la referencia en internet'), imagenes: t('leyendo las imágenes'),
      imagenes_capitulo: t('buscando las imágenes del capítulo'), imagen_subir: t('guardando la imagen'), historial: t('leyendo el historial'),
      version: t('guardando una versión del códice'), repositorio: t('hablando con el repositorio (git)'), github_pages: t('consultando GitHub'),
      publicacion: t('mirando la publicación'), plan_al_dia: t('calculando qué hay que poner al día'), ejecutar: t('lanzando la tarea'),
      acerca: t('leyendo los datos del sistema'), resumenes: t('leyendo los resúmenes'), huella: t('calculando las huellas del código'),
    };
    const MUDAS = new Set(['libro', 'salida']);      // (las consultas periódicas: no avisan)
    const est = document.createElement('style');
    est.textContent = `
      #trabajando-linea { position: fixed; top: 0; left: 0; right: 0; height: 3px; z-index: 70; overflow: hidden; pointer-events: none; }
      #trabajando-linea::before { content: ''; position: absolute; top: 0; bottom: 0; width: 35%; background: #1d3a5f; border-radius: 2px;
                                  animation: trabajando-va 1.1s ease-in-out infinite; }
      @keyframes trabajando-va { from { left: -35%; } to { left: 100%; } }
      #trabajando { position: fixed; top: .6em; left: 50%; transform: translateX(-50%); z-index: 70; background: #1e2430; color: #fff;
                    font-size: .85em; padding: .4em .9em; border-radius: 16px; box-shadow: 0 3px 12px rgba(0,0,0,.2); max-width: 90vw;
                    font-family: Palatino, Georgia, serif; }
      #trabajando small { display: block; color: #cdd6e2; font-size: .9em; }
      @media (prefers-reduced-motion: reduce) { #trabajando-linea::before { animation: none; left: 0; width: 100%; opacity: .5; } }
      @media print { #trabajando, #trabajando-linea { display: none; } }`;
    document.head.append(est);
    const linea = document.createElement('div'), aviso = document.createElement('div');
    linea.id = 'trabajando-linea'; linea.hidden = true;
    aviso.id = 'trabajando'; aviso.hidden = true; aviso.setAttribute('aria-hidden', 'true');
    // (para los lectores de pantalla, solo QUÉ hace, cuando cambia: no los segundos, que lo harían hablar sin parar)
    const anuncio = document.createElement('div');
    anuncio.setAttribute('role', 'status');
    anuncio.style.cssText = 'position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap';
    document.body.append(linea, aviso, anuncio);
    const pendientes = new Map();     // n → {que, desde}
    // (el tiempo cuenta desde que la página empezó a ESPERAR, aunque las peticiones se vayan sucediendo; el aviso se
    //  quita cuando lleva un momento sin esperar nada, para que no parpadee entre una petición y la siguiente)
    let n = 0, reloj = null, ocupadoDesde = 0, libreDesde = 0, ultimoQue = '';
    function pintar() {
      const ahora = Date.now();
      const lentas = [...pendientes.values()].filter(p => ahora - p.desde > 700);
      if (lentas.length) {
        if (!ocupadoDesde) ocupadoDesde = Math.min(...lentas.map(p => p.desde));
        libreDesde = 0;
        ultimoQue = lentas.reduce((a, p) => p.desde > a.desde ? p : a).que;      // (lo más reciente que espera)
      } else if (ocupadoDesde) {
        if (!pendientes.size && !libreDesde) libreDesde = ahora;
        if (libreDesde && ahora - libreDesde > 1200) { ocupadoDesde = 0; libreDesde = 0; }
      }
      linea.hidden = aviso.hidden = !ocupadoDesde;
      const dicho = ocupadoDesde ? t('Trabajando: {que}…', {que: ultimoQue}) : '';
      if (anuncio.textContent !== dicho) anuncio.textContent = dicho;
      if (!ocupadoDesde) { if (!pendientes.size) { clearInterval(reloj); reloj = null; } return; }
      const s = Math.round((ahora - ocupadoDesde) / 1000);
      aviso.innerHTML = t('Trabajando: {que}…', {que: ultimoQue}) + ` ${s} s` +
        (s >= 6 ? '<small>' + t('La primera vez que se usa cada parte del panel, Julia la compila; después va mucho más rápido.') + '</small>' : '');
    }
    const original = window.fetch.bind(window);
    window.fetch = function (recurso, opciones) {
      const url = typeof recurso === 'string' ? recurso : (recurso && recurso.url) || '';
      const m = url.match(/^(?:https?:\/\/[^/]+)?\/api\/([a-z_]+)/);
      if (!m || MUDAS.has(m[1])) return original(recurso, opciones);
      const metodo = ((opciones && opciones.method) || 'GET').toUpperCase();
      const que = metodo === 'GET' ? (QUE[m[1]] || t('pidiendo datos al panel')) :
                  m[1] === 'capitulo' ? t('guardando el capítulo') : (QUE[m[1]] || t('haciendo lo que has pedido'));
      const id = ++n;
      pendientes.set(id, {que, desde: Date.now()});
      setTimeout(pintar, 750);
      if (!reloj) reloj = setInterval(pintar, 1000);
      const fin = () => { pendientes.delete(id); pintar(); };
      return original(recurso, opciones).then(r => { fin(); return r; }, e => { fin(); throw e; });
    };
  }

  /* EL ICONO DE LA PÁGINA delante de su título (el mismo de la barra o del menú, al tamaño de la letra): así se aprende
     qué icono es cada herramienta mientras se usa. «Escribir», que no está en la barra, lleva el lápiz del ✎ con el que
     se abre desde «Contenido». Es decorativo para los lectores de pantalla (el título ya dice qué es). */
  function ponerIconoTitulo(cabecera) {
    const h1 = cabecera.querySelector('h1');
    // (si el título se traduce entero —<h1 data-t>—, antes de ponerle el icono: después, su texto ya no sería la clave)
    if (h1 && h1.hasAttribute('data-t') && window.CODICE_IDIOMA) { window.CODICE_IDIOMA.traducirPagina(h1.parentNode); }
    const todas = ZONAS.concat(...MENUS.map(m => m[3]));
    const ic = ruta === '/escribir' ? 'escribir' : (todas.find(([r]) => r === aqui) || [])[3];
    if (!h1 || !ic || h1.querySelector('.ico-titulo')) return;
    const est = document.createElement('style');
    est.textContent = `
      h1 .ico-titulo { width: .95em; height: .95em; vertical-align: -.12em; margin-right: .4em; fill: none; stroke: currentColor;
                       stroke-width: 1.7; stroke-linecap: round; stroke-linejoin: round; }`;
    document.head.append(est);
    h1.insertAdjacentHTML('afterbegin', icono(ic).replace('class="ico"', 'class="ico-titulo"'));
  }

  /* LA ETIQUETA EMERGENTE de cada icono (nombre y qué es), accesible: sale al pasar el ratón (tras un momento) y en
     seguida al llegar con el teclado; se puede pasar el ratón por encima sin que se vaya y se cierra con Esc; mientras
     se ve, el icono la tiene como descripción (aria-describedby). No sale con su menú abierto. */
  function ponerGlobo(nav) {
    const globo = document.createElement('div');
    globo.id = 'nav-globo';
    globo.setAttribute('role', 'tooltip');
    globo.hidden = true;
    document.body.append(globo);
    let reloj = null, actual = null;
    function mostrar(el, ya) {
      clearTimeout(reloj);
      reloj = setTimeout(() => {
        const d = el.closest('details');
        if (d && d.open) return;
        globo.innerHTML = `<b>${esc(el.dataset.nombre)}</b><span id="nav-globo-que">${esc(el.dataset.que || '')}</span>`;
        globo.hidden = false;
        const r = el.getBoundingClientRect(), g = globo.getBoundingClientRect();
        globo.style.left = Math.max(8, Math.min(r.left + r.width / 2 - g.width / 2, innerWidth - g.width - 8)) + 'px';
        globo.style.top = (r.bottom + 6) + 'px';
        if (actual && actual !== el) actual.removeAttribute('aria-describedby');
        el.setAttribute('aria-describedby', 'nav-globo-que');
        actual = el;
      }, ya ? 0 : 350);
    }
    function ocultar(ya) {
      clearTimeout(reloj);
      reloj = setTimeout(() => {
        globo.hidden = true;
        if (actual) actual.removeAttribute('aria-describedby');
        actual = null;
      }, ya ? 0 : 150);
    }
    nav.querySelectorAll('[data-nombre]').forEach(el => {
      el.addEventListener('mouseenter', () => mostrar(el));
      el.addEventListener('mouseleave', () => ocultar());
      el.addEventListener('focus', () => { if (el.matches(':focus-visible')) mostrar(el, true); });
      el.addEventListener('blur', () => ocultar(true));
      el.addEventListener('click', () => ocultar(true));
    });
    nav.querySelectorAll('details').forEach(d => d.addEventListener('toggle', () => { if (d.open) ocultar(true); }));
    globo.addEventListener('mouseenter', () => clearTimeout(reloj));
    globo.addEventListener('mouseleave', () => ocultar());
    document.addEventListener('keydown', e => { if (e.key === 'Escape') ocultar(true); });
    addEventListener('scroll', () => ocultar(true), true);
  }

  /* EL TÍTULO DE LA PESTAÑA, en el idioma del autor: <title data-t> en la página (su texto es la clave, y la comprobación
     de traducciones lo encuentra ahí). Se traduce aquí, antes de ponerle delante el nombre del códice: después, md/idioma.js
     ya no reconocería la clave. */
  function traducirTitulo() {
    const el = document.querySelector('title[data-t]');
    if (!el) return;
    el.removeAttribute('data-t');
    document.title = t(document.title.replace(/\s+/g, ' ').trim());
  }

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
    rotulo.title = t('El códice que mantiene este panel (libro.toml)');
    // (si el panel lo ha abierto el Scriptorium, la vuelta a la lista de códices)
    if (libro.biblioteca) {
      const v = document.createElement('a');
      v.href = libro.biblioteca;
      v.className = 'volver al-scriptorium';
      v.textContent = '← Scriptorium';
      v.title = t('La lista de tus códices');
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

  /* EL SERVIDOR DEL LIBRO, desde el panel: «Ver ●» en la barra (verde = en marcha, ámbar = arrancando, gris = parado),
     con un menú para abrirlo, arrancarlo, pararlo o reiniciarlo (panel.jl, /api/libro). Mientras está en marcha, los
     enlaces del panel al códice (/libro/…, la copia de solo lectura) se abren en él, con los bloques ejecutables. */
  function ponerControlLibro(nav) {
    const clave = () => (typeof CLAVE !== 'undefined' ? CLAVE : '');     // (la declara cada página, tras esta barra)
    const pedir = (metodo, cuerpo) => fetch('/api/libro', {method: metodo, headers: {'X-Panel-Clave': clave(), 'Content-Type': 'application/json'},
                                                          body: cuerpo ? JSON.stringify(cuerpo) : undefined}).then(r => r.json());
    const est = document.createElement('style');
    est.textContent = `
      nav.panel-nav .libro-luz { display: inline-block; width: .55em; height: .55em; border-radius: 50%; background: #aab; margin-left: .2em; }
      nav.panel-nav .libro-luz.si { background: #2e9b4f; }
      nav.panel-nav .libro-luz.arrancando { background: #e0a020; animation: libro-latido 1s infinite alternate; }
      @keyframes libro-latido { to { opacity: .35; } }
      nav.panel-nav .menu.libro { min-width: 22em; padding: .6em .7em; }
      nav.panel-nav .menu.libro p { margin: .2em 0 .5em; font-size: .9em; color: #333; }
      nav.panel-nav .menu.libro button { margin: 0 .3em .3em 0; font: inherit; font-size: .9em; padding: .2em .7em; cursor: pointer; }
      nav.panel-nav .menu.libro a.abrir { display: inline-block; padding: .2em .7em; background: #1d3a5f; color: #fff; margin: 0 .3em .3em 0; }
      nav.panel-nav .menu.libro a.abrir.sec { background: #eef2f7; color: #1d3a5f; }
      nav.panel-nav .menu.libro pre { max-height: 12em; overflow: auto; background: #f5f6f8; font-size: .75em; padding: .4em; margin: .3em 0 0;
                                      white-space: pre-wrap; }`;
    document.head.append(est);
    const d = document.createElement('details');
    d.innerHTML = `<summary class="zona" data-nombre="${esc(t('Ver'))}" data-que="${esc(t('Ver el códice: su servidor, con los bloques ejecutables'))}">${icono('ver')}<span class="sr">${esc(t('Ver el códice'))}</span><span class="sr estado-libro"></span><span class="libro-luz" aria-hidden="true"></span></summary>
                   <div class="menu libro"></div>`;
    nav.append(d);
    const luz = d.querySelector('.libro-luz'), menu = d.querySelector('.menu'), resumen = d.querySelector('summary');
    let estado = null, ocupado = false, reloj = null;
    function pintar() {
      const e = estado;
      if (!e) { menu.innerHTML = '<p>' + t('Consultando…') + '</p>'; return; }
      luz.className = 'libro-luz' + (e.en_marcha ? ' si' : e.arrancando ? ' arrancando' : '');
      // (el estado, también para quien no ve el color de la luz: en el texto oculto y en la etiqueta emergente)
      const como = e.en_marcha ? t('servidor en marcha') : e.arrancando ? t('servidor arrancando') : t('servidor parado');
      d.querySelector('.estado-libro').textContent = ` (${como})`;
      resumen.dataset.que = t('Ver el códice con sus bloques ejecutables: {estado}.', {estado: como});
      let texto, botones = '';
      if (e.en_marcha) {
        texto = t('En marcha en {url}', {url: `<code>${e.url}</code>`}) + (e.propio ? t(', arrancado desde el panel') : t(', arrancado fuera del panel (se para en su ventana)')) +
                (e.asistente ? t('; con el modelo del asistente') : '') + t('. Tras regenerar algo, basta con recargar la página del códice.');
        botones = `<a class="abrir" href="${e.url}/index.html" target="_blank">${t('Abrir el códice ↗')}</a>` +
                  (e.propio ? `<button data-a="reiniciar" title="${esc(t('Hace falta si cambia el código del propio servidor (Julia/Servidor)'))}">${t('⟳ Reiniciar')}</button><button data-a="parar">${t('■ Parar')}</button>` : '');
      } else if (e.arrancando) {
        texto = t('Arrancando… ({s} s; suele tardar menos de un minuto, sobre todo en cargar Plots)', {s: e.segundos});
        botones = '<button data-a="parar">' + t('■ Cancelar') + '</button>';
      } else {
        texto = t('Parado. Arráncalo para ver el códice con sus bloques ejecutables (y el asistente, si tienes llm.toml); se para al cerrar el panel.') +
                (e.terminado !== null && e.terminado !== undefined && e.terminado !== 0 ? ' <b>' + t('La última vez terminó con error ({codigo}): mira su salida.', {codigo: e.terminado}) + '</b>' : '');
        botones = '<button data-a="arrancar">' + t('▶ Arrancar') + '</button>' +
                  `<a class="abrir sec" href="/libro/index.html" target="_blank" title="${esc(t('La copia de solo lectura que sirve el panel: los bloques muestran sus resultados guardados'))}">${t('Verlo sin servidor ↗')}</a>`;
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
    // Los enlaces del panel a su copia del códice (/libro/…) se abren en el servidor del códice si está en marcha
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
