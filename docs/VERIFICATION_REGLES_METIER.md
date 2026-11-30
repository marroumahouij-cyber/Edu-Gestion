# EduGestion — Vérification et corrections des neuf règles métier

**Version candidate à valider sur PostgreSQL avant déploiement.** Base de travail : archive EduGestionEcolePrimaire-main.zip fournie par l'utilisateur. Aucun accès à la base Neon, aux comptes réels, aux déploiements ou au dépôt distant n'a été utilisé pour modifier des données.

## 1. Bilan des contrôles

| Règle | Code d'origine | Correction dans cette archive | Test exécuté ici | Résultat réel |
|---|---|---|---|---|
| 1. Âge | Non | Date valide, niveau primaire, âge calculé selon l'année sélectionnée ; contrôle UI et trigger SQL | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 2. Redoublants | Non | Indicateur redoublant et contrôle de l'inscription précédente au même niveau | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 3. Conflits enseignants | Partiel | Intervalles qui se chevauchent, année, création et modification, verrou d'école | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 4. Salles/classes | Partiel | Même logique pour salle et classe ; salle disponible ; créneaux contigus autorisés | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 5. Doubles paiements | Non | Semestre, tarif, solde, paiement partiel, identifiant de requête unique, transaction et trigger | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 6. Réinscription et parents | Partiel | Historique enrollments, même ID élève, conservation des liens parent, doublons détectés, historique consultable | API/SQL non | Non validé en intégration |
| 7. Confidentialité | Partiel | Filtrage école/enfant, restrictions API et masquage de données de comptes, présence explicite, accès aux devoirs et aux PDF | API/SQL non | Non validé en intégration |
| 8. Élève sans classe | Non | Préinscription distincte ; inscription définitive avec classe réelle de même école/année et capacité | Unitaire UI oui ; API/SQL non | Unitaire réussi ; intégration non validée |
| 9. Affectation enseignant | Partiel | Compte administratif séparé ; affectation à classe réelle, enseignant actif, école et année de classe | API/SQL non | Non validé en intégration |

## 2. Choix métier à confirmer avant production

- **Âge :** seuil minimal de 6 ans au 31 décembre de l'année de début pour la 1re année, puis 7, 8, 9, 10 et 11 ans. Aucune limite d'âge maximale arbitraire. Les niveaux CP, CE1, CE2, CM1, CM2, 6e et les niveaux commençant par 1–6 sont reconnus. Cette convention est une hypothèse de projet, pas une certification de conformité à la réglementation tunisienne. Confirmer les niveaux et le seuil souhaités.
- **Redoublement :** le dossier doit déjà comporter une inscription au même niveau dans l'année précédente. Les historiques antérieurs qui n'existaient pas dans la base d'origine ne sont pas inventés ; les régulariser à partir de dossiers authentiques avant d'enregistrer un redoublement concerné. Une réinscription ne recrée pas l'élève ni le parent. L'historique stocke une classe par année, pas les transferts de classe successifs à l'intérieur de la même année. Les homonymes ayant exactement nom/prénom/date identiques déclenchent une alerte à vérifier administrativement.
- **Paiements :** les frais annuels sont divisés à parts égales entre S1 et S2 (arrondi à 3 décimales, différence dans S2), auxquels s'ajoutent les frais explicitement rattachés à un semestre. Si une grille tarifaire s'applique, elle remplace le tarif annuel par défaut comme dans le code original. Les anciens paiements sans semestre sont conservés sans modifier les montants et libellés. Pour calculer le solde, ils sont imputés d'abord au S1 puis au S2 après les versements explicitement ventilés. Vérifier cette convention comptable avant migration de production ; des paiements anciens peuvent nécessiter une ventilation réelle. Les tarifs historiques non connus ne sont pas inventés. Une modification de la grille peut affecter les soldes de l'année ; vérifier l'historique tarifaire avant utilisation.
- **Enseignants :** la création d'un compte enseignant administratif sans classe reste autorisée pour éviter une dépendance circulaire lors de la création d'une école ; toute affectation pédagogique exige une classe réelle. Une classe porte son année ; les nouvelles classes des années suivantes sont créées séparément.
- **Présences :** une présence doit être saisie explicitement ; aucune présence n'est déduite de l'absence de données. Les anciennes absences restent des absences.
- **Sécurité :** l'application utilise des requêtes SQL filtrées selon l'utilisateur authentifié et des clés étrangères composites pour isoler les écoles. Il n'y a pas de politiques PostgreSQL RLS par parent. Le mot de passe du rôle SQL doit rester côté serveur. Ce travail n'est pas un audit de sécurité exhaustif. Le cahier des charges original détaillé des autres permissions n'a pas été fourni au-delà des règles demandées et des fonctionnalités du ZIP ; les permissions existantes de consultation des notes, paiements, devoirs, annonces et messagerie sont conservées.

