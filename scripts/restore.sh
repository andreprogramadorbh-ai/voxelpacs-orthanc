#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/restore.sh
# Restaura backup de configurações e/ou PostgreSQL
# Uso: bash scripts/restore.sh <diretório_do_backup>
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"
[ -f ".env" ] && source .env

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BOLD='\033[1m'; NC='\033[0m'
ok()    { echo -e "${GREEN}  ✔${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

BACKUP_DIR_RESTORE="${1:-}"
[ -z "$BACKUP_DIR_RESTORE" ] && error "Informe o diretório do backup. Uso: bash scripts/restore.sh ./backups/20260101_120000"
[ -d "$BACKUP_DIR_RESTORE" ] || error "Diretório não encontrado: ${BACKUP_DIR_RESTORE}"

echo -e "\n${BOLD}VOXEL PACS — Restore Orthanc${NC}"
echo -e "${YELLOW}ATENÇÃO: Esta operação irá sobrescrever dados atuais.${NC}"
read -rp "Confirmar restore de '${BACKUP_DIR_RESTORE}'? [s/N] " CONFIRM
[[ "$CONFIRM" =~ ^[sS]$ ]] || { echo "Cancelado."; exit 0; }

# Parar container
if docker compose version &>/dev/null 2>&1; then COMPOSE="docker compose"
else COMPOSE="docker-compose"; fi
cd docker && $COMPOSE stop orthanc && cd "$PROJECT_DIR"

# Restaurar configs
CONFIGS_FILE=$(ls "${BACKUP_DIR_RESTORE}"/configs_*.tar.gz 2>/dev/null | head -1)
if [ -n "$CONFIGS_FILE" ]; then
    tar -xzf "$CONFIGS_FILE" -C "$PROJECT_DIR"
    ok "Configurações restauradas"
fi

# Restaurar PostgreSQL
DB_FILE=$(ls "${BACKUP_DIR_RESTORE}"/postgres_*.sql.gz 2>/dev/null | head -1)
if [ -n "$DB_FILE" ]; then
    echo "Restaurando PostgreSQL..."
    zcat "$DB_FILE" | PGPASSWORD="${POSTGRES_PASSWORD}" psql \
        -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" \
        -U "${POSTGRES_USER}" "${POSTGRES_DATABASE}"
    ok "PostgreSQL restaurado"
fi

# Reiniciar container
cd docker && $COMPOSE up -d && cd "$PROJECT_DIR"
sleep 20
bash scripts/healthcheck.sh
ok "Restore concluído"
