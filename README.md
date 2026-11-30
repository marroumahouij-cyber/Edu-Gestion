# EduGestion — gestion d'écoles primaires (multi-écoles)

Application web : **React (Vite)** + **Node.js/Express** + **PostgreSQL**, Docker. Chaque école a ses données totalement isolées ; un **Super Admin** crée et gère les écoles.

## Mise à jour des règles métier (version candidate)

**Avant toute mise à jour d’une base existante**, lire [le rapport de vérification et guide de migration](docs/VERIFICATION_REGLES_METIER.md). Les tests unitaires passent ; les tests PostgreSQL, navigateur et le build restent à exécuter dans votre environnement. Ne pas supprimer les volumes ni recréer les comptes.

## Démarrage rapide (Docker — nouvelle installation uniquement)
```powershell
copy .env.example .env        # puis éditez .env (voir docs/INSTALLATION_WINDOWS.md)
docker compose up -d --build
```
Ouvrez **http://localhost:3001** — comptes : voir `ACCOUNTS_AND_ACCESS_GUIDE.md`.

## Documentation
| Fichier | Contenu |
|---|---|
| `docs/INSTALLATION_WINDOWS.md` | Installation complète pas à pas (Windows, VS Code, Docker, PostgreSQL) |
| `ACCOUNTS_AND_ACCESS_GUIDE.md` | Adresses, identifiants de développement, gestion des comptes et mots de passe |
| `COMPLETE_USER_GUIDE.md` | Mode d'emploi de chaque rôle et module, exemple complet |
| `docs/VERIFICATION_REGLES_METIER.md` | Rapport actuel, 9 règles, limites, sauvegarde, migration et tests |
| `docs/RAPPORT_FINAL.md` | Rapport historique livré avec la version originale (ne valide pas cette mise à jour) |
| `docs/TESTS.md` | Lancer les tests |

## Structure
```
backend/   API Express, migrations SQL, scripts, tests
  migrations/001_init.sql   schéma PostgreSQL (school_id partout, clés composites)
  src/       auth, resources (CRUD), people (comptes, messagerie), school (devoirs, PDF…), saas (Super Admin), seed
src/       interface React (design d'origine conservé : style.css)
e2e/       tests navigateur (Playwright)
Dockerfile, docker-compose*.yml
```

## Démarrage Windows en un clic (installation locale séparée)

Extraire toute l’archive et ouvrir Docker Desktop. Double-cliquer sur `DEMARRER.cmd` pour le profil isolé `http://localhost:3002`, puis `TESTER.cmd` pour la validation isolée. Voir `LIRE_MOI_WINDOWS.txt`. `ARRETER.cmd` conserve les données locales. Ce profil ne récupère pas la base Neon existante.
