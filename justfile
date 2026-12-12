# MQTT Reflector - Just task runner
# A task automation file for common development, deployment, and maintenance operations.
# 
# Just is a handy way to save and run project-specific commands.
# Install: https://github.com/casey/just
# 
# Usage:
#   just              - Show all available tasks
#   just <task>       - Run a specific task
#   just -l           - List all tasks with descriptions
#   just --show <task> - Show the commands for a specific task

set dotenv-load := true
set shell := ["bash", "-c"]

# Get current working directory
_pwd := `pwd`

# Default recipe (shows help)
default:
    @just --list

# ============================================================================
# Docker Compose Operations
# ============================================================================

# Start services with Docker Compose
up:
    docker compose -f ./docker/docker-compose.yml up

# Start services with rebuild
up-build:
    docker compose -f ./docker/docker-compose.yml up --build

# Stop and remove all containers
down:
    docker compose -f ./docker/docker-compose.yml down

# Restart the app container
reapp:
    docker restart app

# Remove all Docker volumes and containers
remove-volumes:
    docker rm -f $(docker ps -a -q)
    docker volume rm $(docker volume ls -q)

# ============================================================================
# Environment & Secrets Management
# ============================================================================

# Decrypt environment file with sops
dec_env:
    sops -d workspace.env > workspace.decrypted.env

# Encrypt environment file with sops
enc_env:
    sops -e workspace.decrypted.env > workspace.env

# Encrypt a specific file (usage: just encrypt path/to/file.yml)
encrypt file:
    @encrypted_file=$(echo {{file}} | sed 's/\.yml/.enc.yml/g' | sed 's/\.yaml/.enc.yaml/g')
    @echo "Encrypting {{file}} to $encrypted_file"
    sops --encrypt --encrypted-suffix='secretTemplates' {{file}} > "$encrypted_file"

# Decrypt a specific file (usage: just decrypt path/to/file.enc.yml)
decrypt file:
    @decrypted_file=$(echo {{file}} | sed 's/\.enc.yml/.yml/g' | sed 's/\.enc.yaml/.yaml/g')
    @echo "Decrypting {{file}} to $decrypted_file"
    sops --decrypt --unencrypted-suffix='secretTemplates' {{file}} > "$decrypted_file"

# Apply all Kubernetes secrets (secrets.yml/secret.yml)
apply_secrets:
    for file in $(find . \( -name "secret.yml" -o -name "secrets.yml" -o -name "secret.yaml" -o -name "secrets.yaml" \) -print); do kubectl apply -f $$file; done

# Encrypt all secret files
encrypt_secrets:
    for file in $(find . \( -name "secret.yml" -o -name "secrets.yml" -o -name "secret.yaml" -o -name "secrets.yaml" \) -print); do just encrypt "$file"; done

# Decrypt all encrypted secret files
decrypt_secrets:
    for file in $(find . \( -name "secret.enc.yml" -o -name "secrets.enc.yml" -o -name "secret.enc.yaml" -o -name "secrets.enc.yaml" \) -print); do just decrypt "$file"; done

# ============================================================================
# Code Quality & Formatting
# ============================================================================

# Format code with Prettier (write)
prettier:
    prettier --write ./*.{js,json,md,yml,yaml,css,scss,html,ts,tsx,jsx,sh}

# Check code formatting with Prettier (dry-run)
lint:
    prettier --check ./*.{js,json,md,yml,yaml,css,scss,html,ts,tsx,jsx,sh}

# Lint YAML files
yaml:
    find . -type f -name '*.yml' -exec yamllint {} \;
    find . -type f -name '*.yaml' -exec yamllint {} \;

# ============================================================================
# Helm Operations
# ============================================================================

# Lint Helm charts
lint_helm:
    helm lint helm/*

# Render Helm templates to file
helm_render:
    @mkdir -p helm/rendered
    helm template helm/mqtt-reflector | tee helm/rendered/mqtt-reflector.yaml

# ============================================================================
# Python Dependency Management
# ============================================================================

# Generate frozen Python dependencies for gateway service
freeze-gateway:
    docker run --rm -v {{_pwd}}/src/gateway:/app -w /app repo.kk.int/infra-images/python-base:latest /bin/sh -c "pip3 install -r /app/requirements.txt && pip3 freeze > /app/requirements.txt"

# Generate frozen Python dependencies for MQTT reflector service
freeze-reflector:
    docker run --rm -v {{_pwd}}/src/mqtt-reflector:/app -w /app repo.kk.int/infra-images/python-base:latest /bin/sh -c "pip3 install -r /app/requirements.txt && pip3 freeze > /app/requirements.txt"

# ============================================================================
# Utilities
# ============================================================================

# Generate MQTT password (for Mosquitto)
create-mqtt-password:
    docker run eclipse-mosquitto sh -c 'touch tmp/tmp && mosquitto_passwd -b /tmp/tmp mqtt mqtt > /dev/null 2>&1 && cat /tmp/tmp'
