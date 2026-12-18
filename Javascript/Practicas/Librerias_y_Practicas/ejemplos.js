/**
 * ejemplos.js — prácticas del capítulo «Librerías y prácticas», en JavaScript
 *
 * CÓMO USARLO
 *   Con Node, desde esta carpeta: node ejemplos.js (o, en VS Code, «Ejecutar y depurar»).
 */

// Cargar la librería (su ruta, relativa a esta carpeta)
const {sumaHasta, media} = require("../../Librerias/ejemplo.js");

// La suma de los primeros números, uno a uno
console.log(sumaHasta(10));

// Comprobar el resultado con la fórmula n(n+1)/2
const n = 100;
if (sumaHasta(n) !== n * (n + 1) / 2) throw new Error("la suma no coincide con la fórmula");

// La media de los n primeros números es (n + 1) / 2
console.log(media([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]), (10 + 1) / 2);
