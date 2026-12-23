@echo off
title Panel del codice (arrancando...)
rem Abre el panel de mantenimiento del libro (doble clic). Para cerrarlo, cierra esta ventana.
cd /d "%~dp0\..\.."
julia -O1 herramientas\panel\panel.jl %*
pause
