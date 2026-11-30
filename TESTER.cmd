@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
title EduGestion - Tests isoles
call "scripts\windows\docker-pret.cmd"
if errorlevel 1 goto :erreur
echo Compilation de l'environnement de validation...
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml build tests
if errorlevel 1 goto :erreur
echo Demarrage de la base de test temporaire (aucun acces a Neon)...
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml up -d --wait --wait-timeout 120 db-test
if errorlevel 1 goto :logs
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml run --rm --no-deps tests
set "RESULTAT=%ERRORLEVEL%"
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml down
if errorlevel 1 echo Attention : nettoyage de la base temporaire non confirme.
if not "%RESULTAT%"=="0" goto :erreur
echo.
echo Tests unitaires, build Vite et suite API/PostgreSQL termines sans erreur.
echo Les tests navigateur et la migration de production restent a valider.
pause
exit /b 0
:logs
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml logs --tail=100 db-test
docker compose -p edugestion-validation-corrige -f docker-compose.validation.yml down
:erreur
echo.
echo Validation incomplete ou en echec. Envoyez le premier message d'erreur.
pause
exit /b 1
