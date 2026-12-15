SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

IF DB_ID(N'CafeManagementSystem_QA_20261214') IS NULL
BEGIN
    EXEC(N'CREATE DATABASE [CafeManagementSystem_QA_20261214]');
END;
GO

USE [CafeManagementSystem_QA_20261214];
GO

IF OBJECT_ID(N'dbo.USER_ACCOUNT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.USER_ACCOUNT
    (
        UserID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_USER_ACCOUNT PRIMARY KEY,
        Username NVARCHAR(50) NOT NULL,
        DisplayName NVARCHAR(100) NOT NULL,
        RoleName NVARCHAR(20) NOT NULL CONSTRAINT DF_USER_ACCOUNT_Role DEFAULT N'Staff',
        IsActive BIT NOT NULL CONSTRAINT DF_USER_ACCOUNT_IsActive DEFAULT (1),
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_USER_ACCOUNT_CreatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_USER_ACCOUNT_Username UNIQUE (Username),
        CONSTRAINT CK_USER_ACCOUNT_Role CHECK (RoleName IN (N'Admin', N'Manager', N'Staff'))
    );
END;
GO

IF OBJECT_ID(N'dbo.CUSTOMER', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CUSTOMER
    (
        CustomerID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CUSTOMER PRIMARY KEY,
        FirstName NVARCHAR(60) NOT NULL,
        LastName NVARCHAR(60) NOT NULL,
        Email NVARCHAR(254) NOT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_CUSTOMER_CreatedAt DEFAULT SYSUTCDATETIME(),
        IsActive BIT NOT NULL CONSTRAINT DF_CUSTOMER_IsActive DEFAULT (1),
        CONSTRAINT UQ_CUSTOMER_Email UNIQUE (Email),
        CONSTRAINT CK_CUSTOMER_FirstName CHECK (LEN(LTRIM(RTRIM(FirstName))) > 0),
        CONSTRAINT CK_CUSTOMER_LastName CHECK (LEN(LTRIM(RTRIM(LastName))) > 0)
    );
END;
GO

IF OBJECT_ID(N'dbo.CUSTOMER_PHONE', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CUSTOMER_PHONE
    (
        CustomerPhoneID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CUSTOMER_PHONE PRIMARY KEY,
        CustomerID INT NOT NULL,
        PhoneNumber NVARCHAR(25) NOT NULL,
        PhoneType NVARCHAR(20) NOT NULL CONSTRAINT DF_CUSTOMER_PHONE_Type DEFAULT N'Mobile',
        IsPrimary BIT NOT NULL CONSTRAINT DF_CUSTOMER_PHONE_IsPrimary DEFAULT (1),
        CONSTRAINT FK_CUSTOMER_PHONE_CUSTOMER FOREIGN KEY (CustomerID) REFERENCES dbo.CUSTOMER(CustomerID),
        CONSTRAINT UQ_CUSTOMER_PHONE_Number UNIQUE (PhoneNumber),
        CONSTRAINT CK_CUSTOMER_PHONE_Type CHECK (PhoneType IN (N'Mobile', N'Home', N'Work')),
        CONSTRAINT CK_CUSTOMER_PHONE_Number CHECK (LEN(LTRIM(RTRIM(PhoneNumber))) >= 7)
    );
END;
GO

IF OBJECT_ID(N'dbo.MENU_ITEM', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MENU_ITEM
    (
        MenuItemID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MENU_ITEM PRIMARY KEY,
        ItemName NVARCHAR(100) NOT NULL,
        Category NVARCHAR(40) NOT NULL,
        Description NVARCHAR(300) NULL,
        Price DECIMAL(10,2) NOT NULL,
        IsAvailable BIT NOT NULL CONSTRAINT DF_MENU_ITEM_IsAvailable DEFAULT (1),
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_MENU_ITEM_CreatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_MENU_ITEM_ItemName UNIQUE (ItemName),
        CONSTRAINT CK_MENU_ITEM_Price CHECK (Price > 0),
        CONSTRAINT CK_MENU_ITEM_Category CHECK (LEN(LTRIM(RTRIM(Category))) > 0)
    );
END;
GO

IF OBJECT_ID(N'dbo.ORDER_RECORD', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ORDER_RECORD
    (
        OrderID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ORDER_RECORD PRIMARY KEY,
        CustomerID INT NOT NULL,
        UserID INT NOT NULL,
        OrderDate DATETIME2(0) NOT NULL CONSTRAINT DF_ORDER_RECORD_OrderDate DEFAULT SYSUTCDATETIME(),
        OrderStatus NVARCHAR(20) NOT NULL CONSTRAINT DF_ORDER_RECORD_Status DEFAULT N'Open',
        Subtotal DECIMAL(12,2) NOT NULL CONSTRAINT DF_ORDER_RECORD_Subtotal DEFAULT (0),
        TaxAmount DECIMAL(12,2) NOT NULL CONSTRAINT DF_ORDER_RECORD_Tax DEFAULT (0),
        TotalAmount AS (Subtotal + TaxAmount) PERSISTED,
        OrderSourceKey NVARCHAR(50) NULL,
        CONSTRAINT FK_ORDER_RECORD_CUSTOMER FOREIGN KEY (CustomerID) REFERENCES dbo.CUSTOMER(CustomerID),
        CONSTRAINT FK_ORDER_RECORD_USER FOREIGN KEY (UserID) REFERENCES dbo.USER_ACCOUNT(UserID),
        CONSTRAINT CK_ORDER_RECORD_Status CHECK (OrderStatus IN (N'Open', N'Paid', N'Cancelled')),
        CONSTRAINT CK_ORDER_RECORD_Amounts CHECK (Subtotal >= 0 AND TaxAmount >= 0)
    );
END;
GO

IF OBJECT_ID(N'dbo.ORDER_DETAIL', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ORDER_DETAIL
    (
        OrderDetailID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ORDER_DETAIL PRIMARY KEY,
        OrderID INT NOT NULL,
        MenuItemID INT NOT NULL,
        Quantity INT NOT NULL,
        UnitPrice DECIMAL(10,2) NOT NULL,
        LineTotal AS (CONVERT(DECIMAL(12,2), Quantity * UnitPrice)) PERSISTED,
        CONSTRAINT FK_ORDER_DETAIL_ORDER FOREIGN KEY (OrderID) REFERENCES dbo.ORDER_RECORD(OrderID),
        CONSTRAINT FK_ORDER_DETAIL_MENU FOREIGN KEY (MenuItemID) REFERENCES dbo.MENU_ITEM(MenuItemID),
        CONSTRAINT UQ_ORDER_DETAIL_Order_Menu UNIQUE (OrderID, MenuItemID),
        CONSTRAINT CK_ORDER_DETAIL_Quantity CHECK (Quantity BETWEEN 1 AND 1000),
        CONSTRAINT CK_ORDER_DETAIL_UnitPrice CHECK (UnitPrice > 0)
    );
END;
GO

IF OBJECT_ID(N'dbo.PAYMENT', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.PAYMENT
    (
        PaymentID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PAYMENT PRIMARY KEY,
        OrderID INT NOT NULL,
        PaymentDate DATETIME2(0) NOT NULL CONSTRAINT DF_PAYMENT_Date DEFAULT SYSUTCDATETIME(),
        Amount DECIMAL(12,2) NOT NULL,
        PaymentMethod NVARCHAR(20) NOT NULL,
        ReferenceNumber NVARCHAR(80) NULL,
        CONSTRAINT FK_PAYMENT_ORDER FOREIGN KEY (OrderID) REFERENCES dbo.ORDER_RECORD(OrderID),
        CONSTRAINT CK_PAYMENT_Amount CHECK (Amount > 0),
        CONSTRAINT CK_PAYMENT_Method CHECK (PaymentMethod IN (N'Cash', N'Card', N'Mobile', N'Other'))
    );
END;
GO

IF EXISTS
(
    SELECT 1 FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'dbo.PAYMENT') AND name = N'UQ_PAYMENT_Reference'
)
    ALTER TABLE dbo.PAYMENT DROP CONSTRAINT UQ_PAYMENT_Reference;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.CUSTOMER_PHONE') AND name = N'IX_CUSTOMER_PHONE_CustomerID')
    CREATE INDEX IX_CUSTOMER_PHONE_CustomerID ON dbo.CUSTOMER_PHONE(CustomerID);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.CUSTOMER_PHONE') AND name = N'UX_CUSTOMER_PHONE_Primary')
    CREATE UNIQUE INDEX UX_CUSTOMER_PHONE_Primary ON dbo.CUSTOMER_PHONE(CustomerID) WHERE IsPrimary = 1;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.ORDER_RECORD') AND name = N'IX_ORDER_RECORD_Customer_Date')
    CREATE INDEX IX_ORDER_RECORD_Customer_Date ON dbo.ORDER_RECORD(CustomerID, OrderDate DESC) INCLUDE (OrderStatus, TotalAmount);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.ORDER_RECORD') AND name = N'UX_ORDER_RECORD_SourceKey')
    CREATE UNIQUE INDEX UX_ORDER_RECORD_SourceKey ON dbo.ORDER_RECORD(OrderSourceKey) WHERE OrderSourceKey IS NOT NULL;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.ORDER_DETAIL') AND name = N'IX_ORDER_DETAIL_MenuItemID')
    CREATE INDEX IX_ORDER_DETAIL_MenuItemID ON dbo.ORDER_DETAIL(MenuItemID) INCLUDE (Quantity, UnitPrice);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.PAYMENT') AND name = N'IX_PAYMENT_Order_Date')
    CREATE INDEX IX_PAYMENT_Order_Date ON dbo.PAYMENT(OrderID, PaymentDate DESC) INCLUDE (Amount, PaymentMethod);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.PAYMENT') AND name = N'UX_PAYMENT_ReferenceNumber')
    CREATE UNIQUE INDEX UX_PAYMENT_ReferenceNumber ON dbo.PAYMENT(ReferenceNumber) WHERE ReferenceNumber IS NOT NULL;
GO

INSERT dbo.USER_ACCOUNT (Username, DisplayName, RoleName)
SELECT v.Username, v.DisplayName, v.RoleName
FROM (VALUES
    (N'seed.staff01', N'Seed Staff 01', N'Manager'), (N'seed.staff02', N'Seed Staff 02', N'Staff'),
    (N'seed.staff03', N'Seed Staff 03', N'Staff'), (N'seed.staff04', N'Seed Staff 04', N'Staff'),
    (N'seed.staff05', N'Seed Staff 05', N'Staff'), (N'seed.staff06', N'Seed Staff 06', N'Staff'),
    (N'seed.staff07', N'Seed Staff 07', N'Staff'), (N'seed.staff08', N'Seed Staff 08', N'Staff'),
    (N'seed.staff09', N'Seed Staff 09', N'Staff'), (N'seed.staff10', N'Seed Staff 10', N'Staff'),
    (N'seed.staff11', N'Seed Staff 11', N'Staff'), (N'seed.staff12', N'Seed Staff 12', N'Staff'),
    (N'seed.staff13', N'Seed Staff 13', N'Staff'), (N'seed.staff14', N'Seed Staff 14', N'Staff'),
    (N'seed.staff15', N'Seed Staff 15', N'Staff'), (N'seed.staff16', N'Seed Staff 16', N'Staff'),
    (N'seed.staff17', N'Seed Staff 17', N'Staff'), (N'seed.staff18', N'Seed Staff 18', N'Staff'),
    (N'seed.staff19', N'Seed Staff 19', N'Staff'), (N'seed.staff20', N'Seed Staff 20', N'Staff')
) v(Username, DisplayName, RoleName)
WHERE NOT EXISTS (SELECT 1 FROM dbo.USER_ACCOUNT u WHERE u.Username = v.Username);
GO

INSERT dbo.CUSTOMER (FirstName, LastName, Email)
SELECT v.FirstName, v.LastName, v.Email
FROM (VALUES
    (N'Avery',N'Parker',N'customer01@example.test'),(N'Jordan',N'Lee',N'customer02@example.test'),
    (N'Riley',N'Patel',N'customer03@example.test'),(N'Casey',N'Nguyen',N'customer04@example.test'),
    (N'Morgan',N'Rivera',N'customer05@example.test'),(N'Taylor',N'Kim',N'customer06@example.test'),
    (N'Quinn',N'Brown',N'customer07@example.test'),(N'Jamie',N'Wilson',N'customer08@example.test'),
    (N'Alex',N'Garcia',N'customer09@example.test'),(N'Drew',N'Martin',N'customer10@example.test'),
    (N'Skyler',N'Clark',N'customer11@example.test'),(N'Peyton',N'Lewis',N'customer12@example.test'),
    (N'Robin',N'Walker',N'customer13@example.test'),(N'Kendall',N'Hall',N'customer14@example.test'),
    (N'Emerson',N'Young',N'customer15@example.test'),(N'Finley',N'Allen',N'customer16@example.test'),
    (N'Reese',N'King',N'customer17@example.test'),(N'Rowan',N'Wright',N'customer18@example.test'),
    (N'Blake',N'Scott',N'customer19@example.test'),(N'Harper',N'Green',N'customer20@example.test')
) v(FirstName, LastName, Email)
WHERE NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER c WHERE c.Email = v.Email);
GO

INSERT dbo.CUSTOMER_PHONE (CustomerID, PhoneNumber, PhoneType)
SELECT c.CustomerID, v.PhoneNumber, N'Mobile'
FROM (VALUES
    (N'customer01@example.test',N'+1-202-555-0101'),(N'customer02@example.test',N'+1-202-555-0102'),
    (N'customer03@example.test',N'+1-202-555-0103'),(N'customer04@example.test',N'+1-202-555-0104'),
    (N'customer05@example.test',N'+1-202-555-0105'),(N'customer06@example.test',N'+1-202-555-0106'),
    (N'customer07@example.test',N'+1-202-555-0107'),(N'customer08@example.test',N'+1-202-555-0108'),
    (N'customer09@example.test',N'+1-202-555-0109'),(N'customer10@example.test',N'+1-202-555-0110'),
    (N'customer11@example.test',N'+1-202-555-0111'),(N'customer12@example.test',N'+1-202-555-0112'),
    (N'customer13@example.test',N'+1-202-555-0113'),(N'customer14@example.test',N'+1-202-555-0114'),
    (N'customer15@example.test',N'+1-202-555-0115'),(N'customer16@example.test',N'+1-202-555-0116'),
    (N'customer17@example.test',N'+1-202-555-0117'),(N'customer18@example.test',N'+1-202-555-0118'),
    (N'customer19@example.test',N'+1-202-555-0119'),(N'customer20@example.test',N'+1-202-555-0120')
) v(Email, PhoneNumber)
JOIN dbo.CUSTOMER c ON c.Email = v.Email
WHERE NOT EXISTS (SELECT 1 FROM dbo.CUSTOMER_PHONE p WHERE p.PhoneNumber = v.PhoneNumber);
GO

INSERT dbo.MENU_ITEM (ItemName, Category, Description, Price)
SELECT v.ItemName, v.Category, v.Description, v.Price
FROM (VALUES
    (N'Espresso',N'Coffee',N'Single-shot espresso',2.50),(N'Americano',N'Coffee',N'Espresso with hot water',3.25),
    (N'Cappuccino',N'Coffee',N'Espresso with steamed milk foam',4.25),(N'Latte',N'Coffee',N'Espresso with steamed milk',4.50),
    (N'Mocha',N'Coffee',N'Chocolate espresso with milk',4.95),(N'Cold Brew',N'Coffee',N'Slow-steeped chilled coffee',4.00),
    (N'Matcha Latte',N'Tea',N'Green tea with steamed milk',4.75),(N'English Breakfast Tea',N'Tea',N'Black tea',3.00),
    (N'Chai Latte',N'Tea',N'Spiced tea with steamed milk',4.25),(N'Hot Chocolate',N'Beverage',N'Rich cocoa and milk',3.95),
    (N'Blueberry Muffin',N'Bakery',N'Blueberry muffin',3.25),(N'Croissant',N'Bakery',N'Butter croissant',3.50),
    (N'Banana Bread',N'Bakery',N'Slice of banana bread',3.75),(N'Chocolate Cookie',N'Bakery',N'Chocolate chip cookie',2.25),
    (N'Bagel and Cream Cheese',N'Bakery',N'Toasted bagel with cream cheese',4.25),(N'Avocado Toast',N'Food',N'Avocado on sourdough toast',7.50),
    (N'Grilled Cheese',N'Food',N'Cheddar grilled on sourdough',6.95),(N'Garden Salad',N'Food',N'Seasonal greens and vegetables',8.25),
    (N'Orange Juice',N'Beverage',N'Fresh orange juice',3.50),(N'Sparkling Water',N'Beverage',N'Chilled sparkling water',2.00)
) v(ItemName, Category, Description, Price)
WHERE NOT EXISTS (SELECT 1 FROM dbo.MENU_ITEM m WHERE m.ItemName = v.ItemName);
GO

DECLARE @SeedOrders TABLE
(
    SeedKey NVARCHAR(50) NOT NULL PRIMARY KEY,
    CustomerEmail NVARCHAR(254) NOT NULL,
    Username NVARCHAR(50) NOT NULL,
    ItemName NVARCHAR(100) NOT NULL,
    Quantity INT NOT NULL,
    OrderedAt DATETIME2(0) NOT NULL
);
INSERT @SeedOrders (SeedKey, CustomerEmail, Username, ItemName, Quantity, OrderedAt)
VALUES
 (N'seed-order-001',N'customer01@example.test',N'seed.staff01',N'Latte',2,'2025-01-02T09:10:00'),
 (N'seed-order-002',N'customer02@example.test',N'seed.staff02',N'Croissant',1,'2025-01-03T10:20:00'),
 (N'seed-order-003',N'customer03@example.test',N'seed.staff03',N'Americano',1,'2025-01-04T11:30:00'),
 (N'seed-order-004',N'customer04@example.test',N'seed.staff04',N'Avocado Toast',1,'2025-01-05T12:40:00'),
 (N'seed-order-005',N'customer05@example.test',N'seed.staff05',N'Mocha',2,'2025-01-06T13:50:00'),
 (N'seed-order-006',N'customer06@example.test',N'seed.staff06',N'Blueberry Muffin',2,'2025-01-07T08:15:00'),
 (N'seed-order-007',N'customer07@example.test',N'seed.staff07',N'Cold Brew',1,'2025-01-08T09:25:00'),
 (N'seed-order-008',N'customer08@example.test',N'seed.staff08',N'Garden Salad',1,'2025-01-09T10:35:00'),
 (N'seed-order-009',N'customer09@example.test',N'seed.staff09',N'Chai Latte',1,'2025-01-10T11:45:00'),
 (N'seed-order-010',N'customer10@example.test',N'seed.staff10',N'Grilled Cheese',1,'2025-01-11T12:55:00'),
 (N'seed-order-011',N'customer11@example.test',N'seed.staff11',N'Bagel and Cream Cheese',1,'2025-01-12T13:05:00'),
 (N'seed-order-012',N'customer12@example.test',N'seed.staff12',N'Matcha Latte',2,'2025-01-13T08:30:00'),
 (N'seed-order-013',N'customer13@example.test',N'seed.staff13',N'Orange Juice',1,'2025-01-14T09:40:00'),
 (N'seed-order-014',N'customer14@example.test',N'seed.staff14',N'Hot Chocolate',1,'2025-01-15T10:50:00'),
 (N'seed-order-015',N'customer15@example.test',N'seed.staff15',N'Banana Bread',1,'2025-01-16T11:00:00'),
 (N'seed-order-016',N'customer16@example.test',N'seed.staff16',N'Espresso',2,'2025-01-17T12:10:00'),
 (N'seed-order-017',N'customer17@example.test',N'seed.staff17',N'English Breakfast Tea',1,'2025-01-18T13:20:00'),
 (N'seed-order-018',N'customer18@example.test',N'seed.staff18',N'Sparkling Water',2,'2025-01-19T08:45:00'),
 (N'seed-order-019',N'customer19@example.test',N'seed.staff19',N'Chocolate Cookie',3,'2025-01-20T09:55:00'),
 (N'seed-order-020',N'customer20@example.test',N'seed.staff20',N'Cappuccino',1,'2025-01-21T11:05:00');

INSERT dbo.ORDER_RECORD (CustomerID, UserID, OrderDate, OrderStatus, OrderSourceKey)
SELECT c.CustomerID, u.UserID, s.OrderedAt, N'Paid', s.SeedKey
FROM @SeedOrders s
JOIN dbo.CUSTOMER c ON c.Email = s.CustomerEmail
JOIN dbo.USER_ACCOUNT u ON u.Username = s.Username
WHERE NOT EXISTS (SELECT 1 FROM dbo.ORDER_RECORD o WHERE o.OrderSourceKey = s.SeedKey);

INSERT dbo.ORDER_DETAIL (OrderID, MenuItemID, Quantity, UnitPrice)
SELECT o.OrderID, m.MenuItemID, s.Quantity, m.Price
FROM @SeedOrders s
JOIN dbo.ORDER_RECORD o ON o.OrderSourceKey = s.SeedKey
JOIN dbo.MENU_ITEM m ON m.ItemName = s.ItemName
WHERE NOT EXISTS (SELECT 1 FROM dbo.ORDER_DETAIL d WHERE d.OrderID = o.OrderID AND d.MenuItemID = m.MenuItemID);

UPDATE o
SET Subtotal = totals.Subtotal,
    TaxAmount = CONVERT(DECIMAL(12,2), ROUND(totals.Subtotal * 0.08, 2))
FROM dbo.ORDER_RECORD o
CROSS APPLY (SELECT SUM(d.LineTotal) AS Subtotal FROM dbo.ORDER_DETAIL d WHERE d.OrderID = o.OrderID) totals
WHERE o.OrderSourceKey LIKE N'seed-order-%';

INSERT dbo.PAYMENT (OrderID, Amount, PaymentMethod, ReferenceNumber, PaymentDate)
SELECT o.OrderID, o.TotalAmount, N'Card', CONCAT(N'SEED-', RIGHT(o.OrderSourceKey, 3)), DATEADD(MINUTE, 5, o.OrderDate)
FROM dbo.ORDER_RECORD o
WHERE o.OrderSourceKey LIKE N'seed-order-%'
  AND NOT EXISTS (SELECT 1 FROM dbo.PAYMENT p WHERE p.OrderID = o.OrderID);
GO

PRINT N'CafeManagementSystem_QA_20261214 schema and repeatable seed data are ready.';
