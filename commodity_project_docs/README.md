# Global Commodity Price Prediction and Early Warning System

**Student:** Manzi Kevin  
**Student ID:** 28242  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Academic Year:** 2026–2027/1

## 1. Project Overview

The Global Commodity Price Prediction and Early Warning System is a database project designed to manage, analyze and predict food commodity prices across different markets.

Food prices can change because of weather conditions, supply and demand, transportation costs, inflation and international events. These changes can affect farmers, traders, market analysts and policy makers.

The system uses Oracle Database and PL/SQL to manage price information, enforce business rules, control user access and record important activities. Python is used for data exploration, data quality analysis, forecasting, early-warning calculations and visualizations.

The project uses a global historical food-price dataset and gives additional attention to selected markets in Rwanda, Kenya and Tanzania.

## 2. Project Objectives

The main objectives are to:

- Store and manage historical food commodity prices.
- Validate imported records and retain rejected records with their reasons.
- Analyze prices across countries, markets and commodities.
- Enforce database business rules through PL/SQL.
- Manage application users, roles and permissions.
- Record important system activities through audit logging.
- Compare forecasting methods and predict future commodity prices.
- Generate early warnings based on historical price movements and projected changes.
- Present results through charts and a user interface.

## 3. Dataset and Source

**Dataset:** World Food Programme (WFP) Global Food Prices Database.

**Source:** Humanitarian Data Exchange (HDX)  
https://data.humdata.org/dataset/global-wfp-food-prices

### 3.1 Global historical dataset

The project uses three annual historical datasets:

| Dataset | Records |
|---|---:|
| 2023 | 494,645 |
| 2024 | 452,574 |
| 2025 | 442,801 |
| **Total** | **1,390,020** |

The combined historical dataset contains 1,390,020 records from 73 countries, covering January 2023 to December 2025.

The source files contain 17 columns, including country, date, administrative areas, market, commodity, unit, currency, local price and USD price.

The original CSV files are stored in `data/raw/`, while processed datasets and analysis outputs are stored in `data/processed/`.

### 3.2 Selected market dataset

For the current forecasting and early-warning implementation, eight market series were selected from Rwanda, Kenya and Tanzania.

The selected series cover commodities such as rice, maize, maize flour, wheat and wheat flour.

| Country | Number of market series |
|---|---:|
| Kenya | 3 |
| Rwanda | 2 |
| Tanzania | 3 |
| **Total** | **8** |

The selected historical dataset contains:

- 376 total monthly records.
- 339 valid observed price records.
- 37 records identifying missing months.
- 70 valid observed price records from 2026.
- Zero duplicate observed months.
- Zero invalid prices in the historical audit.

The data does not have the same latest observation month in every country. Kenya's selected records extend to November 2026, Tanzania's to September 2026, and Rwanda's to July or August 2026.

The system therefore identifies data freshness and distinguishes estimates for missing months from future forecasts.

## 4. Data Exploration and Quality Analysis

Python was used to investigate the datasets before and after database loading.

Completed data-quality activities include:

- Checking the structure and consistency of the annual datasets.
- Combining historical datasets.
- Checking missing values and invalid dates.
- Checking non-numeric and non-positive prices.
- Investigating repeated business-key groups.
- Analyzing monthly coverage for selected markets and commodities.
- Identifying suitable forecasting series.
- Checking historical market coverage and duplicate months.
- Verifying the selected 2026 market observations.

The initial duplicate investigation identified 536 records belonging to 268 repeated business-key groups. These records were not automatically deleted because they contained differences in currencies, price flags or price values and required further investigation.

The historical USD forecasting dataset contains 1,389,540 records. Another 480 records had missing USD prices but valid local price information. They were retained in the original historical dataset and excluded from the USD forecasting dataset rather than having their missing USD values invented.

## 5. Database Design and Implementation

The project uses Oracle Database and PL/SQL.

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

SQL table creation and database structure scripts are stored in `database/scripts/`. PL/SQL package files are stored in `database/packages/`, and trigger files are stored in `database/triggers/`.

### 5.1 Historical data loading

