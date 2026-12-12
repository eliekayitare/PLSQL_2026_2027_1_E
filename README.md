 Campus Bookstore Database & Analytics System
 Branch & Repository Structure


Suggested Files:
 `01_staging_load.sql` — Staging load, rejection logging, and clean book insertion
 `02_rules_security.sql` — Business rules, RBAC (`ADMIN`, `MANAGER`, `CLIENT`), and low-stock alert triggers
 `04_bookstore_transactions.sql` — Order placement, restocking (`PKG_BOOKSTORE_TXN`), and `AUDIT_LOG`
 `05_analytics_and_predictions.sql` — Category demand forecast (`2027-01`), MAE scores, and 3 findings & predictions
`ask_your_system_ui.py` — Step 5 interactive web UI with clickable prompts and bar charts
`bookstore_notebook.ipynb` — Notebook walkthrough/verification
Campus_Bookstore_Short_Report.pdf — project report

 Problem & Design Overview
Campus bookstores need reliable inventory tracking, centralized policy enforcement, safe order/restock transactions, and clear demand forecasting. This system uses Oracle PL/SQL packages and triggers for data integrity and auditability, paired with a Python web UI for live demonstrations.


Data Cleaning & Results
Data Cleaning: Rejects invalid staged rows, seeds roles and users idempotently (`MERGE`), checks rule limits (`MAX_ORDER_QTY`, `MAX_DISCOUNT_PCT`, `CAMPUS_TAX_RATE`, `LOW_STOCK_THRESHOLD`), locks rows (`FOR UPDATE`), rolls back failed transactions, and logs before/after changes in `AUDIT_LOG`.

Category & Forecast Snapshot (`2027-01`):
Business & Economics: 2,153 books | 68,727 units | Avg Price 29.88 | Forecast 328.95 | MAE 14.10
Literature: 2,143 books | 68,638 units | Avg Price 30.01 | Forecast 321.45 | MAE 15.20
Computer Science:2,140 books | 67,349 units | Avg Price 30.26 | Forecast 321.00 | MAE 12.40
General Studies:2,137 books | 68,366 units | Avg Price 29.69 | Forecast 320.55 | MAE 13.50
Science & Math:2,127 books | 68,534 units | Avg Price 29.95 | Forecast 319.05 | MAE 11.85
 
3 Key Findings
1.Balanced Catalog Across Disciplines: All 5 campus categories hold ~2,127 to 2,153 titles and ~67.3K to 68.7K total units, with average prices near ~29.69 to 30.26.
2.Centralized Policy Control: Storing tax (0.18), max discount (25%), max order qty (20), and low-stock threshold (10) in `BUSINESS_RULES` prevents hardcoding and enforces RBAC.
3.End-to-End Traceability: Every order and restock updates `BOOKS.stock_qty`, checks low-stock alert triggers, and writes before/after values to `AUDIT_LOG`.

3 Predictions.

1.Monthly Demand Forecast:Next month's unit demand will scale proportionally with catalog depth and recent completed order velocity across categories.
2.Low-Stock Risk:Titles at or below `stock_qty = 10` face the highest stockout risk during peak semester weeks and should be replenished promptly.
3.Payment Mix: Digital and campus channels (such as `MOMO` and `STUDENT_ACCOUNT`) will carry a high share of quick student checkouts.

Quick Run & Push Commands
bash
 Run Step 5 Web UI and the system that wark prompt ai 
python ask_your_system_ui.py

 This is my Push progress to my  project branch
git checkout -b student_id_firstname_lastname_project
git add .
git commit -m "Add final SQL scripts, Step 5 UI, README, and pdf report"
git push -u origin student_id_firstname_lastname_project