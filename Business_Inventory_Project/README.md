# Business Sales and Inventory Management System

## 1. Project Description
This project is a database system designed to help small shop owners manage products, sales, and stock quantities.

## 2. Project Objectives
- Store product information.
- Record customer sales.
- Automatically reduce product stock after a sale.
- Prevent sales when there is insufficient stock.
- Record new stock when products are restocked.
- Identify available, low-stock, and out-of-stock products.
- Generate sales reports.

## 3. Database Tables
- PRODUCTS: Stores product names, prices, and quantities.
- SALES: Stores sales transactions.
- SALE_DETAILS: Stores the products and quantities included in each sale.
- STOCK_HISTORY: Records stock changes caused by sales and restocking.

## 4. Main Procedures
- RECORD_SALE: Records a sale and reduces the available stock.
- RESTOCK_PRODUCT: Adds new stock and records the stock movement.

## 5. Reports
- Stock status report.
- Daily sales report.
- Monthly sales report.
- Best-selling products report.
- Sales history report.

## 6. Technologies Used
- Oracle Database
- Oracle SQL Developer

