/*
Ejemplos.js — prácticas del primer capítulo (ejemplo)

CÓMO USARLO: con Node (https://nodejs.org), desde esta carpeta,
    node Ejemplos.js
*/

// Cargar la librería (ruta relativa desde esta carpeta)
const { suma_hasta } = require("{{ruta_librerias}}/Ejemplo.js");

// Probarla
console.log(suma_hasta(10));

// Comprobar el resultado con la fórmula
const n = 100;
console.log(suma_hasta(n) === n * (n + 1) / 2);
