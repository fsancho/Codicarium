@echo off
rem MIS LIBROS: doble clic para abrir la biblioteca en el navegador (biblioteca/biblioteca.jl).
rem Para cerrarla (y los paneles que se hayan abierto desde ella), cierra esta ventana.
cd /d "%~dp0"
where julia >nul 2>nul
if errorlevel 1 (
  echo.
  echo   Hace falta Julia, y no esta instalada en este ordenador ^(o no se encuentra^).
  echo   Instalala desde https://julialang.org/install/ y vuelve a abrir este fichero.
  echo.
  pause
  exit /b 1
)
where git >nul 2>nul
if errorlevel 1 (
  echo.
  echo   Hace falta git ^(guarda las versiones de cada libro^), y no esta instalado.
  echo   Instalalo desde https://git-scm.com/downloads y vuelve a abrir este fichero.
  echo.
  pause
  exit /b 1
)
echo Abriendo "Mis libros"... (la primera vez puede tardar un poco)
julia --startup-file=no biblioteca\biblioteca.jl
if errorlevel 1 pause
