# Cafe Management System — Project Report

## Project overview

Cafe Management System is a Windows desktop application for customer, menu, order, and payment workflows. The client uses .NET 10 Windows Forms and ADO.NET (`Microsoft.Data.SqlClient`) with a SQL Server 2022 database. SQL Server stored procedures implement writes and business operations; parameterized access is used for searches.

## Functional scope

- Dashboard: active customer and available menu counts, open and daily order counts, and daily payment totals.
- Customers: create, search, update profile and primary phone, and deactivate a customer without deleting order history.
- Menu: create, search, update, and mark menu items unavailable while preserving saved order prices.
- Orders: create an order, add detail lines, and display subtotal, 8% tax, and total.
- Payments: record partial or final payments, reject amounts above the remaining balance, and inspect payment history.

## Architecture

`Program.cs` initializes WinForms and opens `UI/MainForm.cs`, which navigates among the five screens. Screen implementations are in `UI/`. `Data/Database.cs` centralizes SQL Server connection creation, parameterized reads, and stored procedure execution. The application defaults to `CafeManagementSystem_QA_20261214`; configured connections are rejected unless they explicitly name that catalog and do not attach a database file.

The SQL scripts in `Database/` define the QA database, its tables and indexes, 17 stored procedures, 10 functions, four audit triggers, and the database verification workflow. The setup scripts are additive and repeatable, not a migration mechanism for incompatible schemas.

## Data design and business rules

| Table | Purpose |
|---|---|
| `USER_ACCOUNT` | Staff accounts referenced by order headers. |
| `CUSTOMER` | Customer details, unique email, and active flag. |
| `CUSTOMER_PHONE` | Customer phone numbers and primary-phone designation. |
| `MENU_ITEM` | Categorized items, positive prices, and availability. |
| `ORDER_RECORD` | Customer/staff order header, status, subtotal, tax, and computed total. |
| `ORDER_DETAIL` | Order line quantity, saved unit-price snapshot, and computed line total. |
| `PAYMENT` | Payment transactions linked to orders. |

The order subtotal follows its detail lines, tax is 8%, and total is subtotal plus tax. Payment recording checks the balance while locking the relevant order. Customer deactivation and menu unavailability preserve referential and historical data.

The four triggers in `Database/05_Triggers.sql` write audit rows for order detail insert/update/delete, new payments, menu price changes, and customer activation changes. They use set-based `inserted` and `deleted` joins for multi-row statements. They do not change order totals, payment balances, or order status. Their audit tables have no business-row foreign keys, so audit history is independent of source-row retention.

## Verification results — 2026-12-15

| Check | Result |
|---|---|
| Debug solution build | PASS — 0 warnings, 0 errors. |
| Release solution build | PASS — 0 warnings, 0 errors. |
| QA integration tests, Debug | PASS — 4 passed, 0 failed, 0 skipped. |
| QA integration tests, Release | PASS — 4 passed, 0 failed, 0 skipped. |
| `Database/04_Database_Tests.sql` | PASS — run only in `CafeManagementSystem_QA_20261214`; verified required tables, calculations, operations, procedures, functions, and invalid-input behavior. Temporary test rows were cleaned by the script. |
| `Database/05_Triggers.sql` | PASS — four triggers and four audit tables installed in QA; transactional checks cover all actions, multi-row changes, value mapping, unrelated-update filtering, and rollback. The script is safe to rerun. |
| Published application | PASS — self-contained single-file x64 Release executable exists and launched, showing a successful QA database connection. |
| `git diff --check` | PASS — no whitespace errors. |
| Original database | PASS — verification commands and application connection targeted the QA catalog; no original-database records were modified. |

At the start of the SQL test run, the seven table counts were: `CUSTOMER` 24, `CUSTOMER_PHONE` 24, `MENU_ITEM` 24, `ORDER_DETAIL` 22, `ORDER_RECORD` 22, `PAYMENT` 23, and `USER_ACCOUNT` 20. The script confirmed seven required tables, 17 stored procedures, and 10 functions (four scalar, three inline table-valued, and three multi-statement table-valued).

### GUI evidence

The published application was exercised through its actual GUI using QA-generated records. All five screens opened and loaded. Customer #42 was created, searched, updated, and deactivated. Empty customer fields showed validation and a duplicate email was rejected. Menu item #41 was created at Rs 2.50, searched, updated to Rs 3.75, and marked unavailable; an empty item name and duplicate item were rejected with visible feedback.

Order #35 was created for two units of Bagel and Cream Cheese: subtotal Rs 8.50, tax Rs 0.68, and total Rs 9.18. A further unit changed the subtotal to Rs 12.75, tax to Rs 1.02, and total to Rs 13.77. An attempted Rs 13.78 payment was rejected; payments of Rs 3.00 and Rs 10.77 were accepted, completing the order. After closing and relaunching the app, the inactive customer, unavailable item, paid order, and two payment rows remained persisted in QA. The Orders selector displayed the Rs currency label. The Payments due selector's Rs label was confirmed in source; there was no outstanding order remaining for a separate visual inspection of that selector after the workflow.

### QA database verification

The SQL test script selects `CafeManagementSystem_QA_20261214` explicitly. A subsequent read-only query confirmed customer #42 remained inactive, menu item #41 remained unavailable at Rs 3.75, order #35 remained Paid with a Rs 13.77 total, and its two payments summed to Rs 13.77. The original `CafeManagementSystem` database was not selected or used by the verification.

The four MSTest integration tests cover the connection guard and customer, menu, order, and payment data workflows. They are database integration tests and do not serve as GUI evidence.

## Deliverables

- Source and solution: `CafeManagementSystem.sln`, `CafeManagementSystem.csproj`, and application source.
- SQL setup and verification: `Database/`.
- Integration tests: `CafeManagementSystem.QA/`.
- Self-contained x64 publish profile: `Properties/PublishProfiles/win-x64.pubxml`.
- Published executable: `bin/Release/net10.0-windows/win-x64/publish/CafeManagementSystem.exe`.

## Limitations

The verified deployment is Windows x64 and requires a reachable SQL Server. Database setup is not a schema migration system. The payment due selector's Rs label was code-verified but not separately rechecked visually after the completed GUI payment workflow left no outstanding order.