The 2023, 2024 and 2025 datasets were imported into Oracle through the staging and data-loading process.

| Load year | Records loaded | Status |
|---|---:|---|
| 2023 | 494,645 | Completed |
| 2024 | 452,574 | Completed |
| 2025 | 442,801 | Completed |
| **Total** | **1,390,020** | **Completed** |

All three historical loading runs completed successfully, with zero rejected records.

The database integrity check confirmed 1,390,020 observations, unique staging identifiers and no duplicate staging identifiers.

## 6. Security and Audit Management

The project includes application users, roles, permissions and role assignments.

The security package checks whether a user exists, whether the account is active and whether the user has permission to perform a restricted operation.

The audit package records important system activities, including the actor, action, affected object and event details.

Initial security and audit tests were executed in Oracle SQL Developer. The audit transaction rollback test also verified that caller-controlled rollback removes the temporary audit record.

Additional trigger and business-rule verification remains part of the database testing work.

## 7. Forecasting and Model Evaluation

Python is used to analyze selected market series and compare forecasting methods.

### 7.1 Forecasting methods

The current selected-market forecasting pipeline compares four methods:

1. Naive Forecasting.
2. Seasonal Naive Forecasting.
3. Moving Average with three observations.
4. Linear Trend.

Rolling historical validation is used to compare the forecasting methods. The model with the lowest validation Root Mean Squared Error (RMSE) is selected for each market series.

### 7.2 Forecasting results

The current implementation successfully processed all eight selected market series.

| Country | Commodity | Selected model | Validation MAPE |
|---|---|---|---:|
| Kenya | Rice | Linear Trend | 2.43% |
| Kenya | Wheat flour | Seasonal Naive | 1.38% |
| Kenya | Maize flour | Moving Average 3 | 1.31% |
| Rwanda | Maize flour | Moving Average 3 | 4.84% |
| Rwanda | Imported rice | Naive | 8.55% |
| Tanzania | Maize | Naive | 6.93% |
| Tanzania | Rice | Naive | 2.69% |
| Tanzania | Wheat | Naive | 4.78% |

The rolling validation produced 356 prediction records and 32 model comparison records.

The selected model for each market was used to generate six monthly projections, producing 48 forecast records in total.

The forecast results are stored in:

`data/processed/current_market_forecasts_6_months_2026_2027.csv`

These results are historical validation and forecasting outputs. They should not be interpreted as guaranteed future prices or live market quotations.

## 8. Price Early-Warning System

The Python early-warning component compares projected price movements against historical positive monthly price increases.

Historical thresholds are calculated using the 75th, 90th and 95th percentiles.

The system uses the following classifications:

- **NORMAL:** Projected increase is below the historical warning thresholds.
- **WATCH:** Projected increase reaches or exceeds the historical 75th percentile.
- **WARNING:** Projected increase reaches or exceeds the historical 90th percentile.
- **CRITICAL:** Projected increase reaches or exceeds the historical 95th percentile.
- **STALE_DATA_REVIEW:** The latest observed market data is too old for a reliable current risk classification.
- **GAP_ESTIMATE_NOT_MONITORED:** The forecast refers to a month without an observed price record.

### 8.1 Early-warning results

The system assessed all 48 forecast records.

| Classification | Records |
|---|---:|
| NORMAL | 14 |
| WATCH | 1 |
| WARNING | 0 |
| CRITICAL | 0 |
| STALE_DATA_REVIEW | 12 |
| GAP_ESTIMATE_NOT_MONITORED | 21 |
| **Total** | **48** |

The system produced one WATCH classification. No WARNING or CRITICAL classifications were generated.

The stale-data and missing-month classifications are important because an estimated price should not be presented as an actual market observation.

The alert outputs are stored in:

`data/processed/current_market_early_warning_alerts_2026_2027.csv`

## 9. Data Visualization

Matplotlib is used to present historical commodity prices, model projections and early-warning results.

The completed visualizations include:

- Eight individual historical-price and forecast charts.
- One combined dashboard showing all eight selected market series.
- One early-warning dashboard displaying the alert classifications.

The individual market charts are stored in:

