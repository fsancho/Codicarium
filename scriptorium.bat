@echo off
rem SCRIPTORIUM: doble clic para abrir la biblioteca en el navegador (biblioteca/biblioteca.jl).
rem Para cerrarla (y los paneles que se hayan abierto desde ella), cierra esta ventana.
rem Si faltan Julia o git, ofrece instalarlos (con winget, el instalador de Windows) y sigue sin cerrar la ventana.
rem Con "ventana" (asi lo abre su icono, que se crea desde el Scriptorium): sin ventana negra (biblioteca/ventana.jl).
rem (BIBLIOTECA_SOLO_COMPROBAR=1: solo dice donde estan Julia y git, sin abrir nada; para probar este fichero)
setlocal
title Scriptorium
cd /d "%~dp0"

if /i "%~1"=="ventana" goto ventana

call :buscar_julia
if not defined JULIA (
  echo.
  echo   Hace falta Julia ^(el lenguaje con el que funcionan los codices^), y no esta en este ordenador.
  call :instalar Julialang.Juliaup "Julia" "https://julialang.org/install/"
  call :buscar_julia
)
if not defined JULIA (
  echo.
  echo   No encuentro Julia. Si acabas de instalarla, cierra esta ventana y vuelve a abrir este fichero.
  echo.
  pause
  exit /b 1
)

call :buscar_git
if not defined GIT (
  echo.
  echo   Hace falta git ^(guarda las versiones de cada codice^), y no esta en este ordenador.
  call :instalar Git.Git "git" "https://git-scm.com/downloads"
  call :buscar_git
)
if not defined GIT (
  echo.
  echo   No encuentro git. Si acabas de instalarlo, cierra esta ventana y vuelve a abrir este fichero.
  echo.
  pause
  exit /b 1
)

if "%BIBLIOTECA_SOLO_COMPROBAR%"=="1" (
  echo Julia: %JULIA%
  echo git: %GIT%
  exit /b 0
)
echo Abriendo el Scriptorium... (la primera vez prepara lo que necesita: puede tardar unos minutos)
"%JULIA%" --startup-file=no biblioteca\biblioteca.jl
if errorlevel 1 pause
exit /b 0

rem -- Sin ventana negra: si falta algo, no se podria preguntar nada; se abre la normal, que ofrece instalarlo --
:ventana
call :buscar_julia
call :buscar_git
if not defined JULIA goto con_consola
if not defined GIT goto con_consola
set "SCRIPTORIUM_VENTANA=1"
"%JULIA%" --startup-file=no biblioteca\biblioteca.jl
exit /b 0
:con_consola
start "Scriptorium" cmd /c .\scriptorium.bat
exit /b 0

rem -- Donde puede estar Julia: en el PATH o donde la dejan sus instaladores (juliaup, o el instalador clasico) --
:buscar_julia
set "JULIA="
for /f "delims=" %%i in ('where julia 2^>nul') do if not defined JULIA set "JULIA=%%i"
if defined JULIA goto :eof
if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\julia.exe" set "JULIA=%LOCALAPPDATA%\Microsoft\WindowsApps\julia.exe"
if defined JULIA goto :eof
if exist "%USERPROFILE%\.juliaup\bin\julia.exe" set "JULIA=%USERPROFILE%\.juliaup\bin\julia.exe"
if defined JULIA goto :eof
for /d %%d in ("%LOCALAPPDATA%\Programs\Julia*") do if exist "%%d\bin\julia.exe" set "JULIA=%%d\bin\julia.exe"
goto :eof

rem -- Donde puede estar git; si no estaba en el PATH, se anade (lo usan la biblioteca y el panel por su nombre) --
:buscar_git
set "GIT="
for /f "delims=" %%i in ('where git 2^>nul') do if not defined GIT set "GIT=%%i"
if defined GIT goto :eof
if exist "%ProgramFiles%\Git\cmd\git.exe" set "GIT=%ProgramFiles%\Git\cmd\git.exe"
if not defined GIT if exist "%LOCALAPPDATA%\Programs\Git\cmd\git.exe" set "GIT=%LOCALAPPDATA%\Programs\Git\cmd\git.exe"
if defined GIT for %%g in ("%GIT%") do set "PATH=%PATH%;%%~dpg"
goto :eof

rem -- Instalar con winget (id, nombre, pagina de descarga); sin winget, o si se dice que no, abre la pagina --
:instalar
where winget >nul 2>nul
if errorlevel 1 (
  echo   Instalalo desde %~3 ^(se abre en el navegador^) y vuelve a abrir este fichero.
  start "" "%~3"
  goto :eof
)
echo.
choice /c SN /m "  Lo instalo ahora (S = si, N = no)"
if errorlevel 2 (
  echo   Instalalo desde %~3 ^(se abre en el navegador^) y vuelve a abrir este fichero.
  start "" "%~3"
  goto :eof
)
echo   Instalando %~2... (puede pedir permiso a Windows)
winget install --id %~1 -e --accept-source-agreements --accept-package-agreements
goto :eof
