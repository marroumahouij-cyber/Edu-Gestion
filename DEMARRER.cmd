@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
title EduGestion - Demarrage local
if not exist "docker-compose.local.yml" goto :incomplet
if not exist "backend\package.json" goto :incomplet
call "scripts\windows\docker-pret.cmd"
if errorlevel 1 goto :erreur
rem Les variables de ce profil sont exclusivement lues depuis le fichier local.
set "EDUGESTION_LOCAL_DB_PASSWORD="
set "EDUGESTION_LOCAL_JWT_SECRET="
set "EDUGESTION_LOCAL_ADMIN_PASSWORD="
if not exist ".env.local" (
    powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$db=[Guid]::NewGuid().ToString('N'); $jwt=[Guid]::NewGuid().ToString('N')+[Guid]::NewGuid().ToString('N'); $admin='Edu-'+[Guid]::NewGuid().ToString('N'); @('EDUGESTION_LOCAL_DB_PASSWORD='+$db; 'EDUGESTION_LOCAL_JWT_SECRET='+$jwt; 'EDUGESTION_LOCAL_ADMIN_PASSWORD='+$admin) | Set-Content -LiteralPath '.env.local.tmp' -Encoding ASCII"
    if errorlevel 1 goto :erreur
    move /y ".env.local.tmp" ".env.local" >nul
    if errorlevel 1 goto :erreur
)
echo.
echo Construction et demarrage de React, Express et PostgreSQL...
echo Aucun npm ni configuration de PowerShell a modifier.
docker compose --env-file .env.local -p edugestion-local-corrige -f docker-compose.local.yml up -d --build --wait --wait-timeout 180
if errorlevel 1 goto :logs
curl.exe -fsS --max-time 10 http://127.0.0.1:3002/api/health
if errorlevel 1 goto :logs
curl.exe -fsS --max-time 10 http://127.0.0.1:3002/ -o NUL
if errorlevel 1 goto :logs
echo.
echo ===============================================
echo  Application locale prete : http://localhost:3002
echo  Email : superadmin@edugestion.local
for /f "usebackq tokens=1,* delims==" %%A in (".env.local") do if /i "%%A"=="EDUGESTION_LOCAL_ADMIN_PASSWORD" echo  Mot de passe INITIAL : %%B
echo  Si vous l'avez change, utilisez votre nouveau mot de passe.
echo  Conservez .env.local en prive. Ne l'envoyez pas sur GitHub.
echo ===============================================
start "" "http://localhost:3002"
pause
exit /b 0
:incomplet
echo Archive incomplete. Extraire tous les fichiers avant de lancer DEMARRER.cmd.
goto :erreur
:logs
docker compose --env-file .env.local -p edugestion-local-corrige -f docker-compose.local.yml logs --tail=100 app db
:erreur
echo.
echo Demarrage non confirme. Lisez le message ci-dessus et envoyez une capture.
echo Aucune suppression de donnees n'a ete demandee.
pause
exit /b 1
