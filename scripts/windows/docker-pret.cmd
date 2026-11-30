@echo off
where docker.exe >nul 2>&1
if errorlevel 1 (
    echo Docker Desktop est introuvable. Installez Docker Desktop pour Windows.
    exit /b 1
)
docker compose version >nul 2>&1
if errorlevel 1 (
    echo Docker Compose est indisponible. Mettez Docker Desktop a jour.
    exit /b 1
)
docker info >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "%ProgramFiles%\Docker\Docker\Docker Desktop.exe" start "" "%ProgramFiles%\Docker\Docker\Docker Desktop.exe"
echo En attente du moteur Docker Desktop...
for /l %%I in (1,1,60) do (
    docker info >nul 2>&1
    if not errorlevel 1 exit /b 0
    timeout /t 3 /nobreak >nul
)
echo Docker ne repond pas. Ouvrez Docker Desktop et verifiez son etat.
exit /b 1
