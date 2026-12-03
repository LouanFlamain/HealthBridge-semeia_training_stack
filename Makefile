
.DEFAULT_GOAL := help

COMPOSE := docker compose
RAILS := $(COMPOSE) exec web bin/rails

SERVICE ?=
TEST ?=
ARGS ?=

SFTP_HOST ?= 127.0.0.1
SFTP_PORT ?= 2222
SFTP_USER ?= hospital_001
SFTP_KEY ?= $(HOME)/.ssh/healthbridge_$(SFTP_USER)

.PHONY: help setup build rebuild up stop down restart \
        ps logs shell config stats \
        console routes rails bundle test lint lint-fix security check \
        db-prepare db-migrate db-rollback db-status db-seed db-console \
        redis-cli redis-info queues workers-restart \
        sftp-connect sftp-files sftp-collect reconcile

# ==========================================
# Help
# ==========================================

help: ## Display available commands
	@printf "\nHealthBridge - Available commands\n\n"
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  %-22s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf "\n"

# ==========================================
# Docker
# ==========================================

setup: ## Build and initialize the application
	$(COMPOSE) config --quiet
	$(COMPOSE) build web sftp
	$(COMPOSE) up -d db redis sftp
	$(COMPOSE) run --rm web bin/rails db:prepare
	$(COMPOSE) up -d --no-build

build: ## Build Docker images
	$(COMPOSE) build web sftp

rebuild: ## Rebuild images and recreate application containers
	$(COMPOSE) build web sftp
	$(COMPOSE) up -d --no-build --force-recreate web worker collector sftp

up: ## Start all containers
	$(COMPOSE) up -d --no-build

stop: ## Stop containers
	$(COMPOSE) stop

down: ## Remove containers without deleting volumes
	$(COMPOSE) down

restart: ## Restart containers
	$(COMPOSE) restart $(SERVICE)

ps: ## Display container status
	$(COMPOSE) ps -a

logs: ## Follow container logs
	$(COMPOSE) logs -f --tail=100 $(SERVICE)

shell: ## Open a shell inside a container
	$(COMPOSE) exec $(or $(SERVICE),web) sh

config: ## Validate Docker Compose configuration
	$(COMPOSE) config --quiet

stats: ## Display container resource usage
	docker stats $$($(COMPOSE) ps -q)

# ==========================================
# Rails
# ==========================================

console: ## Open Rails console
	$(RAILS) console

routes: ## Display Rails routes
	$(RAILS) routes

rails: ## Execute a custom Rails command
	$(RAILS) $(ARGS)

bundle: ## Rebuild the image with updated dependencies
	$(COMPOSE) build web
	$(COMPOSE) up -d --no-build --force-recreate web worker collector

test: ## Run Rails tests
	$(RAILS) test $(TEST)

lint: ## Run RuboCop
	$(COMPOSE) exec web bin/rubocop

lint-fix: ## Automatically fix safe RuboCop offenses
	$(COMPOSE) exec web bin/rubocop -a

security: ## Run application security checks
	$(COMPOSE) exec web bundle exec brakeman -q
	$(COMPOSE) exec web bundle exec bundler-audit check --update

check: ## Run tests, lint and security checks
	$(MAKE) test
	$(MAKE) lint
	$(MAKE) security

# ==========================================
# PostgreSQL
# ==========================================

db-prepare: ## Prepare the database
	$(COMPOSE) run --rm web bin/rails db:prepare

db-migrate: ## Run database migrations for development and test
	$(RAILS) db:migrate
	RAILS_ENV=test $(RAILS) db:migrate

db-rollback: ## Roll back the last migration
	$(RAILS) db:rollback

db-status: ## Display database migration status
	$(RAILS) db:migrate:status

db-seed: ## Seed the database
	$(RAILS) db:seed

db-console: ## Open PostgreSQL console
	$(RAILS) dbconsole

# ==========================================
# Redis and Sidekiq
# ==========================================

redis-cli: ## Open Redis CLI
	$(COMPOSE) exec redis redis-cli

redis-info: ## Display Redis information
	$(COMPOSE) exec redis redis-cli INFO

queues: ## Display Sidekiq queue sizes
	@printf "Imports: "
	@$(COMPOSE) exec -T redis redis-cli LLEN queue:imports
	@printf "Default: "
	@$(COMPOSE) exec -T redis redis-cli LLEN queue:default
	@printf "SFTP: "
	@$(COMPOSE) exec -T redis redis-cli LLEN queue:sftp
	@printf "Retry: "
	@$(COMPOSE) exec -T redis redis-cli ZCARD retry
	@printf "Dead: "
	@$(COMPOSE) exec -T redis redis-cli ZCARD dead

workers-restart: ## Restart Sidekiq workers
	$(COMPOSE) restart worker collector

reconcile: ## Enqueue import reconciliation
	$(RAILS) runner 'ReconcilePendingImportsJob.perform_later'

# ==========================================
# SFTP
# ==========================================

sftp-connect: ## Connect to the SFTP server
	sftp -P $(SFTP_PORT) \
		-o IdentitiesOnly=yes \
		-i "$(SFTP_KEY)" \
		$(SFTP_USER)@$(SFTP_HOST)

sftp-files: ## List files stored on the SFTP server
	$(COMPOSE) exec collector find /srv/sftp -type f

sftp-collect: ## Enqueue SFTP file collection
	$(RAILS) runner 'CollectSftpFilesJob.perform_later'

# ==========================================
# Healthchecks
# ==========================================

.PHONY: health health-live health-ready

health: ## Check application health
	$(MAKE) health-live
	$(MAKE) health-ready

health-live: ## Check application liveness
	curl -fsS --max-time 10 http://localhost:3000/health/live
	@printf "\n"

health-ready: ## Check application readiness
	curl -fsS --max-time 10 http://localhost:3000/health/ready
	@printf "\n"