`reports/current_market_forecasts/`

The combined dashboards are stored in:

`reports/current_market_dashboard/`

## 10. Final Integration and Validation

A final Python validation script was created to check whether the main project components and their output files are consistent.

The integration validation checked:

- Required data output files.
- Historical source coverage.
- 2026 observed market data.
- Historical data quality.
- Forecast model selection.
- Six-month forecast records.
- Forecast summaries.
- Matching early-warning records.
- Early-warning summary totals.
- Individual market charts.
- Combined dashboard images.

### 10.1 Validation results

| Validation result | Number |
|---|---:|
| Total tests | 11 |
| Passed | 11 |
| Failed | 0 |

All 11 integration tests passed.

The validation report is saved in:

`data/processed/final_project_validation_report.csv`

This confirms that the tested components and outputs passed the programmed integration checks.

## 11. Implementation Progress

### Completed

- Project proposal prepared and submitted.
- Historical WFP datasets downloaded and combined.
- Python data exploration and quality audits performed.
- Forecasting candidate market series investigated.
- Logical database design prepared.
- Core database tables and relationships created.
- Application roles, users and permissions structures created.
- Security and audit packages compiled and tested.
- Historical data imported into Oracle.
- Three historical data-loading runs completed successfully.
- USD forecasting dataset prepared and verified.
- Current selected-market dataset prepared and audited.
- Four forecasting methods compared using rolling validation.
- Eight market forecasting models selected.
- Six-month market projections generated.
- Price early-warning classifications generated.
- Eight individual forecast charts created.
- Combined forecast and early-warning dashboards generated.
- Final integration validation completed successfully with 11/11 tests passed.

### Remaining Work

- Complete the remaining database trigger and business-rule testing.
- Implement read-only AI question answering using approved project database views.
- Complete the user interface and connect it to the backend.
- Review the final forecasting findings and document their limitations.
- Complete the final academic report.
- Prepare the final project presentation and demonstration evidence.

## 12. Technologies Used

- **Oracle Database:** Data storage and management.
- **PL/SQL:** Procedures, functions, packages, triggers, constraints and business rules.
- **Python:** Data exploration, analysis, forecasting and early-warning processing.
- **CSV and Python standard library:** Data preparation and validation.
- **Matplotlib:** Data visualization.
- **VS Code:** Project development.
- **Oracle SQL Developer:** Database development and testing.
- **Git and GitHub:** Version control and project progress.

## 13. Project Folder Structure

```text
Global_Commodity_Price_Prediction/
│
├── backend/
│   └── Python scripts for data processing,
│       forecasting, early warnings and validation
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
├── reports/
│   ├── current_market_forecasts/
│   └── current_market_dashboard/
│
├── notebooks/
├── models/
├── frontend/
├── requirements.txt
└── README.md
```

Large datasets and the Python virtual environment are kept locally and should not be committed unnecessarily to Git.

## 14. Final Deliverables

The final project submission is expected to contain:

- SQL scripts for database creation and implementation.
- PL/SQL packages, procedures, functions and triggers.
- Historical WFP datasets and processed forecasting datasets, as permitted by submission requirements.
- Python scripts for data cleaning, validation and forecasting.
- Forecasting model comparison and prediction results.
- Early-warning alert outputs.
- Charts and dashboard visualizations.
- User interface source code.
- Project documentation and evidence screenshots.
- A PDF report explaining the problem, database design, data preparation, findings, forecasting methods and predictions.
- A final project presentation and demonstration.

## 15. Conclusion

The Global Commodity Price Prediction and Early Warning System combines Oracle Database, PL/SQL and Python to manage historical commodity prices, enforce database rules, analyze market data and generate price projections.

The historical database contains 1,390,020 records from 2023 to 2025. The current forecasting implementation uses eight selected market series from Rwanda, Kenya and Tanzania, with 339 valid observed records in the selected historical dataset.

The forecasting and early-warning components have been implemented and successfully integrated. All 11 programmed integration tests passed.

The remaining development work focuses on completing the database business-rule testing, implementing the user interface and AI question-answering component, and preparing the final academic report and demonstration.