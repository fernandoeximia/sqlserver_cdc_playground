# SQL Server CDC — Prova de Conceito

Ambiente de laboratório para experimentar e entender como o CDC (Change Data Capture) do SQL Server funciona. Inclui SQL Server 2022 + banco WideWorldImporters da Microsoft + CDC habilitado, tudo pronto para rodar via Docker.

## O que é CDC?

CDC é um recurso do SQL Server que **captura automaticamente todas as mudanças** (INSERT, UPDATE, DELETE) feitas nas tabelas monitoradas e as armazena em tabelas especiais de log. É muito usado em pipelines de dados, replicação e auditoria.

## Para que serve este projeto?

Serve para estudar e testar:

- Como o CDC registra mudanças (inclusive o estado *antes* e *depois* de um UPDATE)
- Como consumir eventos de mudança via SQL
- Base para construir pipelines que leem mudanças do banco (ex: integrar com Kafka, Debezium, etc.)

O fluxo básico é:

```
cp env.example .env  →  ./setup.sh  →  conectar no localhost:1433  →  fazer INSERTs/UPDATEs  →  consultar cdc.fn_cdc_get_all_changes_*
```

## Pré-requisitos

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) instalado
- **Mac Apple Silicon (M1/M2/M3/M4):** No Docker Desktop, vá em **Settings → General** e marque **"Use Rosetta for x86_64/amd64 emulation on Apple Silicon"**
[todo]
Esse é meu ambiente. Vale preparar e atualizar para contemplar outros ambientes.

## Quick Start

```bash
# 1. Clone o repositório
git clone <url-do-repositorio>
cd sqlserver-cdc-poc

# 2. Crie o arquivo .env a partir do template
cp .env.example .env

# 3. (Opcional) Edite a senha no .env
#    A senha precisa ter: maiúsculas, minúsculas, números e caracteres especiais

# 4. Dê permissão e Execute o setup
chmod +x scripts/setup.sh
./scripts/setup.sh
```

O script faz tudo automaticamente:
- Sobe o container SQL Server 2022 (Developer Edition)
- Baixa o backup do WideWorldImporters (~120MB)
- Restaura o banco
- Habilita o CDC no banco e nas tabelas principais

## Conexão

| Parâmetro | Valor              |
|-----------|---------------------|
| Host      | `localhost,1433`    |
| Usuário   | `sa`                |
| Senha     | *(ver arquivo .env)* |
| Banco     | `WideWorldImporters` |

Ferramentas sugeridas: Azure Data Studio, DBeaver, SSMS (Windows) ou VS Code com extensão SQL.

## Tabelas com CDC habilitado

| Schema       | Tabela          | Por que essa tabela?                          |
|--------------|-----------------|-----------------------------------------------|
| Sales        | Orders          | Pedidos — muitos INSERTs e UPDATEs de status  |
| Sales        | OrderLines      | Linhas de pedido — alto volume de inserções   |
| Sales        | Invoices        | Faturas — rastrear mudanças financeiras        |
| Sales        | Customers       | Clientes — UPDATEs de dados cadastrais        |
| Purchasing   | PurchaseOrders  | Compras — ciclo completo de compras            |

## Consultando dados do CDC

```sql
-- Ver todas as tabelas com CDC habilitado
SELECT s.name AS schema_name, t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE t.is_tracked_by_cdc = 1;

-- Ver mudanças capturadas na tabela Orders
-- (substitua as datas conforme necessário)
DECLARE @from_lsn binary(10), @to_lsn binary(10);
SET @from_lsn = sys.fn_cdc_get_min_lsn('Sales_Orders');
SET @to_lsn   = sys.fn_cdc_get_max_lsn();

SELECT * FROM cdc.fn_cdc_get_all_changes_Sales_Orders(
    @from_lsn, @to_lsn, N'all update old'
);
```

## Simulando mudanças para testar o CDC

```sql
USE WideWorldImporters;

-- INSERT: novo pedido
INSERT INTO Sales.Orders (
    OrderID, CustomerID, SalespersonPersonID, PickedByPersonID,
    ContactPersonID, BackorderOrderID, OrderDate, ExpectedDeliveryDate,
    CustomerPurchaseOrderNumber, IsUndersupplyBackordered,
    LastEditedBy, LastEditedWhen
)
VALUES (
    (SELECT MAX(OrderID) + 1 FROM Sales.Orders),
    1, 2, NULL, 1, NULL,
    GETDATE(), DATEADD(DAY, 7, GETDATE()),
    N'POC-TEST-001', 0, 1, GETDATE()
);

-- UPDATE: alterar dados de um cliente
UPDATE Sales.Customers
SET DeliveryAddressLine1 = 'Rua Teste CDC, 123'
WHERE CustomerID = 1;

-- Depois consulte o CDC para ver as mudanças capturadas!
```

## Comandos úteis

```bash
# Parar o ambiente (mantém os dados)
docker compose stop

# Reiniciar o ambiente
docker compose start

# Ver logs do SQL Server
docker compose logs -f sqlserver

# Acessar o sqlcmd dentro do container
docker exec -it sqlserver-cdc /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P "$(grep SA_PASSWORD .env | cut -d= -f2)" -C

# Destruir tudo e começar do zero
./scripts/teardown.sh
```

