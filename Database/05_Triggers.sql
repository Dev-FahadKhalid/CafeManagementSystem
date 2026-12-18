USE [CafeManagementSystem_QA_20261214];
GO
IF DB_NAME() <> N'CafeManagementSystem_QA_20261214'
    THROW 52000, 'Trigger script must run only in CafeManagementSystem_QA_20261214.', 1;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- Audit records deliberately have no foreign keys to business tables so history remains independent.
IF OBJECT_ID(N'dbo.ORDER_DETAIL_AUDIT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ORDER_DETAIL_AUDIT
    (
        OrderDetailAuditID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ORDER_DETAIL_AUDIT PRIMARY KEY,
        ActionType NVARCHAR(10) NOT NULL,
        OrderID INT NOT NULL,
        ProductID INT NOT NULL,
        OldQuantity INT NULL,
        NewQuantity INT NULL,
        AuditTimestamp DATETIME2(7) NOT NULL CONSTRAINT DF_ORDER_DETAIL_AUDIT_Timestamp DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_ORDER_DETAIL_AUDIT_Action CHECK (ActionType IN (N'INSERT', N'UPDATE', N'DELETE'))
    );
END;
GO

IF OBJECT_ID(N'dbo.PAYMENT_AUDIT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.PAYMENT_AUDIT
    (
        PaymentAuditID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PAYMENT_AUDIT PRIMARY KEY,
        PaymentID INT NOT NULL,
        OrderID INT NOT NULL,
        Amount DECIMAL(12,2) NOT NULL,
        AuditTimestamp DATETIME2(7) NOT NULL CONSTRAINT DF_PAYMENT_AUDIT_Timestamp DEFAULT SYSUTCDATETIME()
    );
END;
GO

IF OBJECT_ID(N'dbo.MENU_ITEM_PRICE_AUDIT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MENU_ITEM_PRICE_AUDIT
    (
        MenuItemPriceAuditID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MENU_ITEM_PRICE_AUDIT PRIMARY KEY,
        MenuItemID INT NOT NULL,
        OldPrice DECIMAL(10,2) NOT NULL,
        NewPrice DECIMAL(10,2) NOT NULL,
        AuditTimestamp DATETIME2(7) NOT NULL CONSTRAINT DF_MENU_ITEM_PRICE_AUDIT_Timestamp DEFAULT SYSUTCDATETIME()
    );
END;
GO

IF OBJECT_ID(N'dbo.CUSTOMER_STATUS_AUDIT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CUSTOMER_STATUS_AUDIT
    (
        CustomerStatusAuditID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CUSTOMER_STATUS_AUDIT PRIMARY KEY,
        CustomerID INT NOT NULL,
        OldStatus BIT NOT NULL,
        NewStatus BIT NOT NULL,
        AuditTimestamp DATETIME2(7) NOT NULL CONSTRAINT DF_CUSTOMER_STATUS_AUDIT_Timestamp DEFAULT SYSUTCDATETIME()
    );
END;
GO

-- Audit each detail row from inserted/deleted, including multi-row statements.
CREATE OR ALTER TRIGGER dbo.TR_OrderDetail_Audit
ON dbo.ORDER_DETAIL
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT dbo.ORDER_DETAIL_AUDIT (ActionType, OrderID, ProductID, OldQuantity, NewQuantity, AuditTimestamp)
    SELECT CASE WHEN d.OrderDetailID IS NULL THEN N'INSERT'
                WHEN i.OrderDetailID IS NULL THEN N'DELETE'
                ELSE N'UPDATE' END,
           COALESCE(i.OrderID, d.OrderID),
           COALESCE(i.MenuItemID, d.MenuItemID),
           d.Quantity,
           i.Quantity,
           SYSUTCDATETIME()
    FROM inserted AS i
    FULL OUTER JOIN deleted AS d ON d.OrderDetailID = i.OrderDetailID;
END;
GO

-- Record every newly inserted payment; payment balance/status remain the procedure's responsibility.
CREATE OR ALTER TRIGGER dbo.TR_Payment_Audit
ON dbo.PAYMENT
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT dbo.PAYMENT_AUDIT (PaymentID, OrderID, Amount, AuditTimestamp)
    SELECT PaymentID, OrderID, Amount, SYSUTCDATETIME()
    FROM inserted;
END;
GO

-- Record actual price changes only; unrelated menu updates produce no audit row.
CREATE OR ALTER TRIGGER dbo.TR_MenuItem_PriceAudit
ON dbo.MENU_ITEM
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Price) RETURN;

    INSERT dbo.MENU_ITEM_PRICE_AUDIT (MenuItemID, OldPrice, NewPrice, AuditTimestamp)
    SELECT i.MenuItemID, d.Price, i.Price, SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN deleted AS d ON d.MenuItemID = i.MenuItemID
    WHERE i.Price <> d.Price;
END;
GO

-- Record activation changes only; customer profile edits do not produce audit rows.
CREATE OR ALTER TRIGGER dbo.TR_Customer_StatusAudit
ON dbo.CUSTOMER
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(IsActive) RETURN;

    INSERT dbo.CUSTOMER_STATUS_AUDIT (CustomerID, OldStatus, NewStatus, AuditTimestamp)
    SELECT i.CustomerID, d.IsActive, i.IsActive, SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN deleted AS d ON d.CustomerID = i.CustomerID
    WHERE i.IsActive <> d.IsActive;
END;
GO

/*
    QA trigger verification. Runs in one transaction and rolls all generated business and audit rows back.
    It exercises multi-row INSERT/UPDATE/DELETE and proves a rolled-back source update also rolls back its audit.
*/
SET XACT_ABORT ON;
DECLARE @Email1 NVARCHAR(254) = CONCAT(N'trigger-', REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), N'-1@example.test');
DECLARE @Email2 NVARCHAR(254) = CONCAT(N'trigger-', REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), N'-2@example.test');
DECLARE @Item1 NVARCHAR(100) = CONCAT(N'Trigger QA ', LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 16), N'-1');
DECLARE @Item2 NVARCHAR(100) = CONCAT(N'Trigger QA ', LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 16), N'-2');
DECLARE @Customer1 INT, @Customer2 INT, @MenuItem1 INT, @MenuItem2 INT, @OrderID INT, @UserID INT;
DECLARE @BaselineTotal DECIMAL(12,2);

