# Tests de la version candidate

1. À la racine : `node --test tests/businessRules.test.js` (sans installation).
2. Installez les dépendances avec `npm ci` à la racine et dans `backend`.
3. À la racine : `docker compose -f docker-compose.test.yml up -d`. Attendez que PostgreSQL soit prêt.
4. Dans `backend` : `npm test`. Cette suite exige la base locale `edugestion_test` sur le port 5434.
5. À la racine : `npm run build`.
6. Playwright : `pip install playwright` puis `playwright install chromium`. N’exécutez `python e2e/e2e_ecole.py http://localhost:3001` et `python e2e/e2e_superadmin.py http://localhost:3001` que sur une installation jetable avec DEV_SEED=true et un volume distinct. Ne jamais pointer vers une base réelle.
7. Une fois les tests terminés : `docker compose -f docker-compose.test.yml down` (seule la base de test temporaire est arrêtée).

Voir VERIFICATION_REGLES_METIER.md pour les tests manuels, le bilan réel et la sauvegarde.
