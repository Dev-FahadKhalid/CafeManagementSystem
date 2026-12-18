USE [CafeManagementSystem_QA_20261214];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Counts TABLE (TableName SYSNAME, RowsTotal BIGINT);
INSERT @Counts
SELECT t.name, SUM(p.rows)
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
WHERE t.name IN (N'USER_ACCOUNT',N'CUSTOMER',N'CUSTOMER_PHONE',N'MENU_ITEM',N'ORDER_RECORD',N'ORDER_DETAIL',N'PAYMENT')
GROUP BY t.name;

IF (SELECT COUNT(*) FROM @Counts) <> 7 THROW 51900, 'Expected exactly the seven required application tables.', 1;
IF EXISTS (SELECT 1 FROM @Counts WHERE RowsTotal < 20)
BEGIN
    SELECT * FROM @Counts ORDER BY TableName;
    THROW 51901, 'At least one required table contains fewer than 20 rows.', 1;
END;
IF EXISTS
(
    SELECT 1
    FROM dbo.ORDER_RECORD o
    OUTER APPLY (SELECT SUM(d.LineTotal) AS DetailSubtotal FROM dbo.ORDER_DETAIL d WHERE d.OrderID = o.OrderID) x
    WHERE o.Subtotal <> COALESCE(x.DetailSubtotal, 0)
       OR o.TaxAmount <> CONVERT(DECIMAL(12,2), ROUND(o.Subtotal * 0.08, 2))
)
    THROW 51902, 'Order header amounts do not match detail totals and the configured 8% tax calculation.', 1;
IF EXISTS
(
    SELECT 1 FROM dbo.ORDER_RECORD o
    OUTER APPLY (SELECT SUM(p.Amount) AS Paid FROM dbo.PAYMENT p WHERE p.OrderID = o.OrderID) x
    WHERE COALESCE(x.Paid, 0) > o.TotalAmount
       OR (o.OrderStatus = N'Paid' AND COALESCE(x.Paid, 0) <> o.TotalAmount)
)
    THROW 51903, 'Payment totals exceed order totals or a paid order is not fully paid.', 1;

DECLARE @UserID INT = (SELECT TOP (1) UserID FROM dbo.USER_ACCOUNT WHERE IsActive = 1 ORDER BY UserID);
DECLARE @ReferenceCustomerID INT = (SELECT TOP (1) CustomerID FROM dbo.CUSTOMER WHERE IsActive = 1 ORDER BY CustomerID);
DECLARE @MenuItemID INT = (SELECT TOP (1) MenuItemID FROM dbo.MENU_ITEM WHERE IsAvailable = 1 ORDER BY MenuItemID);
DECLARE @ExistingEmail NVARCHAR(254) = (SELECT Email FROM dbo.CUSTOMER WHERE CustomerID=@ReferenceCustomerID);
DECLARE @Email NVARCHAR(254) = CONCAT(N'sql-test-', REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), N'@example.test');
DECLARE @TestPhone NVARCHAR(25) = CONCAT(N'+1-', LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 20));
DECLARE @UpdatedPhone NVARCHAR(25) = CONCAT(N'+2-', LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 20));
DECLARE @TestMenuName NVARCHAR(100) = CONCAT(N'SQL Test Item ', LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 12));
DECLARE @OrderResults TABLE (OrderID INT, Subtotal DECIMAL(12,2), TaxAmount DECIMAL(12,2), TotalAmount DECIMAL(12,2));
DECLARE @AddResults TABLE (OrderID INT, Subtotal DECIMAL(12,2), TaxAmount DECIMAL(12,2), TotalAmount DECIMAL(12,2));
DECLARE @MenuResults TABLE (MenuItemID INT);
DECLARE @OrderID INT, @CustomerID INT, @TestMenuID INT, @OtherMenuItemID INT, @Total DECIMAL(12,2), @PaymentAmount DECIMAL(12,2);

