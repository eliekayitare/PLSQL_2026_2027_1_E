# Business Sales and Inventory Management System

## 1. Project Description
This project is an Oracle SQL and PL/SQL database system designed to help small shop owners manage products, sales, and stock quantities. It supports tracking stock levels, recording sales, managing restocking, enforcing data integrity, and generating operational reports.

## 2. Project Objectives
- Store product information.
- Record customer sales.
- Automatically reduce product stock after a sale.
- Prevent sales when there is insufficient stock.
- Record new stock when products are restocked.
- Identify available, low-stock, and out-of-stock products.
- Alert users when products need to be reordered (`<= 5` items).
- Maintain a history of stock changes (`SALE` and `STOCK_IN`).
- Validate product prices, totals, and stock quantities at both procedure and table levels.
- Generate daily, monthly, product, and transaction sales reports.

## 3. Database Tables
- PRODUCTS: Stores product names, prices, and current stock quantities.
- SALES: Stores sales transactions, dates, and total amounts.
- SALE_DETAILS: Stores line items (products, quantities sold, and unit prices) for each sale.
- STOCK_HISTORY: Records stock changes (`CHANGE_TYPE`, `QUANTITY_CHANGED`, `CHANGE_DATE`) caused by sales and restocking.

## 4. Main Procedures & Integrity Rules
- RECORD_SALE: Validates input and stock availability, records the sale and line items, reduces product stock, and logs the movement in `STOCK_HISTORY`.
- RESTOCK_PRODUCT: Validates restock quantities, increases product stock, and logs incoming stock in `STOCK_HISTORY`.
- Validation & Constraints: Enforces business rules via custom PL/SQL error codes (`-20001` to `-20005`) and table `CHECK` constraints (`CHK_PRODUCT_PRICE`, `CHK_PRODUCT_QUANTITY`, `CHK_UNIT_PRICE`, `CHK_TOTAL_AMOUNT`).

## 5. Reports and Views
- Stock Status Report: Categorizes products as `OUT OF STOCK` (`0`), `LOW STOCK` (`1–5`), or `AVAILABLE` (`> 5`).
- Sales Reports: Includes daily sales summary (returning `0` sales and `0` revenue when there are no sales today), monthly sales summary (`YYYY-MM`), best-selling products, and full sales history.
- Reorder Alert View (`REORDER_ALERT_VIEW`): Flags items with stock `<= 5` as `REORDER REQUIRED` and others as `STOCK SUFFICIENT`.
- Stock History Report: Displays chronological stock movements joined with product details.

## 6. Entity Relationship Diagram
The ER diagram shows the entities, keys, and `1:N` relationships across `PRODUCTS`, `SALES`, `SALE_DETAILS`, and `STOCK_HISTORY`.

![Entity Relationship Diagram](11_ER_Diagram.png)

## 7. Technologies Used
-  Oracle SQL Developer (SQL / PL/SQL)
- Mermaid Live Editor (`erDiagram`)
- Git and GitHub (`29204_UWANYANA_Ornella_project`)

## 8. Project Files
The `Business_Inventory_Project` folder contains the SQL scripts, database objects, and diagram for the system, including:
- Core procedures: `RECORD_SALE` (`04`) and `RESTOCK_PRODUCT` (05)
- Reporting & views: Stock status report (06), sales reports (07), `REORDER_ALERT_VIEW` (08), and stock history report (09)
- Data validation: Table `CHECK` constraints (10)
- Diagram: `11_ER_Diagram.png` (11)