BEGIN TRY
    IF DB_NAME() <> N'CafeManagementSystem_QA_20261214'
        THROW 52001, 'Trigger tests must run only in the QA database.', 1;

    BEGIN TRANSACTION;
    INSERT dbo.CUSTOMER (FirstName, LastName, Email)
    VALUES (N'Trigger QA', N'Customer One', @Email1), (N'Trigger QA', N'Customer Two', @Email2);
    SELECT @Customer1 = CustomerID FROM dbo.CUSTOMER WHERE Email = @Email1;
    SELECT @Customer2 = CustomerID FROM dbo.CUSTOMER WHERE Email = @Email2;

    INSERT dbo.MENU_ITEM (ItemName, Category, Description, Price)
    VALUES (@Item1, N'QA', N'Temporary trigger test item', 1.00), (@Item2, N'QA', N'Temporary trigger test item', 1.00);
    SELECT @MenuItem1 = MenuItemID FROM dbo.MENU_ITEM WHERE ItemName = @Item1;
    SELECT @MenuItem2 = MenuItemID FROM dbo.MENU_ITEM WHERE ItemName = @Item2;
    SELECT TOP (1) @UserID = UserID FROM dbo.USER_ACCOUNT WHERE IsActive = 1 ORDER BY UserID;
    IF @UserID IS NULL THROW 52002, 'An active QA staff account is required for trigger tests.', 1;

    INSERT dbo.ORDER_RECORD (CustomerID, UserID, Subtotal, TaxAmount)
    VALUES (@Customer1, @UserID, 1.00, 0.08);
    SET @OrderID = CONVERT(INT, SCOPE_IDENTITY());
    SELECT @BaselineTotal = TotalAmount FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;

    INSERT dbo.ORDER_DETAIL (OrderID, MenuItemID, Quantity, UnitPrice)
    VALUES (@OrderID, @MenuItem1, 1, 1.00), (@OrderID, @MenuItem2, 1, 1.00);
    UPDATE dbo.ORDER_DETAIL SET Quantity = 2 WHERE OrderID = @OrderID;
    DELETE dbo.ORDER_DETAIL WHERE OrderID = @OrderID AND MenuItemID = @MenuItem2;

    IF (SELECT COUNT(*) FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID) <> 5
        THROW 52003, 'Order detail trigger did not audit all rows/actions in multi-row operations.', 1;
    IF (SELECT COUNT(*) FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID AND ActionType = N'INSERT' AND OldQuantity IS NULL AND NewQuantity = 1) <> 2
       OR (SELECT COUNT(*) FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID AND ActionType = N'UPDATE' AND OldQuantity = 1 AND NewQuantity = 2) <> 2
       OR (SELECT COUNT(*) FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID AND ActionType = N'DELETE' AND ProductID = @MenuItem2 AND OldQuantity = 2 AND NewQuantity IS NULL) <> 1
        THROW 52004, 'Order detail audit actions or old/new quantities were incorrect.', 1;

    INSERT dbo.PAYMENT (OrderID, Amount, PaymentMethod)
    VALUES (@OrderID, 0.01, N'Cash'), (@OrderID, 0.02, N'Card');
    IF (SELECT COUNT(*) FROM dbo.PAYMENT_AUDIT WHERE OrderID = @OrderID) <> 2
       OR EXISTS (SELECT 1 FROM dbo.PAYMENT p LEFT JOIN dbo.PAYMENT_AUDIT a ON a.PaymentID = p.PaymentID WHERE p.OrderID = @OrderID AND (a.PaymentID IS NULL OR a.Amount <> p.Amount))
        THROW 52005, 'Payment audit did not match both inserted payment rows.', 1;

    UPDATE dbo.MENU_ITEM SET Price = 1.25 WHERE MenuItemID IN (@MenuItem1, @MenuItem2);
    IF (SELECT COUNT(*) FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID IN (@MenuItem1, @MenuItem2) AND OldPrice = 1.00 AND NewPrice = 1.25) <> 2
        THROW 52006, 'Menu price trigger did not audit both changed rows.', 1;
    UPDATE dbo.MENU_ITEM SET Category = N'QA Updated' WHERE MenuItemID = @MenuItem1;
    IF (SELECT COUNT(*) FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID = @MenuItem1) <> 1
        THROW 52007, 'A non-price menu update incorrectly created a price audit row.', 1;

    UPDATE dbo.CUSTOMER SET IsActive = 0 WHERE CustomerID IN (@Customer1, @Customer2);
    IF (SELECT COUNT(*) FROM dbo.CUSTOMER_STATUS_AUDIT WHERE CustomerID IN (@Customer1, @Customer2) AND OldStatus = 1 AND NewStatus = 0) <> 2
        THROW 52008, 'Customer status trigger did not audit both changed rows.', 1;
    UPDATE dbo.CUSTOMER SET FirstName = N'Trigger QA Edited' WHERE CustomerID = @Customer1;
    IF (SELECT COUNT(*) FROM dbo.CUSTOMER_STATUS_AUDIT WHERE CustomerID = @Customer1) <> 1
        THROW 52009, 'A non-status customer update incorrectly created a status audit row.', 1;

    SAVE TRANSACTION TriggerAuditRollbackCheck;
    UPDATE dbo.MENU_ITEM SET Price = 1.50 WHERE MenuItemID = @MenuItem1;
    ROLLBACK TRANSACTION TriggerAuditRollbackCheck;
    IF (SELECT Price FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItem1) <> 1.25
       OR (SELECT COUNT(*) FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID = @MenuItem1) <> 1
        THROW 52010, 'A rolled-back menu change or its audit record was not rolled back.', 1;
    IF (SELECT TotalAmount FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID) <> @BaselineTotal
       OR (SELECT OrderStatus FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID) <> N'Open'
        THROW 52011, 'Audit triggers unexpectedly changed order totals or payment status.', 1;

    ROLLBACK TRANSACTION;
    PRINT 'PASS: all four triggers, multi-row behavior, value mapping, unrelated-update filtering, and transaction rollback verified; generated rows rolled back.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
