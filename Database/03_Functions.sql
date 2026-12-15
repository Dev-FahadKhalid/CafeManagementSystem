USE [CafeManagementSystem_QA_20261214];
GO

CREATE OR ALTER FUNCTION dbo.fn_CustomerOrderCount (@CustomerID INT)
RETURNS INT
AS
BEGIN
    DECLARE @Count INT;
    SELECT @Count = COUNT(*) FROM dbo.ORDER_RECORD WHERE CustomerID = @CustomerID;
    RETURN COALESCE(@Count, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_OrderBalance (@OrderID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Balance DECIMAL(12,2);
    SELECT @Balance = o.TotalAmount - COALESCE(SUM(p.Amount), 0)
    FROM dbo.ORDER_RECORD o LEFT JOIN dbo.PAYMENT p ON p.OrderID = o.OrderID
    WHERE o.OrderID = @OrderID
    GROUP BY o.TotalAmount;
    RETURN COALESCE(@Balance, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_CustomerLifetimeSpend (@CustomerID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Spend DECIMAL(12,2);
    SELECT @Spend = COALESCE(SUM(p.Amount), 0)
    FROM dbo.ORDER_RECORD o JOIN dbo.PAYMENT p ON p.OrderID = o.OrderID
    WHERE o.CustomerID = @CustomerID;
    RETURN COALESCE(@Spend, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_MenuItemIsAvailable (@MenuItemID INT)
RETURNS BIT
AS
BEGIN
    DECLARE @Available BIT;
    SELECT @Available = IsAvailable FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItemID;
    RETURN COALESCE(@Available, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_CustomerOrderHistory (@CustomerID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT o.OrderID, o.OrderDate, o.OrderStatus, o.Subtotal, o.TaxAmount, o.TotalAmount,
           COALESCE(paid.AmountPaid, 0) AS AmountPaid, o.TotalAmount - COALESCE(paid.AmountPaid, 0) AS BalanceDue
    FROM dbo.ORDER_RECORD o
    OUTER APPLY (SELECT SUM(p.Amount) AS AmountPaid FROM dbo.PAYMENT p WHERE p.OrderID = o.OrderID) paid
    WHERE o.CustomerID = @CustomerID
);
GO

CREATE OR ALTER FUNCTION dbo.fn_MenuItemSales (@FromDate DATETIME2(0), @ToDate DATETIME2(0))
RETURNS TABLE
AS
RETURN
(
    SELECT m.MenuItemID, m.ItemName, m.Category, COALESCE(SUM(d.Quantity), 0) AS UnitsSold,
           CONVERT(DECIMAL(14,2), COALESCE(SUM(d.LineTotal), 0)) AS SalesAmount
    FROM dbo.MENU_ITEM m
    LEFT JOIN dbo.ORDER_DETAIL d ON d.MenuItemID = m.MenuItemID
    LEFT JOIN dbo.ORDER_RECORD o ON o.OrderID = d.OrderID AND o.OrderDate >= @FromDate AND o.OrderDate < @ToDate
    WHERE d.OrderDetailID IS NULL OR o.OrderID IS NOT NULL
    GROUP BY m.MenuItemID, m.ItemName, m.Category
);
GO

CREATE OR ALTER FUNCTION dbo.fn_OrderPayments (@OrderID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT PaymentID, OrderID, PaymentDate, Amount, PaymentMethod, ReferenceNumber
    FROM dbo.PAYMENT WHERE OrderID = @OrderID
);
GO

CREATE OR ALTER FUNCTION dbo.fn_OrderSummary (@OrderID INT)
RETURNS @Summary TABLE
(
    OrderID INT NOT NULL,
    CustomerName NVARCHAR(121) NOT NULL,
    OrderDate DATETIME2(0) NOT NULL,
    OrderStatus NVARCHAR(20) NOT NULL,
    ItemCount INT NOT NULL,
    Subtotal DECIMAL(12,2) NOT NULL,
    TaxAmount DECIMAL(12,2) NOT NULL,
    TotalAmount DECIMAL(12,2) NOT NULL,
    AmountPaid DECIMAL(12,2) NOT NULL,
    BalanceDue DECIMAL(12,2) NOT NULL
)
AS
BEGIN
    INSERT @Summary
    SELECT o.OrderID, CONCAT(c.FirstName, N' ', c.LastName), o.OrderDate, o.OrderStatus,
           COALESCE(items.ItemCount, 0), o.Subtotal, o.TaxAmount, o.TotalAmount,
           COALESCE(payments.AmountPaid, 0), o.TotalAmount - COALESCE(payments.AmountPaid, 0)
    FROM dbo.ORDER_RECORD o
    JOIN dbo.CUSTOMER c ON c.CustomerID = o.CustomerID
    OUTER APPLY (SELECT SUM(d.Quantity) AS ItemCount FROM dbo.ORDER_DETAIL d WHERE d.OrderID = o.OrderID) items
    OUTER APPLY (SELECT SUM(p.Amount) AS AmountPaid FROM dbo.PAYMENT p WHERE p.OrderID = o.OrderID) payments
    WHERE o.OrderID = @OrderID;
    RETURN;
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_CustomerBalances ()
RETURNS @Balances TABLE
(
    CustomerID INT NOT NULL,
    CustomerName NVARCHAR(121) NOT NULL,
    OrderCount INT NOT NULL,
    OpenBalance DECIMAL(14,2) NOT NULL,
    LifetimePaid DECIMAL(14,2) NOT NULL
)
AS
BEGIN
    INSERT @Balances
    SELECT c.CustomerID, CONCAT(c.FirstName, N' ', c.LastName), COUNT(o.OrderID),
           CONVERT(DECIMAL(14,2), COALESCE(SUM(CASE WHEN o.OrderStatus <> N'Cancelled'
               THEN o.TotalAmount - COALESCE(p.AmountPaid, 0) ELSE 0 END), 0)),
           CONVERT(DECIMAL(14,2), COALESCE(SUM(p.AmountPaid), 0))
    FROM dbo.CUSTOMER c
    LEFT JOIN dbo.ORDER_RECORD o ON o.CustomerID = c.CustomerID
    OUTER APPLY (SELECT SUM(py.Amount) AS AmountPaid FROM dbo.PAYMENT py WHERE py.OrderID = o.OrderID) p
    GROUP BY c.CustomerID, c.FirstName, c.LastName;
    RETURN;
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_MenuAvailabilityReport ()
RETURNS @Availability TABLE
(
    MenuItemID INT NOT NULL,
    ItemName NVARCHAR(100) NOT NULL,
    Category NVARCHAR(40) NOT NULL,
    Price DECIMAL(10,2) NOT NULL,
    IsAvailable BIT NOT NULL,
    LifetimeUnitsSold INT NOT NULL
)
AS
BEGIN
    INSERT @Availability
    SELECT m.MenuItemID, m.ItemName, m.Category, m.Price, m.IsAvailable,
           COALESCE(SUM(d.Quantity), 0)
    FROM dbo.MENU_ITEM m
    LEFT JOIN dbo.ORDER_DETAIL d ON d.MenuItemID = m.MenuItemID
    GROUP BY m.MenuItemID, m.ItemName, m.Category, m.Price, m.IsAvailable;
    RETURN;
END;
GO
