# =============================================================================
# VOXEL PACS — voxelpacs-orthanc/docker/Dockerfile
#
# Imagem: osimis/orthanc:24.11.3
# Inclui todos os plugins oficiais:
#   - DicomWeb
#   - PostgreSQL Index + Storage
#   - WebViewer
#   - ModalityWorklists
#   - ServeFolders
#
# VERSÃO FIXA — nunca usar latest em produção
# =============================================================================
FROM osimis/orthanc:24.11.3

LABEL maintainer="VOXEL PACS <andre@voxelpacs.com.br>"
LABEL description="VOXEL PACS Orthanc Server — DICOM + DICOMweb + PostgreSQL"
LABEL version="24.11.3"

# Instalar gettext-base para envsubst (substituição de variáveis nos JSONs)
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
    gettext-base \
    curl \
    postgresql-client \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Criar diretórios necessários
RUN mkdir -p \
    /var/lib/orthanc/db \
    /var/lib/orthanc/worklists \
    /var/lib/orthanc/cache \
    /var/lib/orthanc/assets \
    /etc/orthanc/templates \
    /var/log/orthanc

# Copiar templates de configuração (com placeholders ${VAR})
COPY ../config/*.json /etc/orthanc/templates/

# Copiar entrypoint customizado
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Ajustar permissões
RUN chown -R orthanc:orthanc /var/lib/orthanc /var/log/orthanc /etc/orthanc

VOLUME ["/var/lib/orthanc/db", "/var/lib/orthanc/worklists", "/var/log/orthanc"]

# Portas — NUNCA expostas diretamente para Internet
# Nginx faz proxy de 8042 (HTTP) e 4242 (DICOM)
EXPOSE 8042 4242

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=5 \
    CMD curl -sf -u "${ORTHANC_USERNAME}:${ORTHANC_PASSWORD}" \
        http://localhost:${ORTHANC_HTTP_PORT:-8042}/system || exit 1

ENTRYPOINT ["/entrypoint.sh"]