BEGIN TRY
    EXEC dbo.usp_Customer_Create @FirstName=N'Test', @LastName=N'Customer', @Email=@Email, @PhoneNumber=@TestPhone;
    SET @CustomerID = (SELECT CustomerID FROM dbo.CUSTOMER WHERE Email=@Email);
    IF NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER WHERE Email = @Email)
        THROW 51904, 'Valid customer creation was not persisted.', 1;
    EXEC dbo.usp_Customer_Update @CustomerID=@CustomerID, @FirstName=N'Test Updated', @LastName=N'Customer',
         @Email=@Email, @PhoneNumber=@UpdatedPhone;
    IF NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER_PHONE WHERE CustomerID=@CustomerID AND PhoneNumber=@UpdatedPhone AND IsPrimary=1)
        THROW 51912, 'Customer update did not persist the new primary phone.', 1;

    BEGIN TRY
        EXEC dbo.usp_Customer_Create @FirstName=N'Duplicate', @LastName=N'Customer',
             @Email=@ExistingEmail, @PhoneNumber=NULL;
        THROW 51905, 'Duplicate customer email was incorrectly accepted.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (51004) THROW;
    END CATCH;

    INSERT @MenuResults EXEC dbo.usp_MenuItem_Create @ItemName=@TestMenuName, @Category=N'Test',
         @Description=N'Temporary SQL test item', @Price=1.25;
    SELECT @TestMenuID=MenuItemID FROM @MenuResults;
    BEGIN TRY
        EXEC dbo.usp_MenuItem_Create @ItemName=@TestMenuName, @Category=N'Test', @Price=0;
        THROW 51913, 'A non-positive menu price was incorrectly accepted.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (51010) THROW;
    END CATCH;
    EXEC dbo.usp_MenuItem_Update @MenuItemID=@TestMenuID, @ItemName=@TestMenuName, @Category=N'Test',
         @Description=N'Temporary SQL test item', @Price=1.50, @IsAvailable=1;
    EXEC dbo.usp_MenuItem_Delete @MenuItemID=@TestMenuID;
    IF NOT EXISTS (SELECT 1 FROM dbo.MENU_ITEM WHERE MenuItemID=@TestMenuID AND IsAvailable=0)
        THROW 51914, 'Menu item deactivation did not preserve the record as unavailable.', 1;

    INSERT @OrderResults EXEC dbo.usp_Order_Create @CustomerID=@CustomerID, @UserID=@UserID, @MenuItemID=@MenuItemID, @Quantity=2;
    SELECT @OrderID=OrderID, @Total=TotalAmount FROM @OrderResults;
    IF @Total <> (SELECT CONVERT(DECIMAL(12,2), ROUND(Subtotal * 1.08, 2)) FROM dbo.ORDER_RECORD WHERE OrderID=@OrderID)
        THROW 51906, 'Created order calculation did not match item subtotal plus configured tax.', 1;
    SET @OtherMenuItemID = (SELECT TOP (1) MenuItemID FROM dbo.MENU_ITEM WHERE IsAvailable=1 AND MenuItemID<>@MenuItemID ORDER BY MenuItemID);
    INSERT @AddResults EXEC dbo.usp_Order_AddDetail @OrderID=@OrderID, @MenuItemID=@OtherMenuItemID, @Quantity=1;
    SELECT @Total=TotalAmount FROM @AddResults;
    IF @Total <> (SELECT CONVERT(DECIMAL(12,2), ROUND(SUM(LineTotal) * 1.08, 2)) FROM dbo.ORDER_DETAIL WHERE OrderID=@OrderID)
        THROW 51915, 'Adding a second order line did not recalculate the order total.', 1;

    BEGIN TRY
        EXEC dbo.usp_Order_Create @CustomerID=@CustomerID, @UserID=@UserID, @MenuItemID=@MenuItemID, @Quantity=0;
        THROW 51907, 'Zero-quantity order was incorrectly accepted.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (51020) THROW;
    END CATCH;

    SET @PaymentAmount = CONVERT(DECIMAL(12,2), ROUND(@Total / 2.0, 2));
    IF @PaymentAmount <= 0 SET @PaymentAmount = 0.01;
    EXEC dbo.usp_Payment_Record @OrderID=@OrderID, @Amount=@PaymentAmount, @PaymentMethod=N'Cash', @ReferenceNumber=NULL;
    EXEC dbo.usp_Payment_Record @OrderID=@OrderID, @Amount=0.01, @PaymentMethod=N'Other', @ReferenceNumber=NULL;
    SET @PaymentAmount += 0.01;
    IF dbo.fn_OrderBalance(@OrderID) <> @Total - @PaymentAmount
        THROW 51908, 'Payment balance function does not match the recorded partial payment.', 1;

    BEGIN TRY
        EXEC dbo.usp_Payment_Record @OrderID=@OrderID, @Amount=0.01, @PaymentMethod=NULL, @ReferenceNumber=NULL;
        THROW 51922, 'A missing payment method was incorrectly accepted.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (51030) THROW;
    END CATCH;

    BEGIN TRY
        EXEC dbo.usp_Payment_Record @OrderID=@OrderID, @Amount=@Total, @PaymentMethod=N'Cash', @ReferenceNumber=NULL;
        THROW 51909, 'Overpayment was incorrectly accepted.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (51033) THROW;
    END CATCH;

    IF (SELECT COUNT(*) FROM dbo.fn_CustomerOrderHistory(@CustomerID)) < 1
        THROW 51910, 'Customer order history function did not return the test order.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_OrderSummary(@OrderID) WHERE BalanceDue = @Total - @PaymentAmount)
        THROW 51911, 'Order summary function did not return the correct remaining balance.', 1;
    IF dbo.fn_CustomerOrderCount(@CustomerID) <> 1 OR dbo.fn_CustomerLifetimeSpend(@CustomerID) <> @PaymentAmount
        THROW 51916, 'Customer scalar functions returned incorrect totals.', 1;
    IF dbo.fn_MenuItemIsAvailable(@MenuItemID) <> 1
        THROW 51917, 'Menu availability scalar function returned an incorrect result.', 1;
    IF (SELECT COUNT(*) FROM dbo.fn_OrderPayments(@OrderID)) <> 2
        THROW 51918, 'Order payment inline function did not return the test payment.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_MenuItemSales('2020-01-01', DATEADD(DAY, 1, SYSUTCDATETIME())) WHERE MenuItemID=@MenuItemID AND UnitsSold > 0)
        THROW 51919, 'Menu sales inline function did not return the test item sales.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_CustomerBalances() WHERE CustomerID=@CustomerID AND OpenBalance=@Total-@PaymentAmount)
        THROW 51920, 'Customer balance multi-statement function returned an incorrect balance.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_MenuAvailabilityReport() WHERE MenuItemID=@TestMenuID AND IsAvailable=0)
        THROW 51921, 'Menu availability multi-statement function omitted the deactivated test item.', 1;

    -- Remove audit rows produced by this test before removing its temporary source rows.
    IF OBJECT_ID(N'dbo.PAYMENT_AUDIT', N'U') IS NOT NULL
        DELETE FROM dbo.PAYMENT_AUDIT WHERE OrderID = @OrderID;
    IF OBJECT_ID(N'dbo.MENU_ITEM_PRICE_AUDIT', N'U') IS NOT NULL
        DELETE FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID = @TestMenuID;
    IF OBJECT_ID(N'dbo.CUSTOMER_STATUS_AUDIT', N'U') IS NOT NULL
        DELETE FROM dbo.CUSTOMER_STATUS_AUDIT WHERE CustomerID = @CustomerID;

    DELETE FROM dbo.PAYMENT WHERE OrderID = @OrderID;
    DELETE FROM dbo.ORDER_DETAIL WHERE OrderID = @OrderID;
    DELETE FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;
    IF OBJECT_ID(N'dbo.ORDER_DETAIL_AUDIT', N'U') IS NOT NULL
        DELETE FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID;
    DELETE FROM dbo.CUSTOMER_PHONE WHERE CustomerID = @CustomerID;
    DELETE FROM dbo.CUSTOMER WHERE CustomerID = @CustomerID;
    DELETE FROM dbo.MENU_ITEM WHERE MenuItemID = @TestMenuID;
