/*
Ejemplos.js — exercise script for the first chapter (example)

HOW TO USE IT: with Node (https://nodejs.org), from this folder,
    node Ejemplos.js
*/

// Load the library (relative path from this folder)
const { suma_hasta } = require("{{ruta_librerias}}/Ejemplo.js");

// Try it
console.log(suma_hasta(10));

// Check the result against the formula
const n = 100;
console.log(suma_hasta(n) === n * (n + 1) / 2);
