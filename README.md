# Cafe Management System

A .NET 10 Windows Forms desktop application backed by SQL Server 2022. The application uses ADO.NET with `Microsoft.Data.SqlClient`, Windows Integrated Authentication by default, stored procedures for every database write, and parameterized reads for user-entered search values.

## Requirements

- Windows and the .NET 10 SDK.
- SQL Server 2022 Database Engine, running and reachable. SSMS by itself is not a database engine.
- `sqlcmd` for running the supplied setup and test scripts.
- Visual Studio Community with the .NET desktop development workload, or VS Code with the configured .NET SDK.

## Database setup

The setup is additive and repeatable: it creates `CafeManagementSystem` only when absent, creates missing tables and indexes, and inserts seed rows only when their natural keys are missing. It never drops a database or clears existing application data. The scripts do not attempt to migrate an incompatible pre-existing schema.

Open PowerShell and run the master script from the `Database` directory:

```powershell
Set-Location 'C:\Users\Fahad Khalid\OneDrive\Desktop\UniveristyProject\CafeManagementSystem\Database'
sqlcmd -S localhost -E -C -i .\00_Master_Setup.sql -b
```

`-E` uses Windows Authentication; no database password is stored in this project. The scripts create seven tables and seed at least 20 linked records in each. Seed customers use reserved `.test` email addresses.

Scripts may also be run individually in this order:

1. `01_Database_Setup.sql` — database, tables, keys, constraints, indexes, seed records.
2. `02_Stored_Procedures.sql` — create/alter, search, order, payment, and dashboard procedures.
3. `03_Functions.sql` — scalar and table-valued functions.
4. `04_Database_Tests.sql` — row-count, integrity, calculation, procedure, invalid-input, and function tests.

To connect to another SQL Server, provide a connection string through `CAFE_DB_CONNECTION`. For example, in the same PowerShell session that starts the app:

```powershell
$env:CAFE_DB_CONNECTION = 'Server=localhost\SQLEXPRESS;Database=CafeManagementSystem;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
```

The connection string may use Windows Authentication or another supported SqlClient authentication mode. Do not put credentials in source files or commit them.

## Build and run

From this directory:

```powershell
dotnet restore .\CafeManagementSystem.sln
dotnet build .\CafeManagementSystem.sln -c Debug
dotnet run --project .\CafeManagementSystem.csproj
```

Open `CafeManagementSystem.sln` in Visual Studio Community. The original `CafeManagementSystem.slnx` is also retained. The configured target is `net10.0-windows`.

## Application screens

- **Dashboard** — live counts for active customers, available items, open orders, today's orders, and today's payments.
- **Customers** — add, search, view, update (including the primary phone), and deactivate customer profiles. Deactivation preserves order history.
- **Menu** — add, search, view, update, and mark menu items unavailable. Historical order prices remain unchanged.
- **Orders** — choose an active customer, menu item, staff account, and quantity; create an order or add a line to a selected open order; view/search orders and their lines.
- **Payments** — record a payment up to the outstanding balance and search payment history.

The UI displays records fetched from SQL Server; there are no hardcoded customer/order demo grids. Customer and menu “Delete” actions are soft deletes to preserve foreign-key history.

## Data model

- `USER_ACCOUNT` is referenced by `ORDER_RECORD`.
- `CUSTOMER` owns one or more `CUSTOMER_PHONE` rows and has many `ORDER_RECORD` rows.
- `ORDER_RECORD` has one or more `ORDER_DETAIL` rows and may have multiple `PAYMENT` rows.
- `ORDER_DETAIL` references `MENU_ITEM` and snapshots its unit price at order time.
- Order subtotal is maintained from line totals; tax is calculated at 8%, and total is a persisted computed column (`Subtotal + TaxAmount`).

## Database object inventory

The 17 stored procedures are:

| Area | Procedures |
|---|---|
| Customer | `usp_Customer_Create`, `usp_Customer_Update`, `usp_Customer_Delete`, `usp_Customer_Get`, `usp_Customer_Search` |
| Menu | `usp_MenuItem_Create`, `usp_MenuItem_Update`, `usp_MenuItem_Delete`, `usp_MenuItem_Get`, `usp_MenuItem_Search` |
| Orders | `usp_Order_Create`, `usp_Order_AddDetail`, `usp_Order_Search`, `usp_Order_Get` |
| Payments and dashboard | `usp_Payment_Record`, `usp_Payment_History`, `usp_Dashboard_Get` |

The 10 functions are:

| Type | Functions |
|---|---|
| Scalar (4) | `fn_CustomerOrderCount`, `fn_OrderBalance`, `fn_CustomerLifetimeSpend`, `fn_MenuItemIsAvailable` |
| Inline table-valued (3) | `fn_CustomerOrderHistory`, `fn_MenuItemSales`, `fn_OrderPayments` |
| Multi-statement table-valued (3) | `fn_OrderSummary`, `fn_CustomerBalances`, `fn_MenuAvailabilityReport` |

## Verification

Run the master setup script to apply the database objects and execute `04_Database_Tests.sql`. The test script checks actual table row counts and calculation/relationship consistency, tests both accepted and rejected operations, checks function results, and removes its temporary test rows. See [Project_Report.md](./Project_Report.md) for the observed results from this workspace.
