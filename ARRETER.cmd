@echo off
setlocal
cd /d "%~dp0"
if not exist ".env.local" (
    echo Lancez d'abord DEMARRER.cmd.
    pause
    exit /b 1
)
set "EDUGESTION_LOCAL_DB_PASSWORD="
set "EDUGESTION_LOCAL_JWT_SECRET="
set "EDUGESTION_LOCAL_ADMIN_PASSWORD="
docker compose --env-file .env.local -p edugestion-local-corrige -f docker-compose.local.yml stop
if errorlevel 1 (
    echo Arret non confirme.
    pause
    exit /b 1
)
echo Application locale arretee. Le volume PostgreSQL est conserve.
pause
