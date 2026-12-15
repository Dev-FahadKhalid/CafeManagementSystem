USE [CafeManagementSystem_QA_20261214];
GO

CREATE OR ALTER PROCEDURE dbo.usp_Customer_Create
    @FirstName NVARCHAR(60), @LastName NVARCHAR(60), @Email NVARCHAR(254),
    @PhoneNumber NVARCHAR(25) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@LastName)), N'') IS NULL
        THROW 51001, 'Customer first and last names are required.', 1;
    IF NULLIF(LTRIM(RTRIM(@Email)), N'') IS NULL OR @Email NOT LIKE N'%_@_%._%'
        THROW 51002, 'A valid customer email address is required.', 1;
    IF @PhoneNumber IS NOT NULL AND LEN(LTRIM(RTRIM(@PhoneNumber))) < 7
        THROW 51003, 'Phone number must contain at least seven characters.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CUSTOMER WHERE Email = @Email)
        THROW 51004, 'A customer with this email already exists.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.CUSTOMER (FirstName, LastName, Email) VALUES (LTRIM(RTRIM(@FirstName)), LTRIM(RTRIM(@LastName)), LTRIM(RTRIM(@Email)));
        DECLARE @CustomerID INT = CONVERT(INT, SCOPE_IDENTITY());
        IF @PhoneNumber IS NOT NULL
            INSERT dbo.CUSTOMER_PHONE (CustomerID, PhoneNumber) VALUES (@CustomerID, LTRIM(RTRIM(@PhoneNumber)));
        COMMIT;
        SELECT @CustomerID AS CustomerID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Customer_Update
    @CustomerID INT, @FirstName NVARCHAR(60), @LastName NVARCHAR(60), @Email NVARCHAR(254),
    @PhoneNumber NVARCHAR(25) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @CustomerID <= 0 OR NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@LastName)), N'') IS NULL
        THROW 51005, 'A valid customer ID, first name, and last name are required.', 1;
    IF NULLIF(LTRIM(RTRIM(@Email)), N'') IS NULL OR @Email NOT LIKE N'%_@_%._%'
        THROW 51002, 'A valid customer email address is required.', 1;
    IF @PhoneNumber IS NOT NULL AND LEN(LTRIM(RTRIM(@PhoneNumber))) < 7
        THROW 51003, 'Phone number must contain at least seven characters.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER WHERE CustomerID = @CustomerID)
        THROW 51006, 'Customer was not found.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CUSTOMER WHERE Email = @Email AND CustomerID <> @CustomerID)
        THROW 51004, 'A customer with this email already exists.', 1;
    IF @PhoneNumber IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.CUSTOMER_PHONE WHERE PhoneNumber = @PhoneNumber AND CustomerID <> @CustomerID)
        THROW 51007, 'This phone number is already assigned to another customer.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.CUSTOMER SET FirstName = LTRIM(RTRIM(@FirstName)), LastName = LTRIM(RTRIM(@LastName)), Email = LTRIM(RTRIM(@Email))
        WHERE CustomerID = @CustomerID;
        DECLARE @PhoneID INT =
            (SELECT TOP (1) CustomerPhoneID FROM dbo.CUSTOMER_PHONE WITH (UPDLOCK, HOLDLOCK)
             WHERE CustomerID = @CustomerID AND IsPrimary = 1 ORDER BY CustomerPhoneID);
        IF @PhoneNumber IS NULL
        BEGIN
            IF @PhoneID IS NOT NULL DELETE dbo.CUSTOMER_PHONE WHERE CustomerPhoneID = @PhoneID;
        END
        ELSE IF @PhoneID IS NOT NULL
            UPDATE dbo.CUSTOMER_PHONE SET PhoneNumber = LTRIM(RTRIM(@PhoneNumber)) WHERE CustomerPhoneID = @PhoneID;
        ELSE
        BEGIN
            DECLARE @OtherPhoneID INT =
                (SELECT TOP (1) CustomerPhoneID FROM dbo.CUSTOMER_PHONE WITH (UPDLOCK, HOLDLOCK)
                 WHERE CustomerID = @CustomerID ORDER BY CustomerPhoneID);
            IF @OtherPhoneID IS NOT NULL
                UPDATE dbo.CUSTOMER_PHONE SET PhoneNumber = LTRIM(RTRIM(@PhoneNumber)), IsPrimary = 1 WHERE CustomerPhoneID = @OtherPhoneID;
            ELSE
                INSERT dbo.CUSTOMER_PHONE (CustomerID, PhoneNumber) VALUES (@CustomerID, LTRIM(RTRIM(@PhoneNumber)));
        END;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Customer_Delete @CustomerID INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER WHERE CustomerID = @CustomerID)
        THROW 51006, 'Customer was not found.', 1;
    UPDATE dbo.CUSTOMER SET IsActive = 0 WHERE CustomerID = @CustomerID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Customer_Get @CustomerID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.CustomerID, c.FirstName, c.LastName, c.Email, c.IsActive,
           (SELECT TOP (1) p.PhoneNumber FROM dbo.CUSTOMER_PHONE p WHERE p.CustomerID = c.CustomerID ORDER BY p.IsPrimary DESC, p.CustomerPhoneID) AS PhoneNumber
    FROM dbo.CUSTOMER c WHERE c.CustomerID = @CustomerID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Customer_Search @SearchTerm NVARCHAR(120) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Pattern NVARCHAR(122) = N'%' + COALESCE(@SearchTerm, N'') + N'%';
    SELECT c.CustomerID, c.FirstName, c.LastName, c.Email, c.IsActive,
           (SELECT TOP (1) p.PhoneNumber FROM dbo.CUSTOMER_PHONE p WHERE p.CustomerID = c.CustomerID ORDER BY p.IsPrimary DESC, p.CustomerPhoneID) AS PhoneNumber
    FROM dbo.CUSTOMER c
    WHERE c.FirstName LIKE @Pattern OR c.LastName LIKE @Pattern OR c.Email LIKE @Pattern
       OR EXISTS (SELECT 1 FROM dbo.CUSTOMER_PHONE p WHERE p.CustomerID = c.CustomerID AND p.PhoneNumber LIKE @Pattern)
    ORDER BY c.LastName, c.FirstName;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MenuItem_Create
    @ItemName NVARCHAR(100), @Category NVARCHAR(40), @Description NVARCHAR(300) = NULL, @Price DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;
    IF NULLIF(LTRIM(RTRIM(@ItemName)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@Category)), N'') IS NULL OR @Price IS NULL OR @Price <= 0
        THROW 51010, 'Item name, category, and a positive price are required.', 1;
    IF EXISTS (SELECT 1 FROM dbo.MENU_ITEM WHERE ItemName = @ItemName)
        THROW 51011, 'A menu item with this name already exists.', 1;
    INSERT dbo.MENU_ITEM (ItemName, Category, Description, Price) VALUES (LTRIM(RTRIM(@ItemName)), LTRIM(RTRIM(@Category)), NULLIF(LTRIM(RTRIM(@Description)), N''), @Price);
    SELECT CONVERT(INT, SCOPE_IDENTITY()) AS MenuItemID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MenuItem_Update
    @MenuItemID INT, @ItemName NVARCHAR(100), @Category NVARCHAR(40), @Description NVARCHAR(300) = NULL,
    @Price DECIMAL(10,2), @IsAvailable BIT
