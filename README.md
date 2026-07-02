# VOXEL PACS — Servidor DICOM (Orthanc)

Este repositório contém a infraestrutura exclusiva do servidor DICOM **Orthanc** para o projeto **VOXEL PACS**. Ele foi desenhado para ser totalmente reproduzível, modular e preparado para produção, sem misturar código de API ou Frontend.

## Arquitetura

```mermaid
graph TD
    Internet[Internet] --> Nginx[NGINX Reverse Proxy]
    Nginx -->|/dicom-web| Orthanc[Orthanc Container]
    Nginx -->|/wado| Orthanc
    Orthanc -->|Index| PostgreSQL[(PostgreSQL Externo)]
    Orthanc -->|Arquivos| Storage[Storage DICOM]
```

- **Imagem:** `osimis/orthanc:24.11.3` (versão fixa, nunca `latest`)
- **Banco de Dados:** PostgreSQL (conectado externamente via variáveis)
- **Plugins Ativos:** DICOMweb, PostgreSQL Index/Storage, WebViewer, Worklists, ServeFolders
- **Segurança:** Portas `8042` e `4242` expostas apenas para `127.0.0.1` (acesso externo exclusivamente via Nginx).

## Estrutura de Diretórios

```
voxelpacs-orthanc/
├── config/              # 7 arquivos JSON modulares (templates)
├── docker/              # docker-compose.yml e Dockerfile
├── scripts/             # Automação (install, update, backup, restore, migrate, healthcheck)
├── storage/             # Volume persistente (DICOM, cache, worklists)
├── logs/                # Logs do Orthanc
└── backups/             # Diretório padrão para backups
```

## Instalação (Zero Intervenção Manual)

1. Clone o repositório:
   ```bash
   git clone https://github.com/andreprogramadorbh-ai/voxelpacs-orthanc.git
   cd voxelpacs-orthanc
   ```

2. Configure as variáveis de ambiente:
   ```bash
   cp .env.example .env
   nano .env
   ```

3. Execute o instalador:
   ```bash
   bash scripts/install.sh
   ```
   *O instalador criará a estrutura, fará o build, subirá o container e executará o healthcheck em cascata.*

## Scripts Disponíveis

| Script | Descrição |
|---|---|
| `install.sh` | Instalação limpa e healthcheck |
| `update.sh` | Pull do Git, backup preventivo, rebuild e restart sem downtime |
| `backup.sh` | Backup separado (configs, postgres, storage) |
| `restore.sh` | Restaura configs e banco de dados a partir de um backup |
| `healthcheck.sh` | Valida Docker, Orthanc, Plugins, DICOMweb, PostgreSQL e Disco |
| `migrate.sh` | Script auxiliar para migração do servidor antigo para o novo |

## Integração com Nginx

Este repositório **não** inclui o Nginx. O Nginx deve ser configurado no host (ou em outro repositório) para fazer proxy reverso para `http://127.0.0.1:8042`.

## Configuração Modular

A configuração do Orthanc foi dividida em 7 arquivos JSON menores na pasta `config/`. O `entrypoint.sh` do Docker substitui automaticamente as variáveis `${VAR}` nesses arquivos usando o `.env` antes de iniciar o Orthanc. **Não edite os JSONs diretamente para mudar senhas ou IPs; use sempre o `.env`.**
