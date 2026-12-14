# Cafe Management System — Project Report

## Project summary

This project is a .NET 10 Windows Forms client application for cafe customer, menu, order, and payment management. Data is persisted in SQL Server 2022; `Microsoft.Data.SqlClient` and ADO.NET are used for database access. Windows Integrated Authentication is the default, with an environment-variable override for deployment-specific connection settings.

## Architecture

- `Program.cs` starts `UI/MainForm.cs`, the navigation shell for the five screens.
- `UI/*Page.cs` contains programmatically composed WinForms pages and validation.
- `Data/Database.cs` owns connection creation/disposal, parameterized reads, and stored procedure calls.
- `Database/00_Master_Setup.sql` runs the repeatable setup, procedure, function, and test scripts.
- SQL writes in the UI call stored procedures; grid/search lookups use procedures or fixed parameter-free lookup queries. User-entered search text is passed as SQL parameters.
- Customer and menu deletion is intentionally a deactivation/unavailability update so existing orders and price snapshots remain referentially sound.

## Relational model

| Table | Purpose and key relationships |
|---|---|
| `USER_ACCOUNT` | Staff identity referenced by `ORDER_RECORD.UserID`; unique username and checked role. |
| `CUSTOMER` | Customer profile with unique email and active flag. |
| `CUSTOMER_PHONE` | Phone rows owned by a customer; unique phone number and one filtered-unique primary number per customer. |
| `MENU_ITEM` | Categorized item with a positive price and availability flag. |
| `ORDER_RECORD` | Customer/staff order header, status, subtotal, tax, computed total, and optional repeatable-seed key. |
| `ORDER_DETAIL` | Order lines with quantity, a unit-price snapshot, and computed line total. The order/menu pair is unique. |
| `PAYMENT` | Payment transactions linked to orders with positive amount and checked payment method. |

Foreign keys use SQL Server's default `NO ACTION` behavior, preventing destructive deletion of referenced business records. Indexes support phone/customer lookup, customer order histories, order line/menu reports, and payment histories.

The tax rate is 8% in seed calculations, order procedures, UI estimates, and SQL tests. Order totals are calculated from details; payment procedures lock the order while checking the remaining balance and recording the payment.

## Stored procedure and function inventory

The full procedure/function lists and object counts are in [README.md](./README.md). There are 17 stored procedures across customer, menu, order, payment, and dashboard operations. The 10 functions consist of four scalar functions, three inline table-valued functions, and three multi-statement table-valued functions.

## Test evidence from this workspace

Environment inspection reported SQL Server 2022 Developer Edition, version `16.0.1000.6`, with the default `MSSQLSERVER` service running. Windows-authenticated `sqlcmd` connected successfully.

The master script applied successfully, and its database test script returned `PASS` with the following observed row counts:

| Table | Rows |
|---|---:|
| `USER_ACCOUNT` | 20 |
| `CUSTOMER` | 20 |
| `CUSTOMER_PHONE` | 20 |
| `MENU_ITEM` | 20 |
| `ORDER_RECORD` | 20 |
| `ORDER_DETAIL` | 20 |
| `PAYMENT` | 20 |

Observed SQL object counts: 17 stored procedures; 10 functions total (4 scalar, 3 inline table-valued, 3 multi-statement table-valued). The test script validated order detail/subtotal/tax consistency, payment/order balance consistency, valid customer/order/payment operations, rejection of duplicate email, zero-quantity order, and overpayment, plus customer-history/order-summary function results. Temporary test rows were removed after validation.

The Debug build completed with zero compiler warnings and zero errors. The built WinForms app was launched and reported **Database connected**. Dashboard, customer, menu, order, and payment screens loaded live SQL data; customer, menu, order, and payment search were exercised, and selecting an order displayed its detail lines.

The customer-create action was also exercised through the UI and its inserted test profile was confirmed in SQL Server and then removed. UI update/deactivate, order-write, and payment-entry actions were not manually exercised. Database-level tests exercised customer create/update, menu create/update/deactivate, order create/add-detail, and partial payment procedures against temporary rows and removed them afterward. The seeded orders are fully paid, so the payment entry order selector correctly has no outstanding order until a new order is created in the application. No payment or purchase was entered from the UI.

## Safe setup behavior

The setup script does not use `DROP DATABASE`, truncate tables, or delete existing rows. It creates the database if absent, conditionally creates missing schema objects, and inserts missing seed entities by natural key. It is not a migration tool for a differently shaped pre-existing schema.
