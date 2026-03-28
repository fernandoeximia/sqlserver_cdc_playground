-- ===========================================
-- Ver todas as tabelas com CDC habilitado
-- ===========================================
SELECT s.name AS schema_name, t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE t.is_tracked_by_cdc = 1;

GO

-- ===========================================
-- Ver mudanças capturadas na tabela Orders
-- ===========================================
DECLARE @from_lsn binary(10), @to_lsn binary(10);
SET @from_lsn = sys.fn_cdc_get_min_lsn('Sales_Orders');
SET @to_lsn   = sys.fn_cdc_get_max_lsn();

IF @from_lsn IS NOT NULL
    SELECT * FROM cdc.fn_cdc_get_all_changes_Sales_Orders(
        @from_lsn, @to_lsn, N'all update old'
    );
ELSE
    PRINT 'Nenhuma mudanca capturada ainda. Faca um INSERT ou UPDATE numa tabela monitorada.';

GO

-- ===========================================
-- Simular mudancas para testar o CDC
-- ===========================================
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

-- Depois consulte o CDC para ver as mudancas capturadas!
