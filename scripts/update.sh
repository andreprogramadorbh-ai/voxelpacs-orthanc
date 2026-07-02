#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/update.sh
# Atualiza o Orthanc: pull → backup → rebuild → healthcheck
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"
[ -f ".env" ] && source .env

GREEN='\033[0;32m'; RED='\033[0;31m'; BOLD='\033[1m'; NC='\033[0m'
ok() { echo -e "${GREEN}  ✔${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

if docker compose version &>/dev/null 2>&1; then COMPOSE="docker compose"
elif command -v docker-compose &>/dev/null; then COMPOSE="docker-compose"
else error "Docker Compose não encontrado"; fi

echo -e "\n${BOLD}VOXEL PACS — Atualização do Orthanc${NC}"

# 1. Pull do repositório
echo "1. Atualizando código..."
git pull origin main
ok "Código atualizado"

# 2. Backup antes de atualizar
echo "2. Executando backup preventivo..."
bash scripts/backup.sh --configs
ok "Backup realizado"

# 3. Rebuild e restart
echo "3. Reconstruindo e reiniciando container..."
cd docker
$COMPOSE pull 2>/dev/null || true
$COMPOSE build
$COMPOSE up -d --remove-orphans
cd "$PROJECT_DIR"
ok "Container reiniciado"

# 4. Aguardar
echo "4. Aguardando Orthanc..."
sleep 30

# 5. Healthcheck
echo "5. Executando healthcheck..."
bash scripts/healthcheck.sh
ok "Atualização concluída com sucesso"