AS
BEGIN
    SET NOCOUNT ON;
    IF @MenuItemID <= 0 OR NULLIF(LTRIM(RTRIM(@ItemName)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@Category)), N'') IS NULL OR @Price IS NULL OR @Price <= 0
        THROW 51010, 'A valid item ID, name, category, and positive price are required.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItemID)
        THROW 51012, 'Menu item was not found.', 1;
    IF EXISTS (SELECT 1 FROM dbo.MENU_ITEM WHERE ItemName = @ItemName AND MenuItemID <> @MenuItemID)
        THROW 51011, 'A menu item with this name already exists.', 1;
    UPDATE dbo.MENU_ITEM
    SET ItemName = LTRIM(RTRIM(@ItemName)), Category = LTRIM(RTRIM(@Category)),
        Description = NULLIF(LTRIM(RTRIM(@Description)), N''), Price = @Price, IsAvailable = @IsAvailable
    WHERE MenuItemID = @MenuItemID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MenuItem_Delete @MenuItemID INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItemID)
        THROW 51012, 'Menu item was not found.', 1;
    UPDATE dbo.MENU_ITEM SET IsAvailable = 0 WHERE MenuItemID = @MenuItemID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MenuItem_Get @MenuItemID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT MenuItemID, ItemName, Category, Description, Price, IsAvailable
    FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItemID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MenuItem_Search @SearchTerm NVARCHAR(120) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Pattern NVARCHAR(122) = N'%' + COALESCE(@SearchTerm, N'') + N'%';
    SELECT MenuItemID, ItemName, Category, Description, Price, IsAvailable
    FROM dbo.MENU_ITEM
    WHERE ItemName LIKE @Pattern OR Category LIKE @Pattern OR COALESCE(Description, N'') LIKE @Pattern
    ORDER BY Category, ItemName;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Order_Create
    @CustomerID INT, @UserID INT, @MenuItemID INT, @Quantity INT, @TaxRate DECIMAL(5,4) = 0.0800
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Quantity NOT BETWEEN 1 AND 1000 OR @Quantity IS NULL OR @TaxRate NOT BETWEEN 0 AND 0.2500 OR @TaxRate IS NULL
        THROW 51020, 'Quantity must be 1-1000 and tax rate must be between 0 and 25 percent.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER WITH (UPDLOCK, HOLDLOCK) WHERE CustomerID = @CustomerID AND IsActive = 1)
            THROW 51021, 'Active customer was not found.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.USER_ACCOUNT WHERE UserID = @UserID AND IsActive = 1)
            THROW 51022, 'Active staff account was not found.', 1;
        DECLARE @Price DECIMAL(10,2);
        SELECT @Price = Price FROM dbo.MENU_ITEM WITH (UPDLOCK, HOLDLOCK) WHERE MenuItemID = @MenuItemID AND IsAvailable = 1;
        IF @Price IS NULL THROW 51023, 'Available menu item was not found.', 1;
        INSERT dbo.ORDER_RECORD (CustomerID, UserID, OrderStatus) VALUES (@CustomerID, @UserID, N'Open');
        DECLARE @OrderID INT = CONVERT(INT, SCOPE_IDENTITY());
        INSERT dbo.ORDER_DETAIL (OrderID, MenuItemID, Quantity, UnitPrice) VALUES (@OrderID, @MenuItemID, @Quantity, @Price);
        DECLARE @Subtotal DECIMAL(12,2) = CONVERT(DECIMAL(12,2), @Price * @Quantity);
        UPDATE dbo.ORDER_RECORD SET Subtotal = @Subtotal, TaxAmount = CONVERT(DECIMAL(12,2), ROUND(@Subtotal * @TaxRate, 2)) WHERE OrderID = @OrderID;
        COMMIT;
        SELECT OrderID, Subtotal, TaxAmount, TotalAmount FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Order_AddDetail
    @OrderID INT, @MenuItemID INT, @Quantity INT, @TaxRate DECIMAL(5,4) = 0.0800
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Quantity NOT BETWEEN 1 AND 1000 OR @Quantity IS NULL OR @TaxRate NOT BETWEEN 0 AND 0.2500 OR @TaxRate IS NULL
        THROW 51020, 'Quantity must be 1-1000 and tax rate must be between 0 and 25 percent.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM dbo.ORDER_RECORD WITH (UPDLOCK, HOLDLOCK) WHERE OrderID = @OrderID AND OrderStatus = N'Open')
            THROW 51024, 'An open order was not found.', 1;
        DECLARE @Price DECIMAL(10,2);
        SELECT @Price = Price FROM dbo.MENU_ITEM WITH (UPDLOCK, HOLDLOCK) WHERE MenuItemID = @MenuItemID AND IsAvailable = 1;
        IF @Price IS NULL THROW 51023, 'Available menu item was not found.', 1;
        IF EXISTS (SELECT 1 FROM dbo.ORDER_DETAIL WHERE OrderID = @OrderID AND MenuItemID = @MenuItemID)
            UPDATE dbo.ORDER_DETAIL SET Quantity = Quantity + @Quantity WHERE OrderID = @OrderID AND MenuItemID = @MenuItemID;
        ELSE
            INSERT dbo.ORDER_DETAIL (OrderID, MenuItemID, Quantity, UnitPrice) VALUES (@OrderID, @MenuItemID, @Quantity, @Price);
        DECLARE @Subtotal DECIMAL(12,2) = (SELECT SUM(LineTotal) FROM dbo.ORDER_DETAIL WHERE OrderID = @OrderID);
        UPDATE dbo.ORDER_RECORD SET Subtotal = @Subtotal, TaxAmount = CONVERT(DECIMAL(12,2), ROUND(@Subtotal * @TaxRate, 2)) WHERE OrderID = @OrderID;
        COMMIT;
        SELECT OrderID, Subtotal, TaxAmount, TotalAmount FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Order_Search @SearchTerm NVARCHAR(120) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Pattern NVARCHAR(122) = N'%' + COALESCE(@SearchTerm, N'') + N'%';
    SELECT o.OrderID, o.OrderDate, o.OrderStatus, o.Subtotal, o.TaxAmount, o.TotalAmount,
           c.CustomerID, CONCAT(c.FirstName, N' ', c.LastName) AS CustomerName, c.Email,
           COALESCE(paid.AmountPaid, 0) AS AmountPaid, o.TotalAmount - COALESCE(paid.AmountPaid, 0) AS BalanceDue
    FROM dbo.ORDER_RECORD o
    JOIN dbo.CUSTOMER c ON c.CustomerID = o.CustomerID
    OUTER APPLY (SELECT SUM(p.Amount) AS AmountPaid FROM dbo.PAYMENT p WHERE p.OrderID = o.OrderID) paid
    WHERE CONVERT(NVARCHAR(20), o.OrderID) LIKE @Pattern OR c.FirstName LIKE @Pattern
       OR c.LastName LIKE @Pattern OR c.Email LIKE @Pattern OR o.OrderStatus LIKE @Pattern
    ORDER BY o.OrderDate DESC, o.OrderID DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Order_Get @OrderID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT o.OrderID, o.OrderDate, o.OrderStatus, o.Subtotal, o.TaxAmount, o.TotalAmount,
           c.CustomerID, CONCAT(c.FirstName, N' ', c.LastName) AS CustomerName,
           d.OrderDetailID, d.MenuItemID, m.ItemName, d.Quantity, d.UnitPrice, d.LineTotal
    FROM dbo.ORDER_RECORD o
    JOIN dbo.CUSTOMER c ON c.CustomerID = o.CustomerID
    LEFT JOIN dbo.ORDER_DETAIL d ON d.OrderID = o.OrderID
    LEFT JOIN dbo.MENU_ITEM m ON m.MenuItemID = d.MenuItemID
    WHERE o.OrderID = @OrderID
    ORDER BY d.OrderDetailID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Payment_Record
    @OrderID INT, @Amount DECIMAL(12,2), @PaymentMethod NVARCHAR(20), @ReferenceNumber NVARCHAR(80) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Amount IS NULL OR @Amount <= 0 OR @PaymentMethod IS NULL OR @PaymentMethod NOT IN (N'Cash', N'Card', N'Mobile', N'Other')
        THROW 51030, 'Payment amount must be positive and method must be Cash, Card, Mobile, or Other.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @Total DECIMAL(12,2), @Paid DECIMAL(12,2), @Status NVARCHAR(20);
        SELECT @Total = TotalAmount, @Status = OrderStatus
        FROM dbo.ORDER_RECORD WITH (UPDLOCK, HOLDLOCK) WHERE OrderID = @OrderID;
        IF @Total IS NULL THROW 51031, 'Order was not found.', 1;
        IF @Status = N'Cancelled' THROW 51032, 'Payments cannot be recorded for a cancelled order.', 1;
        SELECT @Paid = COALESCE(SUM(Amount), 0) FROM dbo.PAYMENT WITH (UPDLOCK, HOLDLOCK) WHERE OrderID = @OrderID;
        IF @Amount > @Total - @Paid
            THROW 51033, 'Payment exceeds the outstanding order balance.', 1;
        INSERT dbo.PAYMENT (OrderID, Amount, PaymentMethod, ReferenceNumber)
        VALUES (@OrderID, @Amount, @PaymentMethod, NULLIF(LTRIM(RTRIM(@ReferenceNumber)), N''));
        SET @Paid += @Amount;
        IF @Paid >= @Total UPDATE dbo.ORDER_RECORD SET OrderStatus = N'Paid' WHERE OrderID = @OrderID;
        COMMIT;
        SELECT PaymentID, OrderID, Amount, PaymentMethod, PaymentDate FROM dbo.PAYMENT WHERE PaymentID = SCOPE_IDENTITY();
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Payment_History @OrderID INT = NULL, @SearchTerm NVARCHAR(120) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Pattern NVARCHAR(122) = N'%' + COALESCE(@SearchTerm, N'') + N'%';
    SELECT p.PaymentID, p.OrderID, p.PaymentDate, p.Amount, p.PaymentMethod, p.ReferenceNumber,
           CONCAT(c.FirstName, N' ', c.LastName) AS CustomerName, o.TotalAmount
    FROM dbo.PAYMENT p
    JOIN dbo.ORDER_RECORD o ON o.OrderID = p.OrderID
    JOIN dbo.CUSTOMER c ON c.CustomerID = o.CustomerID
    WHERE (@OrderID IS NULL OR p.OrderID = @OrderID)
      AND (CONVERT(NVARCHAR(20), p.PaymentID) LIKE @Pattern OR CONVERT(NVARCHAR(20), p.OrderID) LIKE @Pattern
           OR p.PaymentMethod LIKE @Pattern OR COALESCE(p.ReferenceNumber, N'') LIKE @Pattern OR c.FirstName LIKE @Pattern OR c.LastName LIKE @Pattern)
    ORDER BY p.PaymentDate DESC, p.PaymentID DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Dashboard_Get
AS
BEGIN
    SET NOCOUNT ON;
    SELECT (SELECT COUNT(*) FROM dbo.CUSTOMER WHERE IsActive = 1) AS ActiveCustomers,
           (SELECT COUNT(*) FROM dbo.MENU_ITEM WHERE IsAvailable = 1) AS AvailableMenuItems,
           (SELECT COUNT(*) FROM dbo.ORDER_RECORD WHERE OrderStatus = N'Open') AS OpenOrders,
           (SELECT COUNT(*) FROM dbo.ORDER_RECORD WHERE CONVERT(date, OrderDate) = CONVERT(date, SYSUTCDATETIME())) AS OrdersToday,
           (SELECT COALESCE(SUM(Amount), 0) FROM dbo.PAYMENT WHERE CONVERT(date, PaymentDate) = CONVERT(date, SYSUTCDATETIME())) AS PaymentsToday;
END;
GO
