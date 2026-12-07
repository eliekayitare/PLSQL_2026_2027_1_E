# Global Commodity Price Prediction and Early Warning System

**Student:** Manzi Kevin  
**Student ID:** 28242  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Academic Year:** 2026–2027/1

## 1. Project Overview

The Global Commodity Price Prediction and Early Warning System is a database project designed to manage, analyze and predict food commodity prices across different markets.

Food prices can change because of weather conditions, supply and demand, transportation costs, inflation and international events. These changes can affect farmers, traders, market analysts and policy makers.

The system uses Oracle Database and PL/SQL to manage price information, enforce business rules, control user access and generate alerts. Python is used for data exploration, analysis, forecasting and visualizations.

The initial analysis focuses on Rwanda, Kenya and Tanzania while retaining the wider global dataset for broader comparisons.

## 2. Project Objectives

The project aims to:

- Store and manage historical food commodity prices.
- Validate imported records and retain rejected records with their reasons.
- Analyze prices across countries, markets and commodities.
- Enforce business rules through PL/SQL.
- Manage application users, roles and permissions.
- Record important system activities in an audit log.
- Compare forecasting methods and predict future commodity prices.
- Generate early warnings when significant price changes are detected.
- Present useful information through charts and a user interface.

## 3. Dataset and Source

**Dataset:** World Food Programme (WFP) Global Food Prices Database.

**Source:** Humanitarian Data Exchange (HDX)  
https://data.humdata.org/dataset/global-wfp-food-prices

The project uses three historical datasets:

| Dataset | Records |
|---|---:|
| 2023 | 494,645 |
| 2024 | 452,574 |
| 2025 | 442,801 |
| **Total** | **1,390,020** |

The combined dataset contains 1,390,020 records from 73 countries, covering January 2023 to December 2025.

The source files contain 17 columns, including country, date, administrative areas, market, commodity, unit, currency, local price and USD price.

The original CSV files are kept locally in `data/raw/`, and the combined historical dataset is stored in `data/processed/`. Large data files are excluded from Git tracking.

## 4. Data Exploration and Quality Analysis

Python was used to explore the datasets and investigate data-quality issues before database loading.

Work completed includes:

- Checking the structure and consistency of the three annual datasets.
- Combining the historical datasets.
- Checking missing values and invalid dates.
- Checking non-numeric and non-positive prices.
- Investigating repeated business-key groups.
- Analyzing monthly coverage for selected markets and commodities.
- Identifying candidate forecasting series for Rwanda, Kenya and Tanzania.

The duplicate investigation identified 536 records in 268 repeated business-key groups. These records were not automatically deleted because they contained differences in currencies, price flags or price values. Further validation is needed before deciding how to handle them.

## 5. Database Design

The project uses a dedicated Oracle database schema.

The logical database design contains 21 related tables covering:

- Countries, administrative areas and markets.
- Commodity categories and commodities.
- Measurement units and currencies.
- Data sources and data-load runs.
- Raw staging observations and rejected records.
- Validated price observations.
- Model runs and price predictions.
- Price alerts.
- Application users, roles and permissions.
- Audit history.

The ERD and database design files are stored in `database/design/`.

SQL table creation and database structure scripts are stored in `database/scripts/`. PL/SQL package files are stored in `database/packages/`, and database trigger files are stored in `database/triggers/`.

## 6. Security and Audit Management

The project includes application users, roles, permissions and role assignments.

The security package checks whether a user exists, whether the account is active and whether the user has permission to perform a restricted operation.

The audit package records important system activities, including the actor, action, affected object and event details.

Initial security tests and audit logging tests have been executed in Oracle SQL Developer. The audit transaction rollback test also verified that caller-controlled rollback removes the temporary audit record.

## 7. Implementation Progress

### Completed

- Project proposal prepared and submitted.
- Historical WFP datasets downloaded and combined.
- Python data exploration and quality audits performed.
- Forecasting candidate series investigated.
- Logical database design prepared.
- Core database tables and relationships created.
- Application roles, users and permissions structures created.
- Security and audit packages compiled and tested.
- Initial security and audit test scripts executed.
- Database naming and column-alignment scripts prepared and committed.

### In Progress

- Price-alert review timestamp trigger testing.
- Additional automatic trigger implementation.
- Loading and cleaning historical data through staging tables using PL/SQL.
- Implementing the remaining business rules and database packages.

### Remaining Work

- Complete historical data loading and rejection reporting.
- Train and compare two forecasting methods.
- Produce final prediction results and at least three data findings.
- Prepare charts and visualizations.
- Implement read-only AI question answering using project database views.
- Build the user interface.
- Complete the final project report and demonstration evidence.

## 8. Technologies Used

- **Oracle Database:** Data storage and management.
- **PL/SQL:** Procedures, functions, packages, triggers, constraints and business rules.
- **Python:** Data exploration, analysis, forecasting and visualizations.
- **Pandas and NumPy:** Data processing.
- **Matplotlib and Seaborn:** Data visualization.
- **Scikit-learn:** Machine-learning support for forecasting.
- **VS Code:** Project development.
- **Oracle SQL Developer:** Database development and testing.
- **Git and GitHub:** Version control and project progress.

## 9. Project Folder Structure

```text
Global_Commodity_Price_Prediction/
│
├── commodity_project_docs/
│   ├── README.md
│   └── screenshots/
│
├── data/
│   ├── raw/
│   └── processed/
│
├── database/
│   ├── design/
│   ├── packages/
│   ├── scripts/
│   └── triggers/
│
├── notebooks/
├── models/
├── backend/
├── frontend/
├── reports/
├── requirements.txt
└── README.md
```

The root README belongs to the existing repository documentation. This README specifically documents the commodity-price project.

## 10. Final Deliverables

The final project submission is expected to contain:

- SQL scripts for database creation and implementation.
- PL/SQL packages, procedures, functions and triggers.
- Python notebooks for data exploration and forecasting.
- Charts and findings from the historical dataset.
- User interface source code.
- Project documentation and screenshots.
- A short PDF report describing the problem, database design, data cleaning, findings and predictions.

## 11. Conclusion

The project aims to provide a reliable database system for understanding historical commodity prices and predicting future price movements.

Oracle PL/SQL is responsible for database rules, access control and automated actions, while Python supports data analysis, prediction and visualization.

The system is being developed step by step, and its final results will be verified through database testing, forecasting evaluation and demonstration.