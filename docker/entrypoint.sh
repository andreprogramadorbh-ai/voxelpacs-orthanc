#!/usr/bin/env bash
# =============================================================================
# VOXEL PACS — entrypoint.sh
# Substitui variáveis de ambiente nos templates JSON antes de iniciar o Orthanc
# =============================================================================
set -euo pipefail

echo "[VOXEL PACS] Iniciando Orthanc ${ORTHANC_NAME:-VOXEL PACS}..."

# Validar variáveis obrigatórias
REQUIRED_VARS=(
    ORTHANC_NAME ORTHANC_AET ORTHANC_HTTP_PORT ORTHANC_DICOM_PORT
    ORTHANC_USERNAME ORTHANC_PASSWORD
    POSTGRES_HOST POSTGRES_PORT POSTGRES_DATABASE POSTGRES_USER POSTGRES_PASSWORD
)

ERRORS=0
for VAR in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!VAR:-}" ]; then
        echo "[ERROR] Variável obrigatória não configurada: ${VAR}"
        ERRORS=$((ERRORS+1))
    fi
done

if [ $ERRORS -gt 0 ]; then
    echo "[ERROR] ${ERRORS} variável(is) obrigatória(s) não configurada(s). Abortando."
    exit 1
fi

# Substituir variáveis nos templates JSON → /etc/orthanc/
echo "[VOXEL PACS] Gerando configurações a partir dos templates..."
for TEMPLATE in /etc/orthanc/templates/*.json; do
    FILENAME=$(basename "$TEMPLATE")
    envsubst < "$TEMPLATE" > "/etc/orthanc/${FILENAME}"
    echo "  ✔ /etc/orthanc/${FILENAME}"
done

# Aguardar PostgreSQL estar pronto
echo "[VOXEL PACS] Aguardando PostgreSQL em ${POSTGRES_HOST}:${POSTGRES_PORT}..."
MAX_RETRIES=30
RETRY=0
until pg_isready -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" -U "${POSTGRES_USER}" -d "${POSTGRES_DATABASE}" 2>/dev/null; do
    RETRY=$((RETRY+1))
    if [ $RETRY -ge $MAX_RETRIES ]; then
        echo "[ERROR] PostgreSQL não disponível após ${MAX_RETRIES} tentativas. Abortando."
        exit 1
    fi
    echo "  Aguardando PostgreSQL... (tentativa ${RETRY}/${MAX_RETRIES})"
    sleep 3
done
echo "  ✔ PostgreSQL disponível"

# Iniciar Orthanc com todas as configurações
echo "[VOXEL PACS] Iniciando Orthanc..."
exec /usr/sbin/Orthanc \
    /etc/orthanc/orthanc.json \
    /etc/orthanc/credentials.json \
    /etc/orthanc/dicomweb.json \
    /etc/orthanc/postgresql.json \
    /etc/orthanc/worklists.json \
    /etc/orthanc/webviewer.json \
    /etc/orthanc/serve-folders.json