END TRY
BEGIN CATCH
    IF @OrderID IS NOT NULL
    BEGIN
        IF OBJECT_ID(N'dbo.PAYMENT_AUDIT', N'U') IS NOT NULL
            DELETE FROM dbo.PAYMENT_AUDIT WHERE OrderID = @OrderID;
        DELETE FROM dbo.PAYMENT WHERE OrderID = @OrderID;
        DELETE FROM dbo.ORDER_DETAIL WHERE OrderID = @OrderID;
        DELETE FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;
        IF OBJECT_ID(N'dbo.ORDER_DETAIL_AUDIT', N'U') IS NOT NULL
            DELETE FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID;
    END;
    IF @CustomerID IS NOT NULL
    BEGIN
        IF OBJECT_ID(N'dbo.CUSTOMER_STATUS_AUDIT', N'U') IS NOT NULL
            DELETE FROM dbo.CUSTOMER_STATUS_AUDIT WHERE CustomerID = @CustomerID;
        DELETE FROM dbo.CUSTOMER_PHONE WHERE CustomerID = @CustomerID;
        DELETE FROM dbo.CUSTOMER WHERE CustomerID = @CustomerID;
    END;
    IF @TestMenuID IS NOT NULL
    BEGIN
        IF OBJECT_ID(N'dbo.MENU_ITEM_PRICE_AUDIT', N'U') IS NOT NULL
            DELETE FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID = @TestMenuID;
        DELETE FROM dbo.MENU_ITEM WHERE MenuItemID = @TestMenuID AND NOT EXISTS (SELECT 1 FROM dbo.ORDER_DETAIL WHERE MenuItemID=@TestMenuID);
    END;
    THROW;
END CATCH;

SELECT TableName, RowsTotal FROM @Counts ORDER BY TableName;
SELECT
    (SELECT COUNT(*) FROM sys.procedures WHERE schema_id = SCHEMA_ID(N'dbo') AND name LIKE N'usp[_]%') AS StoredProcedureCount,
    (SELECT COUNT(*) FROM sys.objects WHERE schema_id = SCHEMA_ID(N'dbo') AND type IN (N'FN',N'IF',N'TF') AND name LIKE N'fn[_]%') AS FunctionCount,
    (SELECT COUNT(*) FROM sys.objects WHERE schema_id = SCHEMA_ID(N'dbo') AND type = N'FN' AND name LIKE N'fn[_]%') AS ScalarFunctionCount,
    (SELECT COUNT(*) FROM sys.objects WHERE schema_id = SCHEMA_ID(N'dbo') AND type = N'IF' AND name LIKE N'fn[_]%') AS InlineTableFunctionCount,
    (SELECT COUNT(*) FROM sys.objects WHERE schema_id = SCHEMA_ID(N'dbo') AND type = N'TF' AND name LIKE N'fn[_]%') AS MultiStatementTableFunctionCount;
SELECT N'PASS' AS TestResult, N'Row counts, relational calculations, valid procedures, invalid input rejection, and function results verified; temporary test rows were removed.' AS Details;
GO
