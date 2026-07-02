#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/migrate.sh
# Migra dados do Orthanc atual (produção) para este novo ambiente
#
# Pré-requisitos:
#   - ORTHANC_SOURCE_URL: URL do Orthanc de origem
#   - ORTHANC_SOURCE_USER / ORTHANC_SOURCE_PASS: credenciais de origem
#
# Uso: bash scripts/migrate.sh [--dry-run]
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"
[ -f ".env" ] && source .env

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; BOLD='\033[1m'; NC='\033[0m'
ok()    { echo -e "${GREEN}  ✔${NC} $*"; }
warn()  { echo -e "${YELLOW}  ⚠${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

DRY_RUN=false
for ARG in "$@"; do [[ "$ARG" == "--dry-run" ]] && DRY_RUN=true; done

SOURCE_URL="${ORTHANC_SOURCE_URL:-}"
SOURCE_USER="${ORTHANC_SOURCE_USER:-}"
SOURCE_PASS="${ORTHANC_SOURCE_PASS:-}"

[ -z "$SOURCE_URL" ]  && error "ORTHANC_SOURCE_URL não configurado no .env"
[ -z "$SOURCE_USER" ] && error "ORTHANC_SOURCE_USER não configurado no .env"
[ -z "$SOURCE_PASS" ] && error "ORTHANC_SOURCE_PASS não configurado no .env"

DEST_URL="http://localhost:${ORTHANC_HTTP_PORT:-8042}"
DEST_AUTH="${ORTHANC_USERNAME}:${ORTHANC_PASSWORD}"

echo -e "\n${BOLD}VOXEL PACS — Migração Orthanc${NC}"
echo "  Origem:  ${SOURCE_URL}"
echo "  Destino: ${DEST_URL}"
$DRY_RUN && warn "MODO DRY-RUN — nenhum dado será transferido"

# Listar estudos na origem
echo "Listando estudos na origem..."
STUDIES=$(curl -sf -u "${SOURCE_USER}:${SOURCE_PASS}" "${SOURCE_URL}/studies" || error "Não foi possível conectar à origem")
COUNT=$(echo "$STUDIES" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo "0")
echo "  Estudos encontrados: ${COUNT}"

if $DRY_RUN; then
    ok "Dry-run concluído — ${COUNT} estudos seriam migrados"
    exit 0
fi

# Migrar via DICOM C-STORE (peer-to-peer)
warn "Migração real requer configuração de modalidade DICOM."
warn "Adicione o destino como modalidade no Orthanc de origem e use:"
warn "  POST ${SOURCE_URL}/modalities/{destino}/store"
warn "  Body: { \"Resources\": [\"<study-id>\"] }"
echo ""
echo "Alternativamente, configure no .env:"
echo "  ORTHANC_SOURCE_URL, ORTHANC_SOURCE_USER, ORTHANC_SOURCE_PASS"
echo "e execute este script novamente."