## 3. Résultats observés, limites et preuves

- `node --test tests/businessRules.test.js` : 12 tests, 12 réussites, 0 échec. Exécution réelle de fonctions de validation pure, sans navigateur ni serveur. Voir `docs/preuves/tests-unitaires.txt`.
- `node --check` : syntaxe des scripts JavaScript frontend/backend/tests OK. Les 7 fichiers JSX ont été parsés par le compilateur TypeScript, sans erreur de syntaxe. Les deux scripts Playwright Python ont été parsés sans erreur. Cela n'est pas un build React et ne valide pas le SQL.
- `npm ci` (racine et backend) : téléchargement des dépendances impossible, erreur DNS `EAI_AGAIN` vers registry.npmjs.org.
- `npm run build` : échec au démarrage, `vite: not found` (dépendances indisponibles).
- `npm test` (backend) : échec au chargement de `dotenv/config` (`ERR_MODULE_NOT_FOUND`), aucun scénario API/SQL n'a pu atteindre le serveur. PostgreSQL et Docker ne sont pas installés dans l'environnement de vérification. Les migrations, tests d'intégration et parcours Playwright sont **non exécutés**. Aucune conclusion de réussite de bout en bout ne peut donc être formulée.
- `backend/tests/business-rules.test.js` : scénarios d'intégration ajoutés (création d'écoles temporaires, âge, redoublement, conflits et concurrence, paiements, réinscription, accès, présence et absence, classe obligatoire). Les anciennes suites sont conservées avec les fixtures adaptées aux règles plus strictes. Les résultats historiques de l'ancien rapport ne valent pas pour cette version.
- Les sources `src/style.css`, `public/images/logo-ecole.svg`, `public/images/hero-ecole.svg`, les pages de login et les principaux composants gardent leurs styles existants. Les formulaires et tableaux comportent de nouveaux champs et actions pour les règles métier. Aucune refonte graphique. L'apparence finale n'a pas pu être inspectée dans le navigateur.
- Le ZIP ne contient pas de fichiers `.env` réels, dépendances installées ou données de production. Les seuls mots de passe inclus sont ceux des exemples/tests déjà prévus dans le dépôt.

## 4. Installation et validation sur base de test (Windows / VS Code)

Décompressez le ZIP dans un dossier différent du projet actuel et ouvrez-le dans VS Code. Ouvrez Docker Desktop. Dans PowerShell à la racine du dossier :

```powershell
npm ci
node --test tests/businessRules.test.js
npm run build
cd backend
npm ci
cd ..
docker compose -f docker-compose.test.yml up -d
docker compose -f docker-compose.test.yml exec db-test pg_isready -U edugestion_test -d edugestion_test
cd backend
npm test
cd ..
```

Attendez que `pg_isready` affiche `accepting connections` avant `npm test`. Si un test échoue, corrigez la cause et n'appliquez pas la migration de production. Cette base de tests est séparée (127.0.0.1:5434, nom edugestion_test), et le code de test refuse une autre cible. Après les tests :

```powershell
docker compose -f docker-compose.test.yml down
```

Pour les tests navigateur sur une **nouvelle base jetable**, configurez un projet Docker différent (ex. `docker compose -p edugestion-manual-test --env-file .env.test-local up -d --build` avec un fichier `.env.test-local` dérivé de `.env.example`, des mots de passe de test et APP_PORT=3002, DEV_SEED=true, NODE_ENV=development). Cette commande ne doit pas utiliser votre base Neon ni le volume de production. Vérifiez les scénarios ci-dessous sur http://localhost:3002 ; vous pouvez aussi lancer les scripts Playwright de `e2e/` en passant cette URL.

## 5. Sauvegarder et mettre à jour sans perte de données

Ne supprimez jamais votre ancien dossier, `.env`, ni volume Docker. Ne lancez pas `docker compose down -v`, `DROP TABLE`, `TRUNCATE`, ou un seed sur vos données réelles. Avant de remplacer les fichiers, créez une sauvegarde testée et vérifiez vos paramètres. Les étapes suivantes sont des instructions à effectuer chez vous ; elles n'ont pas été exécutées ici.

