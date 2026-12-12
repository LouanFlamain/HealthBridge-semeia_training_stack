# HealthBridge

**Plateforme d’ingestion de données de santé fictives — Backend, infrastructure cloud & DevSecOps**

![Ruby](https://img.shields.io/badge/Ruby-3.4-CC342D?logo=ruby&logoColor=white)
![Rails](https://img.shields.io/badge/Rails-8.1-D30001?logo=rubyonrails&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18-4169E1?logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-8-DC382D?logo=redis&logoColor=white)
![Sidekiq](https://img.shields.io/badge/Sidekiq-8-B1003E)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Ansible](https://img.shields.io/badge/Ansible-IaC-EE0000?logo=ansible&logoColor=white)
![Debian](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)
![CI](https://github.com/louanflamain/seimeia-training-stack/actions/workflows/ci.yml/badge.svg?branch=main)

HealthBridge simule une plateforme recevant des fichiers JSON de plusieurs établissements de santé, via HTTP ou SFTP. Elle valide les documents, les déduplique et traite leurs mesures de manière asynchrone, puis expose les résultats dans une interface d'administration et une API REST.

Ce projet personnel vise à démontrer la capacité à concevoir une application backend **et à maîtriser son cycle de vie opérationnel**, depuis l'intégrité des données jusqu'à la publication de ses images Docker et au provisionnement automatisé d'un serveur Linux avec Ansible.

> **État du projet :** application, stack Docker, pipeline GHCR et provisionnement Ansible opérationnels. Le déploiement de la stack de production sur une VM Debian 13 ARM64 (UTM) a été réalisé et son endpoint HTTPS de santé validé. Le conteneur SFTP dynamique a été testé en local ; la recette complète du provisionnement des établissements par Ansible reste à finaliser. Datadog, Sentry, les sauvegardes et le déploiement automatisé sur VPS restent à venir.
>
> **Périmètre :** démonstrateur indépendant, utilisant exclusivement des données synthétiques. Aucun patient réel, aucune revendication de certification HDS ou de conformité réglementaire. Ce projet ne représente pas l'infrastructure d'une entreprise existante.

**Lecture rapide pour comprendre le projet :** [architecture](#architecture) · [choix de sécurité et de fiabilité](#sécurité-et-fiabilité) · [pipeline CI/CD](#cicd-et-registre-dimages) · [infrastructure Ansible](#infrastructure-as-code-avec-ansible) · [prochaines étapes](#limites-et-roadmap).

## Sommaire

- [Vue d'ensemble](#vue-densemble)
- [Architecture](#architecture)
- [Pipeline d'ingestion](#pipeline-dingestion)
- [Modèle de données](#modèle-de-données)
- [Sécurité et fiabilité](#sécurité-et-fiabilité)
- [Démarrage en développement](#démarrage-en-développement)
- [Exécution en production locale](#exécution-en-production-locale)
- [Infrastructure as Code avec Ansible](#infrastructure-as-code-avec-ansible)
- [Provisionnement dynamique SFTP](#provisionnement-dynamique-sftp)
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
| Infrastructure as Code | Ansible : rôles réutilisables, durcissement Debian, installation Docker, secrets chiffrés et déploiement de releases identifiées par SHA Git |
| Exploitation | Provisionnement SFTP piloté par inventaire, identités Unix stables, synchronisation Rails/PostgreSQL et recréation conditionnelle des conteneurs (recette Ansible à finaliser) |

### Fonctionnalités

- Gestion des établissements : création, modification, consultation et désactivation.
- Import de documents JSON depuis l'interface Web, l'API REST ou le serveur SFTP.
- Contrôle de l'établissement émetteur, de la taille et du contenu des documents.
- Déduplication SHA-256 par établissement et traitement idempotent des imports.
- Historique, filtres, détail des mesures, statistiques et relance manuelle des imports.
- Collecte SFTP périodique, archivage des fichiers traités et mise à l'écart des fichiers rejetés.
- Tableau de bord applicatif et interface Sidekiq réservée aux administrateurs.
- Endpoints de santé distincts pour le processus applicatif et ses dépendances.
- Déploiement automatisé sur Debian via SSH et Ansible Vault ; configuration SFTP découplée de la construction des images.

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
| Infrastructure as Code | Ansible, Ansible Vault, Jinja2, collections `community.general` et `community.docker` |
| Système et sécurité hôte | Debian 13, systemd, OpenSSH, UFW, Fail2ban |
| À venir | Datadog, Sentry, sauvegarde et restauration, CI multiarchitecture |

## Architecture

### Infrastructure de production (Docker Compose)

```mermaid
flowchart LR
    Browser[Administrateur / utilisateur Web]
    ApiClient[Client API]
    Hospital[Établissement de santé fictif]
    subgraph HOST[Hôte Docker — poste local ou VM Debian]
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

Les volumes et réseaux sont séparés par projet Compose (`healthbridge-prod` en production). Ne pas réutiliser les bases de développement pour les tests de production. Sur la VM Debian, le même fichier `compose.production.yml` est piloté par Ansible, avec un fichier d’environnement protégé et des images construites nativement sur le serveur. Seuls les ports HTTP(S) et SFTP sont publiés sur l’adresse réseau configurée.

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
| Secrets dans les images | Injection des variables au runtime, exclusions Git/Docker ; Ansible Vault et fichier d’environnement hors contexte de build sur Debian |
| Configuration manuelle divergente entre serveurs | Rôles Ansible, inventaires par environnement, tâches déclaratives et configuration versionnée |
| Accès SSH au serveur | Connexion par clé, utilisateur non-root et élévation sudo, durcissement OpenSSH, UFW et Fail2ban |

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
- Comptes créés au démarrage du conteneur à partir de `accounts.conf` ; UID distincts et stables (`hospital_001:2001`, `hospital_002:2002` par défaut), chroot détenu par root et `incoming` privé.
- Clés hôte persistantes dans un volume ; clés publiques clients fournies hors image via montage en lecture seule.
- Collecte locale sur `/srv/sftp`, sans connexion SSH du collecteur ; verrou par établissement, déplacement vers une zone de traitement et contrôle des fichiers non réguliers / liens symboliques.
- Le collecteur fonctionne actuellement en root avec `DAC_OVERRIDE` pour lire les fichiers déposés en mode privé, avec `cap_drop: ALL`, `read_only: true` et `no-new-privileges`. Ce privilège résiduel est un compromis explicite à réduire ultérieurement.

Créer ou désactiver un établissement depuis Rails ne crée ni ne révoque automatiquement son compte SSH. Pour les établissements gérés par Ansible, effectuer les changements dans l’inventaire SFTP : le playbook synchronise leur statut métier, leur accès SSH et la liste du collector. Le conteneur dynamique a été validé en développement ; le cycle de provisionnement Ansible complet est à recetter.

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

Si les clés existent déjà, les réutiliser plutôt que les écraser. Les fichiers privés restent dans `~/.ssh/`. Copier **uniquement les clés publiques**, nommées selon le compte SFTP :

```bash
cp ~/.ssh/healthbridge_hospital_001.pub docker/sftp/keys/hospital_001.pub
cp ~/.ssh/healthbridge_hospital_002.pub docker/sftp/keys/hospital_002.pub
```

Vérifier que `docker/sftp/accounts.conf` est un fichier contenant les identités locales par défaut :

```text
hospital_001:2001
hospital_002:2002
```

Compose monte les clés sous `/run/sftp-keys` et le fichier de comptes sous `/run/sftp-accounts`, en lecture seule. Les chemins peuvent être surchargés par `SFTP_KEYS_DIR` et `SFTP_ACCOUNTS_FILE`. La variable `SFTP_USERNAMES` du collector doit correspondre aux comptes actifs (valeur par défaut : `hospital_001,hospital_002`). Ne jamais copier les clés privées dans le contexte Docker.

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

## Infrastructure as Code avec Ansible

### Déploiement actuel : VM Debian 13

Le provisionnement est réalisé depuis un poste de contrôle macOS (Apple Silicon) vers une VM Debian ARM64 hébergée dans UTM. Ansible communique via SSH et utilise `sudo` pour les tâches privilégiées ; aucun agent Ansible n’est installé sur le serveur. Les rôles système ne dépendent pas de l’architecture du poste de contrôle.

```mermaid
flowchart LR
    subgraph CTRL[Poste de contrôle macOS]
        Git[Git HEAD]
        Inv[Inventaire YAML]
        Vault[(Vault chiffré)]
        A[Ansible]
        Git --> A
        Inv --> A
        Vault --> A
    end
    A -->|SSH par clé et sudo| Setup
    subgraph VM[VM Debian 13 - ARM64]
        Setup[site.yml : système et Docker]
        Release[Release par SHA Git]
        Env[Fichier env protégé]
        Build[Build natif Rails et SFTP]
        Compose[Docker Compose production]
        Volumes[(Volumes persistants)]
        Setup --> Compose
        Release --> Build --> Compose
        Env --> Compose
        Compose --> Volumes
    end
    A -->|git archive| Release
    A -->|Template Jinja2 via SSH| Env
    Client[Client HTTPS] --> Compose
```

### Rôles et responsabilités

| Rôle | Responsabilité | État |
| --- | --- | --- |
| `common` | Packages système, cache APT, fuseau horaire | Opérationnel |
| `security` | SSH par clé uniquement, accès root SSH interdit, UFW, Fail2ban, handlers de rechargement | Opérationnel |
| `docker` | Dépôt APT officiel, clé GPG, détection de l’architecture via `dpkg`, Engine, Compose, Buildx, services systemd | Opérationnel |
| `healthbridge` | Chargement Vault, export Git, configuration, build, migrations et démarrage Compose | Déploiement validé sur VM |
| `sftp` | Validation des identités, génération des comptes et clés, synchronisation Rails, application ciblée | Recette complète à finaliser |

Le découpage distingue le provisionnement du système (`site.yml`) des mises à jour applicatives (`deploy.yml`) et des opérations SFTP (`provision-sftp.yml`). Les variables d’environnement et d’inventaire remplacent les valeurs spécifiques à une machine ; les templates Jinja2 et handlers évitent les modifications et rechargements inutiles.

### 1. Prérequis et connexion

Préparer une VM Debian 13 (par exemple 4 vCPU, 6 Gio de RAM, 40 Gio de disque), avec réseau joignable depuis le poste de contrôle. Sur Debian, lors du bootstrap initial en root :

```bash
apt update
apt install -y sudo openssh-server python3
usermod -aG sudo deploy  # remplacer deploy par un utilisateur existant
systemctl enable --now ssh
```

Se reconnecter avec cet utilisateur pour prendre en compte le groupe `sudo`. Depuis macOS :

```bash
brew install ansible
ssh-keygen -t ed25519 -f ~/.ssh/healthbridge_deploy -C healthbridge-deploy
ssh-copy-id -i ~/.ssh/healthbridge_deploy.pub deploy@192.168.1.100
ssh -o IdentitiesOnly=yes -i ~/.ssh/healthbridge_deploy deploy@192.168.1.100
```

L’adresse et l’utilisateur sont des exemples. Vérifier l’empreinte de la clé hôte via la console Debian avant d’accepter la première connexion (`sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`). Réutiliser les clés déjà créées plutôt que les écraser. Garder un accès console pendant le durcissement SSH.

### 2. Inventaire et provisionnement du serveur

Adapter `ansible/inventories/local/hosts.yml` :

```yaml
all:
  children:
    healthbridge:
      hosts:
        healthbridge-local:
          ansible_host: 192.168.1.100
          ansible_user: deploy
          ansible_ssh_private_key_file: ~/.ssh/healthbridge_deploy
          ansible_python_interpreter: /usr/bin/python3
```

Le fichier `ansible/inventories/local/group_vars/healthbridge.yml` permet d’accéder à la stack depuis le réseau local de la VM :

```yaml
healthbridge_app_host: "{{ ansible_host }}"
healthbridge_public_bind_ip: "{{ ansible_host }}"
```

Ne pas exposer cette configuration directement sur Internet. Les ports Docker publiés peuvent contourner les règles UFW classiques ; un filtrage adapté aux flux Docker est nécessaire avant une mise en ligne publique.

Depuis le dossier `ansible/` :

```bash
ansible-galaxy collection install -r requirements.yml
ansible-inventory --graph
ansible healthbridge -m ansible.builtin.ping
ansible healthbridge -b -K -m ansible.builtin.command -a whoami
ansible-playbook playbooks/site.yml --syntax-check
ansible-playbook playbooks/site.yml -K
```

Le ping doit retourner `pong`, et la commande privilégiée `root`. Le playbook `site.yml` installe et configure le système et Docker ; un rôle peut être ciblé avec `--tags common`, `--tags security` ou `--tags docker`. Vérifier ensuite une nouvelle connexion SSH, `sudo ufw status verbose`, `sudo fail2ban-client status sshd` et `sudo docker run --rm hello-world`. Ne pas ajouter l’utilisateur au groupe `docker` par défaut : l’accès au daemon équivaut pratiquement à des privilèges root.

### 3. Gestion des secrets avec Ansible Vault

Les secrets sont distincts pour chaque environnement. Le fichier `inventories/local/vault.yml` est exclu de Git, y compris sous forme chiffrée ; seuls les modèles `vault.yml.example` sont destinés au dépôt public.

```bash
# Depuis ansible/
openssl rand -hex 32  # nouveau mot de passe PostgreSQL
openssl rand -hex 64  # nouveau SECRET_KEY_BASE
EDITOR=nano ansible-vault create inventories/local/vault.yml
```

Structure attendue du contenu avant chiffrement (exemple, sans valeurs réelles) :

```yaml
vault_db_password: "<mot-de-passe-postgresql>"
vault_rails_secret_key_base: "<clé-rails>"
vault_datadog_api_key: ""
vault_sentry_dsn: ""
vault_ghcr_username: ""
vault_ghcr_token: ""
```

Les champs d’observabilité et GHCR sont préparés pour les évolutions futures. Pour une base déjà initialisée, conserver les identifiants existants ; les modifier dans Vault ne change pas automatiquement le mot de passe PostgreSQL.

```bash
ansible-playbook playbooks/verify-vault.yml -J
# Modifier ultérieurement un secret :
ansible-vault edit inventories/local/vault.yml
```

`-J` demande le mot de passe Vault ; `-K` celui de sudo. Le rôle charge le Vault avec `include_vars`, valide les secrets et génère `.env.production` via Jinja2. Les tâches sensibles utilisent `no_log: true` et le rendu du fichier désactive l’affichage du diff.

Vault protège le fichier chiffré au repos ; il ne chiffre pas les variables d’environnement des conteneurs et ne réalise pas de rotation automatique. Le fichier déployé reste lisible par root et par les processus privilégiés. Ne pas publier les sorties de `docker inspect` ou `docker compose config` contenant les valeurs des variables sensibles.

### 4. Déployer une version applicative

Avant le déploiement, préparer les clés SFTP publiques comme indiqué dans la section développement, et l’inventaire SFTP décrit ci-dessous si le rôle dynamique est intégré. S’assurer que les modifications applicatives sont commitées : `git archive HEAD` n’inclut pas les changements non commités. Vérifier qu’aucun secret n’est suivi par Git.

```bash
# Depuis ansible/
ansible-playbook playbooks/deploy.yml --syntax-check
ansible-playbook playbooks/deploy.yml -K -J
```

Le rôle `healthbridge` identifie le SHA Git, exporte les fichiers versionnés et transfère la release sur Debian. Il génère la configuration d’environnement, construit les images Rails et SFTP nativement si elles ne sont pas déjà présentes et démarre les services avec `community.docker.docker_compose_v2`. Le service `migrate` doit réussir avant le démarrage des services Rails ; les healthchecks sont attendus avant la mise à jour du lien `current`.

```text
/opt/healthbridge/
├── releases/
│   └── <commit-sha>/          # Code exporté, Compose, Dockerfiles
├── shared/                   # root, 0700
│   ├── .env.production       # root, 0600, hors contexte Docker
│   └── sftp/                 # Configuration du rôle SFTP dynamique
│       ├── accounts.conf
│       ├── identities.yml
│       └── keys/             # Clés publiques uniquement
└── current -> releases/<commit-sha>/
```

Le nom de projet Compose reste `healthbridge-prod` afin de conserver les volumes entre les releases. Le marqueur `.release-ready` évite de retransférer le même commit. Le build local permet de déployer sur ARM64 sans modifier la CI actuelle AMD64 ; le pull des images GHCR multiarchitectures sera intégré lors du déploiement VPS. Cette release construite sur la VM n’est pas l’artifact scanné et publié par la CI : il s’agit d’un chemin de déploiement distinct, réservé à la démonstration locale.

### 5. Vérifier le déploiement et HTTPS

Sur Debian :

```bash
sudo docker ps -a
sudo docker logs --tail 50 healthbridge-prod-caddy-1
sudo docker exec healthbridge-prod-web-1 curl -fsS http://127.0.0.1:8080/health/ready
```

Le conteneur `web` doit être healthy et `migrate` terminé avec le code 0. Le premier déploiement sur la VM a confirmé ces états ainsi que l’accès HTTPS à `/health/live` après correction du Caddyfile.

Lors d’un accès HTTPS par IP, le client ne fournit généralement pas de SNI. `default_sni {$APP_HOST}` permet à Caddy de sélectionner le certificat correspondant à l’adresse de la VM plutôt qu’à l’adresse interne du conteneur. Le certificat est émis par l’autorité locale de Caddy ; pour le vérifier côté client, récupérer uniquement son certificat public :

```bash
# Sur Debian
sudo docker cp healthbridge-prod-caddy-1:/data/caddy/pki/authorities/local/root.crt /tmp/healthbridge-root.crt
sudo chmod 644 /tmp/healthbridge-root.crt
sha256sum /tmp/healthbridge-root.crt
```

```bash
# Depuis macOS (adapter l’adresse et l’utilisateur)
scp deploy@192.168.1.100:/tmp/healthbridge-root.crt /tmp/healthbridge-vm-root.crt
shasum -a 256 /tmp/healthbridge-vm-root.crt
curl --cacert /tmp/healthbridge-vm-root.crt https://192.168.1.100/health/live
```

Comparer les empreintes via un canal de confiance avant d’utiliser ce certificat. Le résultat attendu est `{"status":"alive"}`. Pour le navigateur, approuver cette CA locale uniquement si nécessaire, après vérification ; ne jamais exporter sa clé privée. Un domaine public utilisera une autorité de certification publique.

Rejouer les playbooks sans modification pour contrôler l’idempotence : pas de retransfert ni de reconstruction pour un commit déjà déployé. Certains changements liés aux migrations ou à Compose peuvent subsister ; ne pas assimiler l’idempotence recherchée à une garantie de `changed=0` pour toute exécution. Les rollbacks et la rétention des anciennes releases restent à implémenter.

## Provisionnement dynamique SFTP

L’image SFTP ne contient plus d’utilisateurs d’établissements codés en dur. L’entrypoint valide le fichier `accounts.conf`, crée les comptes Unix, conserve leurs UID et initialise les chroots et autorisations SSH. Cette évolution du conteneur a été testée localement. Le rôle Ansible ci-dessous est prévu pour centraliser l’ensemble du cycle de vie ; sa recette sur Debian (ajout, révocation, réactivation et idempotence) reste à finaliser.

```mermaid
flowchart TD
    Inv[Inventaire sftp.yml] --> Validate[Validation des codes, usernames, UID et clés]
    Identities[(Registre des identités)] --> Validate
    Validate --> Prepare[Préparation Ansible]
    Prepare --> Accounts[accounts.conf et clés publiques]
    Prepare --> List[SFTP_USERNAMES]
    Prepare --> Revision[SHA-256 de configuration]
    Prepare --> Identities
    Inv --> Sync[Script Rails de synchronisation]
    Sync --> PG[(PostgreSQL)]
    Accounts --> SSH[Entrypoint OpenSSH]
    Revision --> Compose[Recréation ciblée Compose]
    List --> Compose
    Compose --> SSH
    Compose --> Collector[Collector Sidekiq]
    SSH --> Files[(Volume SFTP préservé)]
    Files --> Collector
```

### Inventaire des établissements

Exemple de `ansible/inventories/local/sftp.yml` :

```yaml
sftp_facilities:
  - name: "Hôpital de démonstration 1"
    code: HOSP-001
    username: hospital_001
    uid: 2001
    active: true
    public_key_file: hospital_001.pub
  - name: "Hôpital de démonstration 2"
    code: HOSP-002
    username: hospital_002
    uid: 2002
    active: true
    public_key_file: hospital_002.pub
```

Les clés publiques correspondantes sont préparées sur le poste de contrôle dans `docker/sftp/keys/`. Ne jamais réattribuer un UID ou un code métier à un autre établissement. Le registre `identities.yml` conserve les associations déjà provisionnées ; désactiver une entrée plutôt que la supprimer.

| Mécanisme | Rôle |
| --- | --- |
| Validation Ansible | Unicité des codes, usernames et UID ; contrôle du format et des clés des comptes actifs |
| `accounts.conf` | Liste des comptes actifs au format `username:uid`, montée en lecture seule |
| `SFTP_CONFIG_REVISION` | SHA-256 calculé à partir du fichier de comptes et des clés actives pour déclencher une recréation Compose si nécessaire |
| `SFTP_USERNAMES` | Liste des établissements collectés, générée depuis le même inventaire |
| `script/sync_sftp_facilities.rb` | Synchronisation des établissements gérés dans une transaction ActiveRecord, sans exposer PostgreSQL |
| `sftp_data` / `sftp_host_keys` | Conservation des fichiers et de l’identité du serveur entre les recréations |

### Ajouter, désactiver ou réactiver un établissement

Après un déploiement complet de la version intégrant le rôle SFTP, générer la clé d’un établissement de démonstration supplémentaire :

```bash
# Depuis la racine du dépôt
ssh-keygen -t ed25519 -f ~/.ssh/healthbridge_hospital_003 -C hospital_003
cp ~/.ssh/healthbridge_hospital_003.pub docker/sftp/keys/hospital_003.pub
```

Ajouter à `sftp_facilities` une entrée unique (par exemple `HOSP-003`, `hospital_003`, UID `2003`, `active: true`, clé `hospital_003.pub`), en conservant les identités historiques. Puis :

```bash
cd ansible
ansible-playbook playbooks/provision-sftp.yml --syntax-check
ansible-playbook playbooks/provision-sftp.yml -K
```

Le playbook réutilise la configuration protégée de Debian et ne requiert pas le mot de passe Vault. Il cible uniquement SFTP et le collector, sans reconstruire les images. Pour changer les droits, modifier `active` ou la clé publique, puis relancer le playbook. Une modification de la configuration SFTP entraîne une courte interruption des sessions lors de la recréation ; ce n’est pas un mécanisme de révocation instantanée.

### Recette à finaliser

| Vérification | Résultat attendu |
| --- | --- |
| Ajout d’un établissement | Compte Unix avec le bon UID et établissement actif en base |
| Connexion SFTP avec sa clé | Accès à `/incoming` uniquement |
| Dépôt JSON avec son code métier | Collecte puis import traité par Sidekiq |
| Accès à un autre chroot / code incohérent | Refus ou rejet |
| `active: false` | Nouvelle connexion refusée, établissement désactivé ; données préservées |
| `active: true` | Réactivation avec la même identité Unix |
| Rotation de clé | Ancienne clé refusée après application, nouvelle clé acceptée |
| Inventaire inchangé | Pas de recréation inutile ni de nouvelle écriture métier |

La synchronisation Rails est transactionnelle, mais elle ne couvre pas les modifications système et Docker. En cas d’échec intermédiaire, corriger la cause et rejouer le playbook ; éviter les provisionnements et déploiements concurrents. Les identités et les fichiers doivent être intégrés à la future stratégie de sauvegarde.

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
    Registry -.-> Future[Déploiement automatisé sur VPS à venir]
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

Les deux publications sont indépendantes : un incident de registre peut faire réussir un push et échouer l'autre. Avant tout déploiement, vérifier que les deux images correspondant à la version choisie sont disponibles. La publication ne déclenche pas encore de déploiement distant automatique. Le déploiement Ansible sur la VM ARM64 utilise actuellement `git archive` et des builds natifs, indépendamment de GHCR.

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

### Administration de la VM Debian

Depuis Debian, le raccourci suivant permet d’administrer la version actuellement déployée sans ressaisir les chemins :

```bash
hb() {
  local release
  release=$(sudo readlink -f /opt/healthbridge/current) || return
  sudo docker compose --project-name healthbridge-prod \
    --env-file /opt/healthbridge/shared/.env.production \
    -f "$release/compose.production.yml" "$@"
}

hb ps -a
hb logs --tail=100 web worker collector sftp
```

Les commandes `prod` des autres exemples concernent la production locale sur le poste de développement ; utiliser `hb` sur Debian. Ne pas lancer deux déploiements en parallèle.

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
| Ansible ne trouve pas `secrets.yml` | Vérifier le chemin `roles/healthbridge/tasks/`, l’arborescence et `roles_path` ; ne pas dupliquer les imports dans `playbooks/` |
| `Missing accounts configuration` | Vérifier que `accounts.conf` est un fichier et que le bind mount `/run/sftp-accounts` existe |
| Erreur TLS par adresse IP | Vérifier les logs Caddy, `APP_HOST`, `default_sni` et la confiance de la CA locale |

## Structure du dépôt

```text
seimeia-training-stack/
├── ansible/                   # Infrastructure as Code
│   ├── ansible.cfg
│   ├── requirements.yml       # Collections Ansible
│   ├── inventories/           # Local / production, variables et modèles Vault
│   ├── playbooks/             # site, verify-vault, deploy, provision-sftp
│   └── roles/                 # common, security, docker, healthbridge, sftp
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
│   ├── sftp/                 # Dockerfile, sshd_config, entrypoint, accounts.conf
│   └── caddy/Caddyfile
├── script/                   # Synchronisation des établissements SFTP via Rails
├── test/                     # Tests et fixtures
├── .github/workflows/ci.yml  # Tests, scans, build et publication GHCR
├── .env.example
├── .env.production.example
├── compose.yml
├── compose.production.yml
├── Makefile
└── README.md
```

Les fichiers `.env` réels, fichiers `vault.yml`, mots de passe Vault, secrets Rails et clés privées ne doivent pas être versionnés. L'arborescence est volontairement synthétique.

## Limites et roadmap

### Compromis assumés à ce stade

- Le projet utilise un hôte Docker unique. Il ne propose pas encore de haute disponibilité, de réplication ou de bascule automatique. Le répertoire `current` facilite le suivi de version, mais ne constitue pas un rollback applicatif ou de base de données automatique.
- UFW protège les accès à l’hôte ; les ports publiés par Docker nécessitent des règles réseau complémentaires avant une exposition sur Internet. La VM utilise un certificat TLS local ; un domaine public et une politique d’accès réseau restent à configurer.
- La réconciliation est bornée et la déduplication protège le résultat métier ; une garantie exactly-once de bout en bout n'est pas revendiquée.
- Les tokens API et les comptes Web ne disposent pas encore d'une isolation fine par établissement. L'isolation SFTP, elle, est implémentée au niveau des comptes et des contrôles métier.
- Les comptes SFTP sont désormais configurables au démarrage. La désactivation via Rails seule ne révoque pas l’accès SSH ; utiliser l’inventaire Ansible pour les comptes gérés. La synchronisation PostgreSQL et la recréation des conteneurs ne sont pas atomiques : un échec intermédiaire peut nécessiter une nouvelle exécution. La recréation interrompt les sessions SFTP en cours.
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
| Infrastructure as Code | Réalisée sur VM Debian | Ansible, rôles système, Docker, UFW, Fail2ban, Vault |
| Déploiement Ansible | Validé sur VM ARM64 | Export Git, build natif, migrations, démarrage Compose et HTTPS |
| Provisionnement SFTP | En cours de validation | Conteneur dynamique testé ; recette du rôle Ansible, ajout/révocation et idempotence à finaliser |
| Déploiement VPS | À venir | Pull GHCR par version, TLS public, contrôles de santé, procédure de rollback et déploiement continu |
| Observabilité | À venir | Datadog Agent/APM, métriques métier, logs et alertes ; Sentry pour les erreurs applicatives |
| Résilience | À venir | Backup/restauration PostgreSQL, incidents contrôlés, tests de charge, runbooks |
| CI multiarchitecture | Reportée au déploiement VPS | Builds et scans ARM64/AMD64, manifest commun par commit |
| Évolutions optionnelles | Ultérieurement | Terraform selon besoin, Kubernetes/K3s si pertinent |

### Architecture cible — VPS et observabilité (à venir)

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

La prochaine phase consiste à finaliser la recette SFTP et à intégrer l’observabilité sur la stack déjà déployée sur Debian. Le déploiement VPS réutilisera les rôles Ansible existants, avec téléchargement des images GHCR à la place du build sur le serveur. L'observabilité sera activée en production et permettra de mesurer la latence HTTP, le débit d'ingestion, l'âge des jobs en attente, les erreurs, les ressources et les effets des incidents. Les données synthétiques et les secrets ne devront pas être remontés inutilement dans les outils de monitoring.

## Références techniques

- [Ruby on Rails Guides](https://guides.rubyonrails.org/)
- [Sidekiq](https://github.com/sidekiq/sidekiq/wiki)
- [Docker Compose](https://docs.docker.com/compose/)
- [Caddy](https://caddyserver.com/docs/)
- [GitHub Actions](https://docs.github.com/actions)
- [Trivy](https://trivy.dev/)
- [Ansible](https://docs.ansible.com/)
- [Ansible Vault](https://docs.ansible.com/ansible/latest/vault_guide/index.html)
- [Docker Engine sur Debian](https://docs.docker.com/engine/install/debian/)

---

**HealthBridge** — projet personnel d'ingénierie logicielle et d'infrastructure. Les choix sont documentés pour privilégier la reproductibilité, la sécurité, l'intégrité des données et la compréhension des compromis opérationnels.
