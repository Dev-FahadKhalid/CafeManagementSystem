# Cafe Management System

A Windows desktop application for managing cafe customers, menu items, orders, and payments. It is built with .NET 10 Windows Forms and SQL Server 2022, using ADO.NET through `Microsoft.Data.SqlClient`.

## Features

- Dashboard counts for customers, menu availability, open and daily orders, and daily payments.
- Customer and menu search, create, update, and soft deactivation.
- Order creation and detail entry with an 8% tax calculation and saved price snapshots.
- Partial payments, outstanding balance checks, and payment history.
- Parameterized database access, stored procedure writes, and visible validation/error feedback.

## Requirements

- Windows x64 and the .NET 10 SDK.
- SQL Server Database Engine and `sqlcmd` for database setup and SQL verification.
- Windows Integrated Authentication by default; SqlClient-supported authentication can be configured with the application connection string environment variable.

## Database safety and setup

The application and all supplied SQL scripts target `CafeManagementSystem_QA_20261214`. The application rejects a configured connection string that names a different catalog or attaches a database file. The setup scripts are additive and repeatable; they create missing objects and seed missing rows, and are not schema migration scripts. No script drops a database or truncates application data.

To set up the QA database, open PowerShell in the `Database` directory and run:

```powershell
sqlcmd -S localhost -E -C -i .\00_Master_Setup.sql -b
```

The master script runs, in order, `01_Database_Setup.sql`, `02_Stored_Procedures.sql`, `03_Functions.sql`, `05_Triggers.sql`, and `04_Database_Tests.sql`. The trigger script creates four rerunnable audit triggers and audit tables, then runs transaction-scoped QA checks that roll back their generated rows. Run setup only against the named QA catalog. Do not redirect these scripts to a production or original database.

For a different SQL Server instance, configure `CAFE_DB_CONNECTION` in the same process environment that starts the application. It must still name the QA catalog, for example:

```powershell
$env:CAFE_DB_CONNECTION = 'Server=localhost\SQLEXPRESS;Database=CafeManagementSystem_QA_20261214;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
```

Do not place database credentials in source files or commit them.

## Build, run, and test

From the repository directory:

```powershell
dotnet restore .\CafeManagementSystem.sln
dotnet build .\CafeManagementSystem.sln -c Debug
dotnet build .\CafeManagementSystem.sln -c Release
dotnet test .\CafeManagementSystem.QA\CafeManagementSystem.QA.csproj -c Debug
dotnet test .\CafeManagementSystem.QA\CafeManagementSystem.QA.csproj -c Release
dotnet run --project .\CafeManagementSystem.csproj
```

The QA integration tests use the same data access layer as the application and require the QA schema to exist. Their connection guard rejects non-QA catalogs. They create uniquely identified test rows and remove only those rows during cleanup. These tests exercise database integration; they do not replace GUI acceptance testing.

The self-contained x64 single-file Release publish is configured in `Properties/PublishProfiles/win-x64.pubxml`:

```powershell
dotnet publish .\CafeManagementSystem.csproj -c Release -p:PublishProfile=win-x64
```

## Screens

- **Dashboard:** live business counts.
- **Customers:** create, search, update contact details, and deactivate profiles while preserving order history.
- **Menu:** create, search, update, and mark items unavailable while retaining historical order prices.
- **Orders:** create orders, add item quantities, and review order details and calculated totals.
- **Payments:** record payments up to the outstanding balance and search transaction history.

## Data model and database objects

The seven required tables are `USER_ACCOUNT`, `CUSTOMER`, `CUSTOMER_PHONE`, `MENU_ITEM`, `ORDER_RECORD`, `ORDER_DETAIL`, and `PAYMENT`. Order details retain the item price at order time. Subtotal is maintained from line totals, tax is 8%, and total is computed from subtotal and tax. Customer and menu deactivation preserve related business history.

The database contains 17 stored procedures for customer, menu, order, payment, and dashboard operations, plus 10 functions: four scalar, three inline table-valued, and three multi-statement table-valued. `Database/05_Triggers.sql` defines four audit triggers for order details, inserted payments, menu price changes, and customer status changes. These triggers record history only and do not implement order totals or payment status logic.

## Repository layout

```text
CafeManagementSystem/
├── CafeManagementSystem.QA/   MSTest QA integration suite
├── Data/                      SQL Server access layer
├── Database/                  Setup, procedures, functions, and SQL tests
├── Properties/PublishProfiles/ x64 self-contained publish profile
├── UI/                        Dashboard and management screens
├── CafeManagementSystem.csproj
├── CafeManagementSystem.sln
├── Project_Report.md           Implementation and verification report
└── README.md
```

## Verified project state

On 2026-12-15, Debug and Release solution builds completed with zero warnings and zero errors; all four QA integration tests passed in each configuration; and `04_Database_Tests.sql` passed against the QA database. The published Release app launched and connected to QA. GUI workflow evidence, database counts, and known limitations are recorded in [Project_Report.md](./Project_Report.md).
