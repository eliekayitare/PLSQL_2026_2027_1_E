&#x20;Business Sales and Inventory Management System



&#x20;1. Project Description

This project is an Oracle database system designed to help small shop owners manage products, sales, and stock quantities. It helps users track stock levels, record sales, manage restocking, and generate reports.



&#x20;2. Project Objectives

\- Store product information.

\- Record customer sales.

\- Automatically reduce product stock after a sale.

\- Prevent sales when there is insufficient stock.

\- Record new stock when products are restocked.

\- Identify available, low-stock, and out-of-stock products.

\- Alert users when products need to be reordered.

\- Maintain a history of stock changes.

\- Validate product prices and stock quantities.

\- Generate sales reports.



&#x20;3. Database Tables

\- PRODUCTS: Stores product names, prices, and quantities.

\- SALES: Stores sales transactions.

\- SALE\_DETAILS: Stores the products and quantities included in each sale.

\- STOCK\_HISTORY: Records stock changes caused by sales and restocking.



&#x20;4. Main Procedures

\- RECORD\_SALE: Records a sale and reduces the available stock.

\- RESTOCK\_PRODUCT: Adds new stock and records the stock movement.



&#x20;5. Reports and Features

\- Stock status report.

\- Daily sales report.

\- Monthly sales report.

\- Best-selling products report.

\- Sales history report.

\- Automatic reorder alert.

\- Stock history report.

\- Data validation.



&#x20;6. Entity Relationship Diagram

The ER diagram shows the relationships between the four database tables.



File: `11\_ER\_Diagram.png`



&#x20;7. Technologies Used

\- Oracle SQL Developer

\- Git and GitHub



&#x20;8. Project Files

The `Business\_Inventory\_Project` folder contains the SQL scripts used to create the tables, insert sample products, record sales, restock products, and generate reports.