### A. Si vous utilisez Docker pour l'application complète

Depuis votre ancien dossier, avec le conteneur db démarré :

```powershell
docker compose exec -T db pg_dump -U edugestion -d edugestion -Fc -f /tmp/edugestion-before.dump
docker compose cp db:/tmp/edugestion-before.dump ./edugestion-before.dump
docker compose exec -T db pg_restore -l /tmp/edugestion-before.dump
```

Conservez le fichier dump hors du dépôt Git. Vérifiez aussi une restauration dans une base séparée. Testez la migration sur une copie de cette sauvegarde avant production. Gardez vos `.env` existants (mêmes secrets JWT, mot de passe DB, identifiants, nom de projet Docker et volume). Copiez ensuite les sources modifiées et la migration `backend/migrations/002_business_rules.sql` dans le dossier original en conservant la migration 001 intacte. Mettez `DEV_SEED=false` pour une base réelle. Depuis ce même dossier :

```powershell
docker compose up -d --build
docker compose logs --tail=150 app
```

Le backend exécute automatiquement la migration dans une transaction. Vérifiez le message `Migration appliquée : 002_business_rules.sql`, puis `http://localhost:3001/api/health`. Vérifiez les vrais comptes et les totaux avant et après. Ne faites pas ces opérations sur la base réelle tant que les tests sur une copie n'ont pas passé.

### B. Si vous utilisez VS Code + PostgreSQL Docker uniquement

Sauvegarde avec `docker compose -f docker-compose.db.yml exec -T db pg_dump -U edugestion -d edugestion -Fc -f /tmp/edugestion-before.dump` puis `docker compose -f docker-compose.db.yml cp db:/tmp/edugestion-before.dump ./edugestion-before.dump`. Gardez `backend/.env` existant. Après validation en test, copiez les sources dans le dossier original et gardez `DEV_SEED=false`. Lancez :

```powershell
docker compose -f docker-compose.db.yml up -d
cd backend
npm ci
npm run migrate
npm run dev
```

Dans un second terminal VS Code, à la racine :

```powershell
npm ci
npm run dev
```

Ouvrez http://localhost:5173 (API via proxy Vite vers localhost:3001). Vérifiez les comptes existants et le journal du backend.

### C. Si vous utilisez Render, Neon et Vercel

1. Sauvegardez/dupliquez la base Neon et utilisez une branche de test. Testez cette migration sur cette branche dans un environnement de staging ; **ne connectez pas `npm test` à Neon**.
2. Vérifiez les anomalies historiques avec `docs/controle_donnees_avant_migration.sql`. Conservez les variables Render existantes, en particulier DATABASE_URL et JWT_SECRET, et `DEV_SEED=false`. La migration ne supprime aucune ancienne ligne, mais n'invente pas d'années d'inscription antérieures à ce qui est réellement enregistré.
3. Dans le dépôt Git original, ouvrez une branche (ex. `fix/regles-metier`), copiez les sources corrigées, commitez et poussez. Ne poussez jamais `.env`, dump ou node_modules. Vérifiez le diff et validez la branche avant fusion.
4. Déployez l'API et le frontend compatibles ensemble après les tests. Le Dockerfile existant permet aussi de servir le frontend et l'API sur un seul domaine Render. Si vous avez déjà un frontend Vercel séparé, vérifiez la réécriture `/api/*` vers votre API Render : la configuration de production de Vercel n'est pas dans le ZIP, donc elle n'a pas été vérifiée ni remplacée. Gardez les réglages qui fonctionnaient dans votre projet.
5. Testez `/api/health`, l'authentification du Super Admin, les deux écoles et les comptes parents existants. Vérifiez les montants et l'historique. Si une migration échoue, analysez le journal : la transaction ne doit pas être partiellement appliquée. En cas de problème après validation/écriture, privilégiez la restauration sur une branche de secours et le retour contrôlé, pas la suppression de tables.

## 6. Tests manuels sur navigateur — uniquement dans l'école de test

Utilisez des données temporaires et un parent de test. Créez au moins deux classes CP/CE1, deux enseignants, une salle disponible, un élève avec son parent, une autre école et des élèves non liés. Configurez l'année 2026-2027 et un tarif annuel de 1 000 DT (ou S1=500 et S2=500). Choisissez un niveau/année cohérents pour chaque élève.

