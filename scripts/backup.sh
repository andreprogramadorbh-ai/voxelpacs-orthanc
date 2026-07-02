#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/backup.sh
# Backup em 3 partes: configs, PostgreSQL, Storage DICOM
# Uso: bash scripts/backup.sh [--configs] [--db] [--storage] (padrão: tudo)
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"
[ -f ".env" ] && source .env

GREEN='\033[0;32m'; BOLD='\033[1m'; NC='\033[0m'
ok() { echo -e "${GREEN}  ✔${NC} $*"; }

BACKUP_BASE="${BACKUP_DIR:-./backups}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR_NOW="${BACKUP_BASE}/${TIMESTAMP}"
mkdir -p "$BACKUP_DIR_NOW"

DO_CONFIGS=true; DO_DB=true; DO_STORAGE=true
for ARG in "$@"; do
    case $ARG in
        --configs) DO_DB=false; DO_STORAGE=false ;;
        --db)      DO_CONFIGS=false; DO_STORAGE=false ;;
        --storage) DO_CONFIGS=false; DO_DB=false ;;
    esac
done

echo -e "\n${BOLD}VOXEL PACS — Backup Orthanc (${TIMESTAMP})${NC}"

# 1. Configurações
if $DO_CONFIGS; then
    echo "1. Backup de configurações..."
    tar -czf "${BACKUP_DIR_NOW}/configs_${TIMESTAMP}.tar.gz" config/ .env 2>/dev/null || true
    ok "Configs: ${BACKUP_DIR_NOW}/configs_${TIMESTAMP}.tar.gz"
fi

# 2. PostgreSQL
if $DO_DB; then
    echo "2. Backup do PostgreSQL..."
    PGPASSWORD="${POSTGRES_PASSWORD}" pg_dump \
        -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" \
        -U "${POSTGRES_USER}" "${POSTGRES_DATABASE}" \
        | gzip > "${BACKUP_DIR_NOW}/postgres_${TIMESTAMP}.sql.gz"
    ok "PostgreSQL: ${BACKUP_DIR_NOW}/postgres_${TIMESTAMP}.sql.gz"
fi

# 3. Storage DICOM
if $DO_STORAGE; then
    echo "3. Backup do Storage DICOM..."
    STORAGE="${STORAGE_PATH:-./storage}"
    tar -czf "${BACKUP_DIR_NOW}/storage_${TIMESTAMP}.tar.gz" -C "$(dirname "$STORAGE")" "$(basename "$STORAGE")"
    ok "Storage: ${BACKUP_DIR_NOW}/storage_${TIMESTAMP}.tar.gz"
fi

# Remover backups com mais de 30 dias
find "$BACKUP_BASE" -maxdepth 1 -type d -mtime +30 -exec rm -rf {} + 2>/dev/null || true

echo ""
ok "Backup concluído em: ${BACKUP_DIR_NOW}"
