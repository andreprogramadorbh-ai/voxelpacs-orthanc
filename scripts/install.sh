#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/scripts/install.sh
#
# Instala o servidor Orthanc do zero:
#   1. Valida pré-requisitos (Docker, Compose, .env)
#   2. Cria diretórios e ajusta permissões
#   3. Constrói a imagem Docker
#   4. Sobe o container
#   5. Executa healthcheck automático
#
# Uso: bash scripts/install.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'
ok()      { echo -e "${GREEN}  ✔${NC} $*"; }
warn()    { echo -e "${YELLOW}  ⚠${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }
section() { echo -e "\n${BOLD}${BLUE}══ $* ══${NC}"; }

section "VOXEL PACS — Instalação do Orthanc"

# ── 1. Verificar .env ─────────────────────────────────────────────────────────
section "1. Validando configuração (.env)"
[ -f ".env" ] || error ".env não encontrado. Execute: cp .env.example .env && nano .env"
source .env

REQUIRED_VARS=(
    ORTHANC_NAME ORTHANC_AET ORTHANC_HTTP_PORT ORTHANC_DICOM_PORT
    ORTHANC_USERNAME ORTHANC_PASSWORD
    POSTGRES_HOST POSTGRES_PORT POSTGRES_DATABASE POSTGRES_USER POSTGRES_PASSWORD
    STORAGE_PATH
)
ERRORS=0
for VAR in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!VAR:-}" ]; then
        echo -e "${RED}  ✘${NC} Variável não configurada: ${VAR}"
        ERRORS=$((ERRORS+1))
    else
        ok "${VAR}=${!VAR}"
    fi
done
[ $ERRORS -gt 0 ] && error "${ERRORS} variável(is) obrigatória(s) não configurada(s). Edite o .env e tente novamente."

# ── 2. Verificar Docker ───────────────────────────────────────────────────────
section "2. Verificando Docker"
command -v docker &>/dev/null || error "Docker não instalado. Instale em: https://docs.docker.com/engine/install/"
docker info &>/dev/null || error "Docker daemon não está rodando. Execute: sudo systemctl start docker"
ok "Docker $(docker --version | awk '{print $3}' | tr -d ',')"

if docker compose version &>/dev/null 2>&1; then
    COMPOSE="docker compose"
elif command -v docker-compose &>/dev/null; then
    COMPOSE="docker-compose"
else
    error "Docker Compose não encontrado. Instale: sudo apt-get install docker-compose-plugin"
fi
ok "Compose: $COMPOSE"

# ── 3. Criar diretórios ───────────────────────────────────────────────────────
section "3. Criando diretórios"
mkdir -p \
    "${STORAGE_PATH}" \
    "${STORAGE_PATH}/worklists" \
    "${STORAGE_PATH}/cache" \
    logs
chmod 755 "${STORAGE_PATH}" logs
ok "Storage: ${STORAGE_PATH}"
ok "Logs: ${PROJECT_DIR}/logs"

# ── 4. Verificar conectividade PostgreSQL ─────────────────────────────────────
section "4. Verificando PostgreSQL externo"
if command -v pg_isready &>/dev/null; then
    if pg_isready -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" -U "${POSTGRES_USER}" -d "${POSTGRES_DATABASE}" 2>/dev/null; then
        ok "PostgreSQL em ${POSTGRES_HOST}:${POSTGRES_PORT} — disponível"
    else
        warn "PostgreSQL não respondeu via pg_isready — continuando (pode ser firewall)"
    fi
else
    warn "pg_isready não instalado — pulando verificação de PostgreSQL"
fi

# ── 5. Build da imagem ────────────────────────────────────────────────────────
section "5. Construindo imagem Docker"
cd docker
$COMPOSE build --no-cache
ok "Imagem voxelpacs-orthanc:24.11.3 construída"

# ── 6. Subir container ────────────────────────────────────────────────────────
section "6. Subindo container Orthanc"
$COMPOSE up -d
ok "Container voxelpacs-orthanc iniciado"
cd "$PROJECT_DIR"

# ── 7. Aguardar inicialização ─────────────────────────────────────────────────
section "7. Aguardando Orthanc inicializar (60s)"
echo -n "  Aguardando"
for i in $(seq 1 12); do
    sleep 5
    echo -n "."
    if curl -sf -u "${ORTHANC_USERNAME}:${ORTHANC_PASSWORD}" \
        "http://localhost:${ORTHANC_HTTP_PORT}/system" &>/dev/null; then
        echo ""
        ok "Orthanc respondendo"
        break
    fi
    if [ $i -eq 12 ]; then
        echo ""
        error "Orthanc não respondeu após 60s. Verifique: docker logs voxelpacs-orthanc"
    fi
done

# ── 8. Healthcheck automático ─────────────────────────────────────────────────
section "8. Executando Healthcheck"
bash scripts/healthcheck.sh

section "Instalação concluída!"
echo -e "${GREEN}${BOLD}"
echo "  Orthanc:   http://localhost:${ORTHANC_HTTP_PORT}"
echo "  DICOM AET: ${ORTHANC_AET}:${ORTHANC_DICOM_PORT}"
echo -e "${NC}"