| N° | Où cliquer et quoi saisir | Résultat attendu (à observer) |
|---|---|---|
| 1 | Direction → Classes : CP A, année 2026-2027. Élèves → Ajouter, date de naissance 01/01/2026, CP A, statut inscrit. Refaire avec 31/12/2020. | Premier refus : âge insuffisant. Second accepté si classe disponible. Une date impossible est refusée. |
| 2 | Créer une CE1 de 2025-2026 et une CE1 de 2026-2027. Créer un élève né en 2018 dans la première. Élèves → bouton Réinscrire, sélectionner 2026-2027 et CE1 ; cocher Redoublant. | Même ID, 2 inscriptions dans Historique. Redoublement sans historique ou sans coche refusé. |
| 3 | Emploi du temps → Ajouter : lundi 08:00–10:00, professeur 1, classe 1. Ajouter lundi 09:00–11:00, professeur 1, classe 2. | Erreur enseignant déjà occupé. Essayer aussi une modification d'un cours existant. |
| 4 | Créer un second créneau avec professeur 2, classe 2, même salle, 09:00–10:00. Puis tester même classe / salle différente et un créneau 10:00–11:00. | Conflits salle et classe refusés ; créneau contigu accepté. Marquer la salle indisponible puis tenter un nouveau cours. Créer une classe dans une autre année et vérifier qu'un créneau de la même heure ne crée pas de faux conflit. |
| 5 | Grille tarifaire/paramètres : 1 000 DT annuels. Paiements → Ajouter pour un élève sans paiement : S1, 200 DT puis 300 DT. Réessayer 500 DT en S1 puis payer S2. | Partiellement payé, reste 300, puis Payé/0. Doublon S1 refusé ; S2 possible. Vérifier reçu, message parent, actualisation de la page et nombre d'enregistrements. Tester un double-clic et une double requête via les tests API. |
| 6 | Inscrire un élève avec un parent, saisir note/absence/paiement. Créer sa classe pour l'année suivante puis Élèves → Réinscrire. Revenir à Historique. Se connecter avec le même parent. | Dossier unique, anciens bulletins et paiements conservés, même identifiant et mot de passe. Pour un frère/une sœur : Comptes utilisateurs → compte parent → Enfants, cocher l'enfant supplémentaire. |
| 7 | Se connecter en parent. Consulter Élèves, Présences et absences, Devoirs, Notes et Paiements. Depuis les outils développeur, vérifier les appels API (suite automatisée fournie). | Uniquement enfants liés. Pas d'enseignants privés, de comptes ou journal, ni données autre école. Un devoir ou PDF d'un autre élève doit être refusé. Les présences ne sont visibles que si saisies. |
| 8 | Super Admin → créer une nouvelle école ; direction → Élèves → Ajouter sans classe (statut inscrit). Refaire en préinscription. | Inscription refusée, préinscription possible et clairement distincte. Après création d'une classe réelle, l'affectation peut être validée. |
| 9 | Dans cette nouvelle école, créer le compte enseignant (administratif), puis Affectations → Ajouter sans classe. Créer une classe et réessayer. | Pas d'affectation sans classe ; affectation valide ensuite. Une classe d'une autre école doit être refusée. |

Répéter les scénarios dans au moins deux écoles et une nouvelle école créée par le Super Admin. Les tests API de `backend/tests/business-rules.test.js` sont conçus pour vérifier les contrôles côté serveur et la base. La validation définitive nécessite que ces tests et le build passent, puis une démonstration navigateur réussie.

## 7. Principaux fichiers modifiés

- `backend/migrations/002_business_rules.sql` : inscriptions, validation âge/classes, historique, année, conflits, semestre, idempotence, soldes, présence ; migration additive.
- `backend/src/resources.js`, `school.js`, `auth.js`, `people.js`, `notify.js`, `app.js`, `db.js`, `seed.js` : contrôles, transactions, périmètres, import CSV, reçus et bulletins, messages et démarrage.
- `src/businessRules.js`, `schemas.js`, `components.jsx`, `App.jsx`, `Admin.jsx` : validations UI, champs et actions. CSS et images d'origine inchangées.
- `tests/businessRules.test.js`, `backend/tests/business-rules.test.js`, suites historiques et scripts e2e adaptés.

**Ne pas présenter cette livraison comme une application certifiée opérationnelle avant la validation sur une base PostgreSQL de test.**
