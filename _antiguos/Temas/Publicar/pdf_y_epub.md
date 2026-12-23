## El códice en PDF y en EPUB

Hay lectores que quieren el códice entero en un fichero: para imprimirlo, para leerlo sin conexión o en un lector de libros electrónicos. El sistema lo prepara en dos formatos, en `descargas/`, junto al paquete:

* un **PDF**, `descargas/<clave>.pdf`, en A4: con una portada, el contenido de partes, capítulos y secciones, cada capítulo en una página nueva, el número de página al pie y los marcadores de partes, capítulos y secciones para moverse por él;
* un **EPUB**, `descargas/<clave>.epub`, para cualquier lector de libros electrónicos: un capítulo detrás de otro, con su índice navegable de partes, capítulos y secciones.

Salen **como se ven en la web**: la tarea «Preparar el PDF y el EPUB del códice» abre cada capítulo en Chrome y se queda con lo que imprimiría: con los bloques numerados, las citas, las figuras, las pestañas desplegadas y los resultados guardados de los bloques ejecutables, sin los botones. Las fórmulas van en SVG (se ven en cualquier lector) y los enlaces entre capítulos llevan al sitio dentro del mismo fichero. Lo que solo vive en la página —ejecutar el código, el asistente, el mapa, las piezas con deslizadores— no está; la portada de la copia lo dice y lleva a la web. Para que no pesen más de la cuenta, las imágenes grandes se reducen a lo que pide una página impresa (1400 píxeles de ancho) y se recomprimen; las figuras interactivas de los bloques, como imágenes; y una animación, en su primer fotograma.

Se piden en la página Configuración del panel, «PDF y EPUB del códice» (`edicion` en `[web]` de `libro.toml`: `["pdf", "epub"]`, uno de los dos o ninguno). Con eso, la portada del códice los ofrece en «Recursos», y la pieza «PDF y EPUB» del panel avisa cuando un capítulo es más reciente que ellos. No hace falta rehacerlos a mano: preparar la publicación los rehace cuando están desfasados. Necesitan Node y Chrome, como las anclas del mapa, y conexión: si faltan, se publica sin ellos y se avisa.

Para **un capítulo suelto** no hace falta nada: al pie de cada capítulo, «Imprimir» lo imprime, o lo guarda en PDF, con el estilo de impresión de las páginas.

