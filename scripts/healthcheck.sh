#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/healthcheck.sh
#
# Valida em cascata:
#   1. Docker daemon
#   2. Container Orthanc (docker ps)
#   3. GET /system
#   4. GET /plugins (valida carregamento de todos os plugins)
#   5. GET /dicom-web/studies
#   6. Statistics
#   7. PostgreSQL
#   8. Storage (disco)
#
# Exit code: 0 = OK | 1 = FALHA
# Uso: bash scripts/healthcheck.sh [--quiet] [--json]
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

[ -f ".env" ] && source .env

QUIET=false; JSON=false
for ARG in "$@"; do
    case $ARG in --quiet) QUIET=true ;; --json) JSON=true ;; esac
done

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; BOLD='\033[1m'; NC='\033[0m'
PASS=0; FAIL=0; WARN=0
declare -A RESULTS

check() {
    local NAME="$1"; local CMD="$2"; local EXPECTED="${3:-}"
    if eval "$CMD" &>/dev/null; then
        RESULTS["$NAME"]="OK"
        PASS=$((PASS+1))
        $QUIET || echo -e "${GREEN}  ✔${NC} ${NAME}"
    else
        RESULTS["$NAME"]="FAIL"
        FAIL=$((FAIL+1))
        $QUIET || echo -e "${RED}  ✘${NC} ${NAME}"
    fi
}

BASE_URL="http://localhost:${ORTHANC_HTTP_PORT:-8042}"
AUTH="${ORTHANC_USERNAME:-admin}:${ORTHANC_PASSWORD:-orthanc}"
CURL="curl -sf --max-time 10 -u ${AUTH}"

$QUIET || echo -e "\n${BOLD}VOXEL PACS — Healthcheck Orthanc${NC}"
$QUIET || echo "────────────────────────────────"

# 1. Docker daemon
check "Docker daemon" "docker info"

# 2. Container rodando
check "Container voxelpacs-orthanc" "docker ps --filter name=voxelpacs-orthanc --filter status=running | grep -q voxelpacs-orthanc"

# 3. GET /system
check "GET /system" "$CURL ${BASE_URL}/system"

# 4. GET /plugins — valida plugins obrigatórios
PLUGINS_REQUIRED=("dicom-web" "postgresql-index" "web-viewer" "worklists" "serve-folders")
PLUGINS_JSON=$($CURL "${BASE_URL}/plugins" 2>/dev/null || echo "[]")
for PLUGIN in "${PLUGINS_REQUIRED[@]}"; do
    if echo "$PLUGINS_JSON" | grep -qi "$PLUGIN"; then
        RESULTS["Plugin: ${PLUGIN}"]="OK"
        PASS=$((PASS+1))
        $QUIET || echo -e "${GREEN}  ✔${NC} Plugin: ${PLUGIN}"
    else
        RESULTS["Plugin: ${PLUGIN}"]="FAIL"
        FAIL=$((FAIL+1))
        $QUIET || echo -e "${RED}  ✘${NC} Plugin: ${PLUGIN} — NÃO carregado"
    fi
done

# 5. GET /dicom-web/studies
check "GET /dicom-web/studies" "$CURL ${BASE_URL}/dicom-web/studies"

# 6. Statistics
check "GET /statistics" "$CURL ${BASE_URL}/statistics"

# 7. PostgreSQL
if command -v pg_isready &>/dev/null; then
    check "PostgreSQL ${POSTGRES_HOST:-localhost}:${POSTGRES_PORT:-5432}" \
        "pg_isready -h ${POSTGRES_HOST:-localhost} -p ${POSTGRES_PORT:-5432} -U ${POSTGRES_USER:-orthanc} -d ${POSTGRES_DATABASE:-orthanc}"
else
    RESULTS["PostgreSQL (pg_isready ausente)"]="WARN"
    WARN=$((WARN+1))
    $QUIET || echo -e "${YELLOW}  ⚠${NC} PostgreSQL — pg_isready não instalado"
fi

# 8. Disco
STORAGE="${STORAGE_PATH:-./storage}"
if [ -d "$STORAGE" ]; then
    DISK_USE=$(df -h "$STORAGE" | awk 'NR==2{print $5}' | tr -d '%')
    if [ "${DISK_USE:-0}" -lt 90 ]; then
        RESULTS["Disco (${DISK_USE}% usado)"]="OK"
        PASS=$((PASS+1))
        $QUIET || echo -e "${GREEN}  ✔${NC} Disco: ${DISK_USE}% usado"
    else
        RESULTS["Disco (${DISK_USE}% — CRÍTICO)"]="FAIL"
        FAIL=$((FAIL+1))
        $QUIET || echo -e "${RED}  ✘${NC} Disco: ${DISK_USE}% — CRÍTICO"
    fi
fi

# ── Resultado final ───────────────────────────────────────────────────────────
if $JSON; then
    python3 -c "
import json, sys
results = $(python3 -c "print(dict($(for K in "${!RESULTS[@]}"; do echo "'$K': '${RESULTS[$K]}',"; done)))" 2>/dev/null || echo "{}")
print(json.dumps({'pass': ${PASS}, 'fail': ${FAIL}, 'warn': ${WARN}, 'results': results}, indent=2))
"
fi

$QUIET || echo ""
$QUIET || echo -e "────────────────────────────────"
$QUIET || echo -e "Resultado: ${GREEN}${PASS} OK${NC} | ${RED}${FAIL} FALHA${NC} | ${YELLOW}${WARN} AVISO${NC}"

if [ $FAIL -gt 0 ]; then
    $QUIET || echo -e "${RED}${BOLD}HEALTHCHECK FALHOU — Deploy abortado${NC}"
    exit 1
fi
$QUIET || echo -e "${GREEN}${BOLD}HEALTHCHECK OK${NC}"
exit 0
