# HealthBridge

**Plateforme d’ingestion de données de santé fictives — Backend, infrastructure cloud & DevSecOps**

![Ruby](https://img.shields.io/badge/Ruby-3.4-CC342D?logo=ruby&logoColor=white)
![Rails](https://img.shields.io/badge/Rails-8.1-D30001?logo=rubyonrails&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18-4169E1?logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-8-DC382D?logo=redis&logoColor=white)
![Sidekiq](https://img.shields.io/badge/Sidekiq-8-B1003E)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![CI](https://github.com/louanflamain/seimeia-training-stack/actions/workflows/ci.yml/badge.svg?branch=main)

HealthBridge simule une plateforme recevant des fichiers JSON de plusieurs établissements de santé, via HTTP ou SFTP. Elle valide les documents, les déduplique et traite leurs mesures de manière asynchrone, puis expose les résultats dans une interface d'administration et une API REST.

Ce projet personnel vise à démontrer la capacité à concevoir une application backend **et à maîtriser son cycle de vie opérationnel**, depuis l'intégrité des données jusqu'à la construction, la sécurisation et la publication de ses images Docker.

> **État du projet :** application, infrastructure Docker de développement et de production locale, contrôles de sécurité et pipeline de publication GHCR opérationnels. Le provisionnement d'un serveur Debian avec Ansible, le déploiement distant et l'observabilité constituent les prochaines étapes.
>
> **Périmètre :** démonstrateur indépendant, utilisant exclusivement des données synthétiques. Aucun patient réel, aucune revendication de certification HDS ou de conformité réglementaire. Ce projet ne représente pas l'infrastructure d'une entreprise existante.

**Lecture rapide pour comprendre le projet :** [architecture](#architecture) · [choix de sécurité et de fiabilité](#sécurité-et-fiabilité) · [pipeline CI/CD](#cicd-et-registre-dimages) · [prochaines étapes](#limites-et-roadmap).

## Sommaire

- [Vue d'ensemble](#vue-densemble)
- [Architecture](#architecture)
- [Pipeline d'ingestion](#pipeline-dingestion)
- [Modèle de données](#modèle-de-données)
- [Sécurité et fiabilité](#sécurité-et-fiabilité)
- [Démarrage en développement](#démarrage-en-développement)
- [Exécution en production locale](#exécution-en-production-locale)
- [Utilisation et API REST](#utilisation-et-api-rest)
- [Tests et validation](#tests-et-validation)
- [CI/CD et registre d'images](#cicd-et-registre-dimages)
- [Exploitation et diagnostic](#exploitation-et-diagnostic)
- [Structure du dépôt](#structure-du-dépôt)
- [Limites et roadmap](#limites-et-roadmap)

## Vue d'ensemble

### Ce que le projet démontre

| Domaine | Réalisations concrètes |
| --- | --- |
| Backend | Ruby on Rails, API REST versionnée, interface Web, services métier, validations et tests |
| Données | PostgreSQL, JSONB, contraintes SQL, transactions et verrous pessimistes |
| Traitements asynchrones | Sidekiq, Redis, files spécialisées, tâches périodiques, réconciliation des imports |
| Infrastructure | Dockerfiles multi-stage, Docker Compose, réseaux isolés, healthchecks, volumes et reverse proxy TLS |
| DevSecOps | Authentification, RBAC, tokens à scopes, limitation de débit, SFTP par clé SSH, scans de code et d'images |
| Livraison | GitHub Actions, build et scan des images, publication sur GHCR après validation de `main` |

### Fonctionnalités

- Gestion des établissements : création, modification, consultation et désactivation.
- Import de documents JSON depuis l'interface Web, l'API REST ou le serveur SFTP.
- Contrôle de l'établissement émetteur, de la taille et du contenu des documents.
- Déduplication SHA-256 par établissement et traitement idempotent des imports.
- Historique, filtres, détail des mesures, statistiques et relance manuelle des imports.
- Collecte SFTP périodique, archivage des fichiers traités et mise à l'écart des fichiers rejetés.
- Tableau de bord applicatif et interface Sidekiq réservée aux administrateurs.
- Endpoints de santé distincts pour le processus applicatif et ses dépendances.

### Stack technique

| Couche | Technologies |
| --- | --- |
| Application | Ruby 3.4.13, Rails 8.1, Active Record, ERB, Hotwire |
| Serveur applicatif | Puma, Thruster en production |
| Données | PostgreSQL 18.7, Solid Cable (base distincte sur la même instance) |
| Jobs | Active Job, Sidekiq 8, sidekiq-cron, Redis 8 |
| Cache et rate limiting | Redis 8 dédié, RedisCacheStore |
| Transfert | OpenSSH SFTP, image Debian 13 slim |
| Reverse proxy | Caddy 2, TLS |
| Conteneurisation | Docker, Docker Compose, images Rails dev/prod distinctes |
| Tests et sécurité | Minitest, RuboCop, Brakeman, Bundler Audit, Importmap Audit, Trivy |
| Livraison | GitHub Actions, GitHub Container Registry (GHCR) |
| À venir | Ansible, Datadog, Sentry, sauvegarde et restauration |

## Architecture

### Infrastructure de production locale

```mermaid
flowchart LR
    Browser[Administrateur / utilisateur Web]
    ApiClient[Client API]
    Hospital[Établissement de santé fictif]
    subgraph HOST[Hôte Docker — healthbridge-prod]
        subgraph FRONT[Réseau frontend]
            Caddy[Caddy : HTTPS]
            Web[Web : Thruster + Puma + Rails]
        end
        subgraph EDGE[Réseau sftp_edge]
            SFTP[OpenSSH SFTP]
        end
        Volume[(Volume SFTP partagé)]
        subgraph BACK[Réseau backend interne]
            PG[(PostgreSQL)]
            Redis[(Redis jobs / AOF)]
            Cache[(Redis cache)]
            Worker[Sidekiq worker]
            Collector[Sidekiq collector]
            Migrate[Migration one-shot]
        end
        Caddy -->|HTTP 8080| Web
        Web -->|SQL| PG
        Web -->|Cache / rate limiting| Cache
        Web -->|Enqueue| Redis
        Redis -->|imports / default| Worker
        Redis -->|sftp| Collector
        Worker -->|Transactions| PG
        Worker -->|Cache si nécessaire| Cache
        SFTP -->|Dépôt| Volume
        Volume -->|Lecture locale| Collector
        Collector -->|Register| PG
        Collector -->|Enqueue| Redis
        Migrate -->|Migrations| PG
    end
    Browser -->|HTTPS 443| Caddy
    ApiClient -->|HTTPS 443| Caddy
    Hospital -->|SSH / SFTP 2223 en local| SFTP
```

Le service `web` est connecté aux réseaux `frontend` et `backend`. Le serveur SFTP n'a pas d'accès direct à PostgreSQL ou Redis : le collecteur lit les fichiers via un volume partagé. Les workers, les bases et les caches n'exposent pas de port sur l'hôte en production.

### Responsabilités des conteneurs

| Service | Responsabilité | Limite RAM prod |
| --- | --- | ---: |
| `caddy` | TLS, reverse proxy, filtrage du readiness check public | 128 Mio |
| `web` | Interface, API REST, enregistrement et mise en queue | 768 Mio |
| `worker` | Traitement des imports et réconciliation (`imports`, `default`) | 512 Mio |
| `collector` | Collecte des fichiers SFTP (`sftp`) | 384 Mio |
| `sftp` | Accès SFTP cloisonné par établissement | 128 Mio |
| `db` | PostgreSQL : données métier et Solid Cable | 768 Mio |
| `redis` | Files Sidekiq, retries, planification, persistance AOF | 256 Mio |
| `redis_cache` | Cache applicatif et compteurs de rate limiting | 128 Mio |
| `migrate` | Migration ponctuelle avant le démarrage des services Rails | 512 Mio (temporaire) |

Les huit services permanents totalisent environ 3 Gio de limites mémoire configurées. Ce ne sont pas des mesures de consommation ni un dimensionnement garanti. Pour un futur VPS de démonstration, 4 vCPU et 8 Gio constituent un point de départ à valider par des mesures.

### Séparation des environnements

| | Développement | Production locale |
| --- | --- | --- |
| Compose | `compose.yml` | `compose.production.yml` |
| Code Rails | Montage du dépôt dans le conteneur | Intégré à l'image de production |
| HTTP | `http://localhost:3000` | `https://localhost` via Caddy |
| SFTP | `127.0.0.1:2222` | Port configurable, ex. `127.0.0.1:2223` |
| PostgreSQL / Redis | Ports locaux pour le développement | Aucun port publié |
| Secrets | `.env` | `.env.production` |
| Dépendances | Gems dev et test disponibles | Gems de production uniquement |
| Logs | Sortie des services | STDOUT + rotation des logs Docker |

Les volumes et réseaux sont séparés par projet Compose (`healthbridge-prod` en production). Ne pas réutiliser les bases de développement pour les tests de production.

## Pipeline d'ingestion

### Import HTTP et SFTP

```mermaid
sequenceDiagram
    autonumber
    actor Client as Client Web / API
    participant Web as Rails
    participant SFTP as Serveur SFTP
    participant Collector as Collector Sidekiq
    participant DB as PostgreSQL
    participant Queue as Redis / Sidekiq
    participant Worker as Worker Sidekiq
    alt Import HTTP
        Client->>Web: Upload JSON authentifié
        Web->>DB: Register, contrôle et checksum
        Web->>Queue: ProcessImportJob si nécessaire
        Web-->>Client: Résultat de l'enregistrement
    else Import SFTP
        Client->>SFTP: Upload .part puis renommage .json
        Queue->>Collector: CollectSftpFilesJob périodique
        Collector->>SFTP: Lecture via volume partagé
        Collector->>DB: Register + contrôle de l'identité SFTP
        Collector->>Queue: ProcessImportJob si nécessaire
        Note over SFTP,Collector: Archivage ou rejet selon résultat
    end
    Queue->>Worker: Identifiant de l'import
    Worker->>DB: Verrou, validation et transaction
    alt Toutes les mesures valides
        Worker->>DB: Commit des mesures et statut completed
    else Erreur métier
        Worker->>DB: Rollback des mesures et statut failed
    end
    Client->>Web: Consultation de l'import
    Web->>DB: Lecture des résultats
    Web-->>Client: Statut et données
```

Le diagramme présente le parcours nominal. En cas de doublon, l'import existant est retrouvé ; un nouveau traitement n'est demandé que si nécessaire. Une erreur de mise en queue après enregistrement ne supprime pas l'import : la réconciliation permet de le reprendre.

### Cycle de vie des imports

```mermaid
stateDiagram-v2
    [*] --> pending: Enregistrement valide
    pending --> processing: Job prend le verrou
    processing --> completed: Transaction validée
    processing --> failed: Erreur métier / rollback
    processing --> pending: Exception technique / rollback
    pending --> pending: Réconciliation ou remise en queue
    failed --> pending: Relance manuelle
    completed --> [*]
```

Le statut `processing` est écrit à l'intérieur de la transaction de traitement ; il peut donc ne pas être observable depuis une autre connexion avant le commit. Un fichier refusé dès l'enregistrement (JSON invalide, établissement inconnu, etc.) n'entre pas dans ce cycle.

### Services et jobs

| Composant | Rôle |
| --- | --- |
| `Imports::Register` | Parse le JSON, vérifie l'établissement actif et l'identité SFTP si applicable, calcule le SHA-256, enregistre ou retrouve l'import |
| `Imports::Enqueue` | Met en queue les imports en attente et trace les tentatives |
| `Imports::Process` | Verrouille l'import, valide et insère les mesures dans une transaction |
| `Imports::Retry` | Réinitialise et remet en queue un import éligible |
| `Sftp::Collect` | Récupère les fichiers prêts, contrôle leur type/taille, archive ou rejette |
| `Statistics::Overview` | Agrège les statistiques métier du tableau de bord et de l'API |
| `ProcessImportJob` | Queue `imports`, traitement d'un import |
| `ReconcilePendingImportsJob` | Queue `default`, toutes les 15 minutes ; reprise bornée des imports en attente |
| `CollectSftpFilesJob` | Queue `sftp`, toutes les minutes ; collecte des établissements configurés |

Le worker consomme `imports` et `default` avec une concurrence configurée à 3 ; le collecteur utilise une concurrence de 1. Les processus sont séparés pour que les opérations de collecte ne monopolisent pas les threads de traitement des imports.

## Modèle de données

```mermaid
erDiagram
    HEALTHCARE_FACILITIES ||--o{ FILE_IMPORTS : receives
    FILE_IMPORTS ||--o{ MEASUREMENTS : contains
    USERS ||--o{ SESSIONS : owns
    HEALTHCARE_FACILITIES {
        bigint id PK
        string name
        string code UK
        string sftp_username UK
        boolean active
    }
    FILE_IMPORTS {
        bigint id PK
        bigint healthcare_facility_id FK
        string filename
        string checksum
        string status
        jsonb payload
        text error_message
        datetime processed_at
        datetime last_enqueued_at
        integer reconciliation_attempts
    }
    MEASUREMENTS {
        bigint id PK
        bigint file_import_id FK
        integer source_row
        string patient_identifier
        integer heart_rate
        decimal temperature
        integer oxygen_saturation
    }
    USERS {
        bigint id PK
        string email_address UK
        string password_digest
        string role
    }
    SESSIONS {
        bigint id PK
        bigint user_id FK
        string ip_address
        string user_agent
    }
    API_TOKENS {
        bigint id PK
        string name
        string token_digest UK
        string scopes
        datetime expires_at
        datetime revoked_at
    }
```

Diagramme simplifié (timestamps omis ; `scopes` est un tableau PostgreSQL). Solid Cable conserve son propre schéma dans la base `healthbridge_production_cable`, sur la même instance PostgreSQL. Solid Queue et Solid Cache ne sont pas utilisés : Sidekiq et RedisCacheStore les remplacent.

## Sécurité et fiabilité

### Choix d'architecture

| Risque ou problématique | Réponse implémentée |
| --- | --- |
| Fichiers identiques reçus plusieurs fois | SHA-256 sur les octets du document + index unique `(healthcare_facility_id, checksum)` |
| Inscriptions concurrentes | Verrou pessimiste sur l'établissement et contrainte SQL d'unicité |
| Job rejoué | Vérification du statut sous verrou ; index unique sur `(file_import_id, source_row)` |
| Mesure invalide au milieu d'un import | Rollback des mesures ; conservation du statut `failed` et de l'erreur métier |
| Redis indisponible après enregistrement | Import conservé en `pending`, réponse HTTP 503 côté API et réconciliation périodique |
| Jobs et cache en concurrence | Deux instances Redis séparées : AOF `everysec` + `noeviction` pour les jobs ; cache volatil `allkeys-lru` |
| Fichier SFTP incomplet | Dépôt `.part`, puis renommage atomique `.json` ; seuls les fichiers prêts sont collectés |
| Accès SFTP inter-établissements | Chroot, permissions Unix, clés SSH et vérification du code établissement au niveau applicatif |
| Écriture excessive du collecteur | Système de fichiers en lecture seule, tmpfs pour les chemins nécessaires, capacités Linux réduites |
| Exposition des dépendances | Réseau backend interne, absence de ports PostgreSQL et Redis publiés en production |
| Secrets dans les images | Injection des variables au runtime, exclusions Git/Docker ; clés SFTP publiques montées séparément |

PostgreSQL reste la source de vérité. Les jobs transportent des identifiants d'imports, pas le document entier. La réconciliation réduit le risque d'import bloqué entre la transaction SQL et la mise en queue ; elle ne constitue pas une garantie de livraison exactement une fois.

### Contrôle d'accès

| Accès Web | Visiteur | Viewer | Admin |
| --- | :---: | :---: | :---: |
| Dashboard, établissements, imports | Non | Oui | Oui |
| Créer / modifier un établissement | Non | Non | Oui |
| Déposer un fichier, relancer un import | Non | Non | Oui |
| Sidekiq Web | Non | Non | Oui |

L'authentification Web repose sur les sessions Rails persistées et un cookie signé, avec mots de passe hachés via `has_secure_password`. Les autorisations sont contrôlées côté serveur, pas seulement par l'affichage des boutons.

L'API utilise des tokens Bearer opaques, avec digest SHA-256 en base, expiration, révocation et scopes `read` / `write`. Les tokens ne sont pas cloisonnés par établissement : voir les limites du démonstrateur.

Le rate limiting est configuré à 120 requêtes/minute par IP et 60 par minute par token pour l'API, ainsi qu'une protection de la connexion Web. Le cache Redis dédié stocke les compteurs ; en cas d'indisponibilité ou d'éviction, ces limites peuvent être affaiblies.

### Durcissement SFTP

- Authentification par clé publique, pas de mot de passe ni de shell interactif pour les comptes SFTP.
- Comptes statiques `hospital_001` et `hospital_002`, avec UID distincts ; dossiers chroot détenus par root et `incoming` privés.
- Clés hôte persistantes dans un volume ; clés publiques clients fournies hors image via montage en lecture seule.
- Collecte locale sur `/srv/sftp`, sans connexion SSH du collecteur ; verrou par établissement, déplacement vers une zone de traitement et contrôle des fichiers non réguliers / liens symboliques.
- Le collecteur fonctionne actuellement en root avec `DAC_OVERRIDE` pour lire les fichiers déposés en mode privé, avec `cap_drop: ALL`, `read_only: true` et `no-new-privileges`. Ce privilège résiduel est un compromis explicite à réduire ultérieurement.

Créer un établissement dans Rails ne crée pas automatiquement son compte système. Le provisionnement et la révocation des accès SFTP restent des opérations d'infrastructure.

## Démarrage en développement

### Prérequis

- Git, Docker Engine ou Docker Desktop, Docker Compose v2.
- Client OpenSSH (`ssh`, `ssh-keygen`, `sftp`).
- Ruby 3.4.13 et Bundler 2.6.9 (facultatifs sur l'hôte si toutes les commandes Rails passent par Docker ; Mise peut gérer les versions locales).
- Make (facultatif, pour les raccourcis du dépôt).

### 1. Cloner le dépôt et configurer l'environnement

```bash
git clone https://github.com/louanflamain/seimeia-training-stack.git
cd seimeia-training-stack
cp .env.example .env
```

Adapter les valeurs de `.env` à partir du modèle du dépôt. Les variables attendues par Compose sont notamment :

```dotenv
DB_USER=healthbridge
DB_PASSWORD=<mot-de-passe-local>
DB_PORT=5432
```

Générer un mot de passe local, par exemple avec `openssl rand -hex 32`, puis remplacer le placeholder. Dans Docker, Rails utilise automatiquement `db:5432`, `redis:6379` et `redis_cache:6379` ; ces noms désignent des services Compose, pas des adresses de la machine hôte.

### 2. Préparer les clés SFTP

```bash
mkdir -p docker/sftp/keys
ssh-keygen -t ed25519 -f ~/.ssh/healthbridge_hospital_001 -C hospital_001
ssh-keygen -t ed25519 -f ~/.ssh/healthbridge_hospital_002 -C hospital_002
```

Si les clés existent déjà, les réutiliser plutôt que les écraser. Les fichiers privés restent dans `~/.ssh/`. Placer **uniquement les clés publiques** dans `docker/sftp/keys/`, avec les noms attendus par le script `docker/sftp/entrypoint.sh`. Vérifier cette convention dans le script avant la copie :

```bash
grep -nE 'sftp-keys|authorized_keys|\.pub' docker/sftp/entrypoint.sh
```

Ce dossier est monté en lecture seule sous `/run/sftp-keys` dans le service SFTP. Il doit être préparé avant le démarrage du service. Ne jamais copier les clés privées dans le contexte Docker.

### 3. Construire et démarrer les services

```bash
docker compose config --quiet
docker compose build web sftp
docker compose up -d --wait db redis redis_cache sftp
docker compose run --rm --no-deps web bin/rails db:prepare
docker compose up -d --no-build
docker compose ps -a
```

Si les bases de test ne sont pas initialisées :

```bash
docker compose exec web bin/rails db:test:prepare
```

L'interface est disponible à l'adresse **http://localhost:3000**. Les clés SSH, le port PostgreSQL et les éventuels conflits de ports doivent être vérifiés si un service ne démarre pas.

### 4. Créer un administrateur

Depuis un terminal interactif sur l'hôte (Bash ou Zsh), saisir un mot de passe de démonstration sans l'inscrire dans l'historique :

```bash
printf 'Mot de passe administrateur : '
read -rs HB_PASSWORD
printf '\n'
printf '%s' "$HB_PASSWORD" | docker compose exec -T web bin/rails runner \
  'User.create!(email_address: "admin@healthbridge.local", password: STDIN.read, role: :admin); puts "Admin created"'
unset HB_PASSWORD
```

Si le compte existe déjà, ne pas relancer `create!`. Utiliser un mot de passe robuste et unique. Pour tester les autorisations, créer un deuxième compte avec `role: :viewer` et une adresse distincte.

Les établissements de démonstration peuvent être créés depuis le tableau de bord. En développement, les seeds Rails peuvent également être utilisés si nécessaire ; examiner `db/seeds.rb` avant de les lancer.

## Exécution en production locale

Cette configuration exécute Rails avec `RAILS_ENV=production`, un reverse proxy HTTPS, des images autonomes, des ressources limitées et des réseaux isolés. Elle sert à reproduire les conditions de déploiement sans exposer l'application sur Internet.

### 1. Configurer les variables de production

```bash
cp .env.production.example .env.production
chmod 600 .env.production
```

Exemple de configuration (remplacer les valeurs entre chevrons) :

```dotenv
RAILS_IMAGE=healthbridge:production
SFTP_IMAGE=healthbridge-sftp:production
APP_HOST=localhost
PUBLIC_BIND_IP=127.0.0.1
SFTP_PORT=2223
DB_NAME=healthbridge_production
DB_USER=healthbridge
DB_PASSWORD=<secret-unique>
SECRET_KEY_BASE=<secret-rails-stable>
RAILS_LOG_LEVEL=info
```

```bash
openssl rand -hex 32  # DB_PASSWORD
openssl rand -hex 64  # SECRET_KEY_BASE
```

Ne pas changer `SECRET_KEY_BASE` à chaque redémarrage : les cookies et données signées existants peuvent devenir invalides. Les variables d'initialisation PostgreSQL ne modifient pas automatiquement le mot de passe d'une base déjà persistée.

Préparer les clés publiques SFTP comme en développement. Vérifier également que les ports 80, 443 et 2223 sont libres.

### 2. Construire et démarrer

Définir un raccourci shell depuis la racine du dépôt :

```bash
prod() {
  docker compose --env-file .env.production -f compose.production.yml "$@"
}
```

Ce raccourci doit être redéfini dans un nouveau terminal, sauf s'il est ajouté à la configuration du shell.

```bash
prod config --quiet
prod build web sftp
prod up -d --no-build
prod ps -a
```

Le service `migrate` exécute `bin/rails db:migrate` et doit finir avec **`Exited (0)`**. Ce n'est pas un service permanent. Les services Rails attendent la réussite des migrations et les healthchecks de leurs dépendances. Vérifier que la base `cable` et son schéma sont présents lors de la première initialisation.

```bash
prod logs migrate
prod exec web bin/rails db:migrate:status
prod exec web curl -fsS http://127.0.0.1:8080/health/ready
```

### 3. Accéder à l'application en HTTPS

Caddy fournit un certificat local pour `localhost`. Pour les requêtes curl, récupérer uniquement le certificat public de l'autorité locale :

```bash
prod cp caddy:/data/caddy/pki/authorities/local/root.crt /tmp/healthbridge-root.crt
curl --cacert /tmp/healthbridge-root.crt https://localhost/up
```

Dans le navigateur, utiliser **https://localhost**. Un avertissement est possible tant que l'autorité locale n'est pas approuvée. Pour un domaine réel, Caddy pourra gérer un certificat public après configuration du DNS et des accès réseau. Ne pas désactiver la vérification TLS pour contourner ce problème.

Créer un compte admin en reprenant la commande de développement et en remplaçant `docker compose exec -T` par `prod exec -T`. Les comptes et données de production sont distincts de ceux du développement.

### 4. Télécharger les images publiées sur GHCR (alternative au build local)

Les images sont taguées par le SHA Git du commit validé. Sélectionner le même commit pour les deux images et les fichiers Compose :

Dans `.env.production`, remplacer les deux références (remplacer `<sha>` par le SHA Git effectivement publié) :

```dotenv
RAILS_IMAGE=ghcr.io/louanflamain/seimeia-training-stack-rails:<sha>
SFTP_IMAGE=ghcr.io/louanflamain/seimeia-training-stack-sftp:<sha>
```

Sur une machine Linux AMD64 compatible :

```bash
prod pull web sftp
prod up -d --no-build
prod ps -a
```

Les packages publics peuvent être téléchargés anonymement. Si leur visibilité est privée, une authentification GHCR avec une autorisation de lecture des packages est requise. Ne pas stocker ce token dans le dépôt.

Les images CI actuelles ciblent Linux AMD64. Pour les machines ARM64 (dont les VM Apple Silicon), préférer un build local natif ou prévoir une évolution multiarchitecture de la CI ; le support multiarchitecture n'est pas encore implémenté.

## Utilisation et API REST

### 1. Exemple de document

Créer un établissement actif dans l'interface, par exemple `HOSP-001` associé au compte SFTP `hospital_001`. Enregistrer ensuite ce document dans `measurements.json` :

```json
{
  "facility_code": "HOSP-001",
  "measurements": [
    {
      "patient_id": "PAT-DEMO-001",
      "heart_rate": 78,
      "temperature": 37.2,
      "oxygen_saturation": 98
    },
    {
      "patient_id": "PAT-DEMO-002",
      "heart_rate": 86,
      "temperature": 36.9,
      "oxygen_saturation": 97
    }
  ]
}
```

Le document doit être un objet JSON valide contenant le code de l'établissement et une liste de mesures. Les valeurs sont fictives ; les bornes applicatives servent à contrôler la cohérence des données de démonstration, pas à établir un diagnostic médical. La taille maximale d'un document importé est de 1 Mio.

### 2. Interface Web

| Page | Usage |
| --- | --- |
| `/` | Dashboard et statistiques |
| `/facilities` | Gestion des établissements |
| `/imports` | Historique des documents et statut |
| `/imports/new` | Déposer un fichier JSON (admin) |
| `/imports/:id` | Détail et mesures du document |
| `/sidekiq` | Supervision des jobs (admin) |

Déposer le fichier depuis `/imports/new`, puis consulter le statut de traitement et les deux mesures associées. Un nouvel upload du même contenu ne doit pas créer un second import pour le même établissement.

### 3. API REST versionnée

| Méthode | Route | Scope | Description |
| --- | --- | --- | --- |
| GET | `/api/v1/facilities` | read | Lister les établissements |
| GET | `/api/v1/facilities/:id` | read | Consulter un établissement |
| POST | `/api/v1/facilities` | write | Créer un établissement (201) |
| PATCH | `/api/v1/facilities/:id` | write | Modifier un établissement (204) |
| GET | `/api/v1/imports` | read | Lister les imports, filtres `status` et `facility_id` |
| GET | `/api/v1/imports/:id` | read | Consulter un import |
| POST | `/api/v1/imports` | write | Déposer un fichier multipart (`file`) |
| POST | `/api/v1/imports/:id/retry` | write | Relancer un import éligible |
| GET | `/api/v1/statistics` | read | Statistiques agrégées |

La référence des routes de la version effectivement exécutée est disponible avec `prod exec web bin/rails routes` (ou `docker compose exec web bin/rails routes` en développement).

### 4. Exemple d'appel authentifié

Créer un token temporaire depuis la production locale :

```bash
prod exec web bin/rails runner \
  'record, token = ApiToken.issue!(name: "README demo", scopes: ["read", "write"]); puts token'
```

Copier le token dans une variable shell sans l'écrire en clair dans l'historique :

```bash
printf 'API token : '
read -rs API_TOKEN
printf '\n'
```

```bash
curl --cacert /tmp/healthbridge-root.crt \
  -H "Authorization: Bearer $API_TOKEN" \
  https://localhost/api/v1/statistics

curl --cacert /tmp/healthbridge-root.crt -i \
  -H "Authorization: Bearer $API_TOKEN" \
  -F 'file=@measurements.json;type=application/json' \
  https://localhost/api/v1/imports
```

En développement, remplacer `https://localhost` par `http://localhost:3000`, retirer `--cacert` et créer le token dans la base de développement. Une réponse HTTP réussie à l'import signifie que l'enregistrement a été accepté ; elle ne garantit pas la réussite du traitement asynchrone.

| Code HTTP | Cas typiques |
| --- | --- |
| 200 | Consultation ou import accepté |
| 201 / 204 | Création / mise à jour d'établissement |
| 400 | Paramètre obligatoire manquant |
| 401 | Token absent, expiré, révoqué ou invalide |
| 403 | Scope insuffisant |
| 404 | Ressource introuvable |
| 409 | Établissement inactif ou relance non autorisée par le statut |
| 422 | Validation métier ou document invalide |
| 429 | Limite de requêtes dépassée |
| 503 | Mise en queue indisponible |

Révoquer le token de démonstration après utilisation :

```bash
prod exec web bin/rails runner \
  'ApiToken.where(name: "README demo").find_each(&:revoke!)'
unset API_TOKEN
```

### 5. Import SFTP de bout en bout

L'établissement `HOSP-001` doit exister, être actif et avoir `hospital_001` comme identifiant SFTP. Le fichier `measurements.json` doit contenir `HOSP-001` et un contenu inédit si l'on souhaite observer un nouvel import (changer les identifiants fictifs des patients pour distinguer cet essai de l'upload HTTP).

```bash
sftp -P 2223 -o IdentitiesOnly=yes \
  -i ~/.ssh/healthbridge_hospital_001 hospital_001@127.0.0.1
```

Dans le client SFTP, en partant du dossier local contenant le JSON :

```text
pwd
cd /incoming
put measurements.json measurements.json.part
chmod 600 measurements.json.part
rename measurements.json.part measurements.json
exit
```

Le collecteur détecte le fichier lors d'un cycle périodique. Il le déplace dans sa zone de traitement, enregistre l'import et demande son traitement au worker. Les fichiers déposés pour un autre établissement sont rejetés.

```bash
prod logs --tail=100 collector worker
prod exec collector find /srv/sftp/.collector/hospital_001/archived -type f
prod exec collector find /srv/sftp/.collector/hospital_001/rejected -type f
```

Vérifier ensuite le résultat dans `/imports` et le détail des mesures. Un fichier archivé signifie qu'il a franchi la phase de collecte et d'enregistrement ; le résultat métier final est indiqué par le statut de l'import dans PostgreSQL.

## Tests et validation

### Tests automatisés

L'application utilise Minitest et les fixtures Rails. Les tests sont conçus pour vérifier les validations et contraintes SQL, les services d'import, la déduplication, le rollback, les jobs, les endpoints et les autorisations. L'adaptateur Active Job de test permet de tester l'orchestration sans dépendre de l'exécution réelle d'un worker.

```bash
# Avec le Makefile, en développement
make test
make lint
make security

# Ou directement dans les conteneurs
docker compose exec web bin/rails test
docker compose exec web bin/rubocop
docker compose exec web bin/brakeman --no-pager
docker compose exec web bin/bundler-audit
docker compose exec web bin/importmap audit
```

Les tests système sont également prévus dans le workflow GitHub Actions. Leur périmètre dépend des scénarios présents dans `test/system/` ; leur réussite ne constitue pas à elle seule une recette end-to-end complète.

### Recette manuelle de production locale

| Scénario | Résultat attendu |
| --- | --- |
| Démarrage de la stack | Services permanents actifs, migration terminée avec code 0 |
| Healthchecks | Liveness et readiness HTTP 200 lorsque les dépendances répondent |
| HTTPS | Accès via Caddy, pas d'exposition directe de Rails ou des bases |
| Authentification Web | Redirection sans session ; admin et viewer avec permissions distinctes |
| Autorisations API | 401 sans token, 403 sans scope d'écriture, 429 au-delà du quota |
| JSON valide | Import `completed`, toutes les mesures présentes |
| Même contenu sous un autre nom | Aucun import ni aucune mesure en double |
| Deux mesures dont la seconde est invalide | Import `failed`, aucune mesure partielle conservée |
| JSON mal formé / établissement inconnu ou inactif | Refus avant création de l'import |
| Relance d'un document toujours invalide | Nouvel échec contrôlé, sans doublons de mesures |
| Dépôt SFTP `.part` | Ignoré tant que le fichier n'est pas renommé `.json` |
| SFTP et code d'établissement différent | Fichier rejeté, aucune donnée métier créée |
| Accès au chroot d'un autre établissement | Refus au niveau du serveur SFTP |
| Recréation des conteneurs | Données et clés hôte persistantes |

Ces scénarios documentent les contrôles à reproduire ; ils ne constituent pas une certification ni un rapport de test indépendant. La recette locale a été réalisée pendant le développement du projet. Les tests de charge, les incidents contrôlés et la restauration de sauvegardes restent à réaliser et mesurer.

## CI/CD et registre d'images

### Workflow GitHub Actions

```mermaid
flowchart TD
    PR[Pull request] --> Checks
    Main[Push sur main, y compris merge] --> Checks
    subgraph Checks[Contrôles applicatifs]
        Ruby[Brakeman + Bundler Audit]
        JS[Importmap Audit]
        Lint[RuboCop]
        Test[Tests Rails]
        System[Tests système]
    end
    Checks -->|Tous réussis| Builds
    subgraph Builds[Build et scan des images en parallèle]
        Rails[Image Rails production] --> TR[Trivy Rails]
        SSH[Image SFTP] --> TS[Trivy SFTP]
    end
    Builds -->|Tous réussis| Gate{Push sur main ?}
    Gate -->|Non| End[CI terminée sans publication]
    Gate -->|Oui| Artifact[Artifacts des images scannées]
    Artifact --> Publish[Chargement et publication]
    Publish --> Registry[(GHCR — tags par SHA)]
    Registry -.-> Future[Déploiement Ansible à venir]
```

Les contrôles applicatifs et les deux builds/scans doivent réussir pour que la publication soit autorisée. Une pull request ne publie pas d'image. Un merge déclenche une nouvelle CI sur `main` : c'est cette exécution qui décide de la publication.

| Job | Responsabilité |
| --- | --- |
| `scan_ruby` | Analyse statique Rails et audit des gems |
| `scan_js` | Audit des dépendances JavaScript importmap |
| `lint` | Qualité du code avec RuboCop |
| `test`, `system-test` | Tests applicatifs et système avec PostgreSQL et Redis |
| `docker` | Matrix Rails/SFTP, build et scan Trivy |
| `publish` | Récupération des artifacts et push GHCR, sur `main` uniquement |

Les images construites et scannées sont transférées via des artifacts temporaires (`docker save` / `docker load`) pour éviter de les reconstruire avant publication. Le job de publication dispose de `packages: write` ; les autres jobs utilisent principalement `contents: read`. Le token GitHub Actions est fourni par GitHub et n'a pas à être créé manuellement.

**Security gate actuel :** Trivy bloque uniquement les vulnérabilités `CRITICAL` disposant d'un correctif (`ignore-unfixed: true`). Les vulnérabilités HIGH et les CRITICAL sans correctif sont hors de ce gate ; elles ne doivent pas être considérées comme inexistantes. Les autres audits gardent leurs propres critères d'échec.

### Images disponibles

| Image | Référence |
| --- | --- |
| Rails (web, worker, collector, migrate) | `ghcr.io/louanflamain/seimeia-training-stack-rails:<commit-sha>` |
| SFTP | `ghcr.io/louanflamain/seimeia-training-stack-sftp:<commit-sha>` |

Consulter les [exécutions GitHub Actions](https://github.com/louanflamain/seimeia-training-stack/actions) et les [packages GHCR](https://github.com/louanflamain?tab=packages). Le tag SHA facilite la traçabilité, mais n'est pas intrinsèquement immuable : le digest de l'image est l'identifiant à privilégier pour un déploiement strictement reproductible.

Les deux publications sont indépendantes : un incident de registre peut faire réussir un push et échouer l'autre. Avant tout déploiement, vérifier que les deux images correspondant à la version choisie sont disponibles. La publication ne déclenche pas encore de déploiement distant automatique.

## Exploitation et diagnostic

### Healthchecks

| Endpoint | Usage |
| --- | --- |
| `/up` | Healthcheck natif Rails |
| `/health/live` | Vérifie que le processus applicatif répond |
| `/health/ready` | Vérifie PostgreSQL et Redis des jobs ; HTTP 503 si une dépendance est indisponible |

En production, `/health/ready` est destiné aux contrôles internes et son accès public est bloqué par Caddy. Le readiness actuel ne garantit pas que les workers, le cache Redis, la collecte SFTP ou Solid Cable sont fonctionnels : ils nécessitent des contrôles complémentaires.

```bash
prod ps -a
prod logs --tail=100 web worker collector
prod exec web curl -i http://127.0.0.1:8080/health/live
prod exec web curl -i http://127.0.0.1:8080/health/ready
prod exec web bin/rails runner 'puts "Rails boot OK"'
```

Pour inspecter les ressources :

```bash
docker stats --no-stream $(prod ps -q)
```

### Sidekiq et statistiques métier

```bash
prod exec redis redis-cli LLEN queue:imports
prod exec redis redis-cli LLEN queue:sftp
prod exec redis redis-cli ZCARD retry
prod exec redis redis-cli ZCARD dead
```

```bash
prod exec web bin/rails runner '
  pp FileImport.group(:status).count
  puts "Measurements: #{Measurement.count}"
'
```

Le compteur `Processed` de Sidekiq mesure des exécutions de jobs, pas des documents traités avec succès. Les tâches de collecte et de réconciliation continuent à s'exécuter même lorsqu'aucun fichier n'arrive. Les statistiques métier proviennent de PostgreSQL.

### Persistance et redémarrage

Les volumes nommés conservent les données PostgreSQL, Redis jobs, les fichiers SFTP, les clés hôte SSH et les données de Caddy. Le cache Redis est volontairement volatil.

```bash
prod down
prod up -d --no-build
```

**Ne pas utiliser `down -v` sauf suppression volontaire de toutes les données du projet.** Les volumes ne constituent pas une sauvegarde. La stratégie de backup et le test de restauration sont encore à mettre en place.

### Diagnostic rapide

| Symptôme | Vérification |
| --- | --- |
| `prod: command not found` | Redéfinir la fonction shell dans le terminal |
| `migrate` en `Exited` | Vérifier le code de sortie et `prod logs migrate` ; 0 est attendu |
| Rails en boucle de redémarrage | `prod run --rm --no-deps web bin/rails runner 'puts "Rails boot OK"'` et lire le début de l'exception |
| Base `cable` introuvable | Vérifier `database.yml`, `cable.yml`, le schéma et les migrations de production |
| Fichier non collecté | Vérifier extension, permissions, compte SFTP, code établissement, cron et logs collector |
| Import `pending` | Vérifier les queues Sidekiq, le worker, Redis et les tentatives de réconciliation |
| Push GHCR interrompu | Vérifier le message final et relancer le job échoué si l'artifact est encore disponible |

## Structure du dépôt

```text
seimeia-training-stack/
├── app/
│   ├── controllers/          # API REST, interface Web, healthchecks
│   ├── jobs/                 # Jobs d'import, collecte et réconciliation
│   ├── models/               # Modèles métier et authentification
│   ├── services/             # Ingestion, traitement, collecte, statistiques
│   └── views/                # Interface d'administration
├── config/
│   ├── database.yml          # PostgreSQL (primary + cable en production)
│   ├── cable.yml             # Solid Cable
│   ├── sidekiq.yml           # Worker métier
│   └── sidekiq_collector.yml # Collecteur dédié
├── db/                       # Migrations, schémas, seeds
├── docker/
│   ├── rails/
│   │   ├── development/Dockerfile
│   │   └── production/Dockerfile
│   ├── sftp/                 # Dockerfile, sshd_config, entrypoint
│   └── caddy/Caddyfile
├── test/                     # Tests et fixtures
├── .github/workflows/ci.yml  # Tests, scans, build et publication GHCR
├── .env.example
├── .env.production.example
├── compose.yml
├── compose.production.yml
├── Makefile
└── README.md
```

Les fichiers `.env` réels, secrets Rails et clés privées ne doivent pas être versionnés. L'arborescence est volontairement synthétique.

## Limites et roadmap

### Compromis assumés à ce stade

- Le projet utilise un hôte Docker unique. Il ne propose pas encore de haute disponibilité, de réplication ou de bascule automatique.
- La réconciliation est bornée et la déduplication protège le résultat métier ; une garantie exactly-once de bout en bout n'est pas revendiquée.
- Les tokens API et les comptes Web ne disposent pas encore d'une isolation fine par établissement. L'isolation SFTP, elle, est implémentée au niveau des comptes et des contrôles métier.
- Les comptes SFTP sont statiques ; la désactivation d'un établissement en base ne révoque pas automatiquement sa clé SSH.
- Le collecteur possède un privilège résiduel pour lire les fichiers privés. Une configuration non-root avec permissions adaptées est une piste d'amélioration.
- Les quotas Redis peuvent être affectés par une panne ou une éviction du cache ; l'authentification, les sessions, la réinitialisation de mot de passe et les secrets nécessitent une revue avant exposition publique.
- Le compte PostgreSQL initialisé via `POSTGRES_USER` doit être séparé d'un compte applicatif de moindre privilège pour un durcissement ultérieur.
- Le réseau backend interne devra disposer d'un chemin de sortie contrôlé pour les intégrations SaaS des workers et du collecteur (Datadog et Sentry).
- Les tests locaux ne fournissent pas encore de SLO, de mesure de latence, de débit garanti ou de RPO/RTO validé.

### Prochaines étapes

| Phase | État | Périmètre |
| --- | --- | --- |
| Application et données | Réalisée | API, dashboard, import, transactions, déduplication |
| Jobs asynchrones et SFTP | Réalisée | Sidekiq, collecte, reprise, archivage et rejet |
| DevSecOps applicatif | Socle réalisé | Sessions, RBAC, tokens, rate limiting, isolation SFTP |
| Docker et production locale | Réalisée | Images distinctes, Compose, réseaux, TLS, migrations |
| CI et livraison d'images | Réalisée | GitHub Actions, Trivy, GHCR sur main |
| Infrastructure as Code | À venir | VM Debian / VPS, Ansible, Docker, firewall, secrets, provisionnement SFTP idempotent |
| Déploiement distant | À venir | Déploiement d'une version validée, contrôle des migrations, procédure de rollback |
| Observabilité | À venir | Datadog Agent/APM, métriques métier, logs et alertes ; Sentry pour les erreurs applicatives |
| Résilience | À venir | Backup/restauration PostgreSQL, incidents contrôlés, tests de charge, runbooks |
| Évolutions optionnelles | Ultérieurement | Images multiarchitecture, Terraform selon besoin, Kubernetes/K3s si pertinent |

### Architecture cible — non encore déployée

```mermaid
flowchart LR
    Git[GitHub Actions] -->|Images validées| GHCR[(GHCR)]
    Ops[Ansible — poste de contrôle] -.->|SSH / provisionnement| VPS
    GHCR -.->|Pull par version| VPS
    subgraph VPS[Serveur Debian — cible future]
        Stack[Docker Compose HealthBridge]
        Agent[Datadog Agent]
        Backup[Sauvegardes planifiées]
        Stack -.->|Métriques et traces| Agent
        Stack -.->|Export PostgreSQL| Backup
    end
    Agent -.-> DD[Datadog]
    Stack -.->|Exceptions filtrées| Sentry[Sentry]
    Backup -.-> Storage[(Stockage externe)]
```

L'objectif de la prochaine phase est de reproduire la configuration sur un serveur Debian vierge avec des playbooks idempotents. L'observabilité sera activée en production et permettra de mesurer la latence HTTP, le débit d'ingestion, l'âge des jobs en attente, les erreurs, les ressources et les effets des incidents. Les données synthétiques et les secrets ne devront pas être remontés inutilement dans les outils de monitoring.

## Références techniques

- [Ruby on Rails Guides](https://guides.rubyonrails.org/)
- [Sidekiq](https://github.com/sidekiq/sidekiq/wiki)
- [Docker Compose](https://docs.docker.com/compose/)
- [Caddy](https://caddyserver.com/docs/)
- [GitHub Actions](https://docs.github.com/actions)
- [Trivy](https://trivy.dev/)

---

**HealthBridge** — projet personnel d'ingénierie logicielle et d'infrastructure. Les choix sont documentés pour privilégier la reproductibilité, la sécurité, l'intégrité des données et la compréhension des compromis opérationnels.
