#!/bin/bash
set -e

source .env

CONTAINER_NAME="sqlserver-cdc"
BACKUP_FILE="WideWorldImporters-Full.bak"
BACKUP_URL="https://github.com/Microsoft/sql-server-samples/releases/download/wide-world-importers-v1.0/$BACKUP_FILE"
SQLCMD="/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P $SA_PASSWORD -C"

# ---------- cores para output ----------
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[…]${NC} $1"; }

# ---------- 1. Subir o container ----------
warn "Subindo o container SQL Server..."
docker compose up -d

# ---------- 2. Aguardar SQL Server ficar pronto ----------
warn "Aguardando SQL Server ficar pronto (pode levar até 60s)..."
until docker exec $CONTAINER_NAME $SQLCMD -Q "SELECT 1" &>/dev/null; do
  sleep 3
done
log "SQL Server está pronto!"

# ---------- 3. Baixar o backup (se ainda não existe) ----------
if [ ! -f "$BACKUP_FILE" ]; then
  warn "Baixando backup do WideWorldImporters (~120MB)..."
  curl -L -o $BACKUP_FILE $BACKUP_URL
  log "Download concluído!"
else
  log "Backup já existe localmente, pulando download."
fi

# ---------- 4. Copiar backup para o container ----------
warn "Copiando backup para o container..."
docker exec $CONTAINER_NAME mkdir -p /var/opt/mssql/backup
docker cp $BACKUP_FILE $CONTAINER_NAME:/var/opt/mssql/backup/
log "Backup copiado!"

# ---------- 5. Restaurar o banco ----------
warn "Restaurando o banco WideWorldImporters (pode levar alguns minutos)..."
docker exec $CONTAINER_NAME $SQLCMD -Q "
RESTORE DATABASE WideWorldImporters
FROM DISK = '/var/opt/mssql/backup/$BACKUP_FILE'
WITH MOVE 'WWI_Primary'          TO '/var/opt/mssql/data/WideWorldImporters.mdf',
     MOVE 'WWI_UserData'         TO '/var/opt/mssql/data/WideWorldImporters_UserData.ndf',
     MOVE 'WWI_Log'              TO '/var/opt/mssql/data/WideWorldImporters.ldf',
     MOVE 'WWI_InMemory_Data_1'  TO '/var/opt/mssql/data/WideWorldImporters_InMemory.ndf',
     RECOVERY, REPLACE, STATS = 10;
"
log "Banco restaurado com sucesso!"

# ---------- 6. Habilitar CDC ----------
warn "Habilitando CDC no banco..."
docker exec $CONTAINER_NAME $SQLCMD -d WideWorldImporters -Q "
EXEC sys.sp_cdc_enable_db;
"
log "CDC habilitado no banco!"

warn "Habilitando CDC nas tabelas principais..."
docker exec $CONTAINER_NAME $SQLCMD -d WideWorldImporters -Q "
EXEC sys.sp_cdc_enable_table
    @source_schema = N'Sales',
    @source_name   = N'Orders',
    @role_name     = NULL,
    @supports_net_changes = 1;

EXEC sys.sp_cdc_enable_table
    @source_schema = N'Sales',
    @source_name   = N'OrderLines',
    @role_name     = NULL,
    @supports_net_changes = 1;

EXEC sys.sp_cdc_enable_table
    @source_schema = N'Sales',
    @source_name   = N'Invoices',
    @role_name     = NULL,
    @supports_net_changes = 1;

EXEC sys.sp_cdc_enable_table
    @source_schema = N'Sales',
    @source_name   = N'Customers',
    @role_name     = NULL,
    @supports_net_changes = 1;

EXEC sys.sp_cdc_enable_table
    @source_schema = N'Purchasing',
    @source_name   = N'PurchaseOrders',
    @role_name     = NULL,
    @supports_net_changes = 1;
"
log "CDC habilitado nas tabelas!"

# ---------- 7. Verificação final ----------
echo ""
echo "=========================================="
log "Ambiente pronto!"
echo "=========================================="
echo ""
echo "  Conexão:"
echo "    Host:     localhost,1433"
echo "    Usuário:  sa"
echo "    Senha:    (ver arquivo .env)"
echo "    Banco:    WideWorldImporters"
echo ""
echo "  Tabelas com CDC habilitado:"
echo "    - Sales.Orders"
echo "    - Sales.OrderLines"
echo "    - Sales.Invoices"
echo "    - Sales.Customers"
echo "    - Purchasing.PurchaseOrders"
echo ""
