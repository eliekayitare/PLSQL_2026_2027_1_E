# Global Commodity Price Prediction and Early Warning System

**Student:** Manzi Kevin
**Student ID:** 28242
**Course:** INSY 8311 - Database Development with PL/SQL
**Academic Year:** 2026-2027/1

## 1. Project Overview

The Global Commodity Price Prediction and Early Warning System is a database and data-analysis project designed to manage, analyze and predict food commodity prices across different markets.

Food prices can change because of weather conditions, supply and demand, transportation costs, inflation and international events. These changes can affect farmers, traders, market analysts and policy makers.

The system uses Oracle Database and PL/SQL to manage historical price information, enforce database business rules, control user access and record important activities. Python is used for data exploration, data quality analysis, forecasting, early-warning calculations and visualizations. Flask connects backend services to the web interface.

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
- Provide read-only question answering over approved historical, forecasting and early-warning data.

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

The original CSV files are stored locally in `data/raw/`, while processed datasets and analysis outputs are stored in `data/processed/`. Large data files and the Python virtual environment are excluded from Git tracking.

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

- 376 total monthly source records.
- 339 valid observed price records.
- 37 records identifying missing months.
- 70 valid observed price records from 2026.
- Zero duplicate observed months.
- Zero invalid prices in the historical audit.

The data does not have the same latest observation month in every country. The latest selected Kenya observations are from November 2026, Tanzania's are from September 2026, and Rwanda's are from July or August 2026.

The system therefore identifies data freshness and distinguishes estimates for missing months from future forecasts. A forecast or gap estimate is not presented as an observed market price.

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
- Auditing the eight selected market histories for duplicate months and invalid prices.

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

### 5.2 Read-only AI data views

Three Oracle views were created to expose approved project information to the question-answering component:

- `VW_AI_MARKET_PRICE_HISTORY`
- `VW_AI_FORECAST_RESULTS`
- `VW_AI_PRICE_ALERTS`

The views provide a controlled read-only interface over relevant database data. The application connects using the separate `AI_READONLY` Oracle account rather than the database administration account.

The `AI_READONLY` account was verified in Oracle SQL Developer and through the Python `oracledb` driver. The account was granted `SELECT` access to the three approved views. The application uses environment variables for the connection username, password and data source name; database passwords should not be stored in source code or committed to GitHub.

At the time of the connection test, the historical view returned 1,390,020 records. The forecast and alert views returned zero records because the current Python forecast and early-warning outputs are stored in CSV files and have not been loaded into the Oracle prediction and alert tables. The Flask application reads those current outputs from their CSV files.

## 6. Security and Audit Management

The project includes application users, roles, permissions and role assignments.

The security package checks whether a user exists, whether the account is active and whether the user has permission to perform a restricted operation.

The audit package records important system activities, including the actor, action, affected object and event details.

Initial security and audit tests were executed in Oracle SQL Developer. The audit transaction rollback test also verified that caller-controlled rollback removes the temporary audit record.

The AI data service uses the dedicated `AI_READONLY` account and the three approved views. It does not use the administrative database account for application queries.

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

Some first projection records refer to months without an observed price record. These are labelled as gap estimates, separately from later future forecasts.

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

## 9. Data Visualization and User Interface

Matplotlib is used to present historical commodity prices, model projections and early-warning results.

The completed visualizations include:

- Eight individual market forecast charts.
- One combined dashboard showing all eight selected market series.
- One early-warning dashboard displaying alert classifications.

The individual market charts are stored in:

`reports/current_market_forecasts/`

The combined dashboards are stored in:

`reports/current_market_dashboard/`

The Flask-powered CommodityIQ web interface includes:

- A market overview dashboard with market statistics.
- A selected-markets table.
- Forecast information.
- Early-warning classifications.
- Individual market detail pages with historical observations and projections.
- An AI Assistant page for read-only project-data questions.

The frontend files are stored in `frontend/`. The main dashboard is served at `/`, individual market details at `/market`, and the assistant page at `/assets/assistant.html`. The dashboard navigation includes a link to the AI Assistant.

## 10. AI Question-Answering Assistant

A read-only question-answering component was added to CommodityIQ.

The current assistant uses controlled Python question recognition and data retrieval. It identifies supported question topics and retrieves matching records from the selected-market CSV files or the approved Oracle historical-price view.

The current assistant can answer questions about:

- Latest observed prices in the selected market dataset.
- Historical commodity prices in Oracle.
- Six-month market projections.
- Market data freshness and stale observations.
- Early-warning classifications.

Example questions include:

- "What is the latest maize flour price in Rwanda?"
- "Which selected markets have stale data?"
- "Show the forecast for rice in Kenya."
- "What are the early warnings in Kenya?"
- "Show historical maize flour prices in Rwanda."

The assistant labels the source used for each answer. Selected-market observations, forecasts and early-warning results come from the processed CSV files. Historical price searches use the Oracle read-only historical view.

The assistant also distinguishes observed prices from forecasts and gap estimates. For example, the selected Rwanda maize flour series at Kigeme returned an observed USD price of 0.56 for July 2026 and was marked VERY STALE. The Oracle historical dataset ends on 15 December 2025, so these two sources must not be confused.

**Implementation note:** This version is a controlled, rule-based Python question-answering system. It is not yet a generative large language model (LLM). It answers the supported question types by retrieving project data and formatting the results.

### 10.1 Flask API integration

Flask exposes the main application data and assistant functionality through API routes, including:

| Endpoint | Purpose |
|---|---|
| `/api/health` | Checks required project data files |
| `/api/dashboard` | Returns dashboard statistics and summaries |
| `/api/markets` | Returns the selected market summaries |
| `/api/markets/<series_id>` | Returns details for one selected market |
| `/api/oracle/status` | Tests the Oracle read-only connection |
| `/api/oracle/history` | Searches approved historical Oracle data |
| `/api/assistant/ask` | Accepts a question and returns the assistant answer |

The Oracle connection is made through the Python `oracledb` driver and the `AI_READONLY` account. The database credentials are supplied through environment variables.

## 11. Testing and Integration Validation

### 11.1 Data pipeline integration validation

A Python validation script was created to check the main data-processing and forecasting outputs.

The validation checked:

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

The validation results were:

| Validation result | Number |
|---|---:|
| Total tests | 11 |
| Passed | 11 |
| Failed | 0 |

All 11 programmed data-pipeline integration tests passed.

The validation report is saved in:

`data/processed/final_project_validation_report.csv`

### 11.2 Oracle and Flask testing

The Oracle read-only connection was tested using both Oracle SQL Developer and a Python test script.

The Python connection test confirmed:

- Connected Oracle user: `AI_READONLY`.
- Historical price records accessible: 1,390,020.
- Forecast records in the Oracle view: 0.
- Alert records in the Oracle view: 0.
- Oracle connection test: PASSED.

The Flask application was also tested using its test client and HTTP requests. The health, dashboard, markets, Oracle status, Oracle historical search and assistant question endpoints returned successful responses during the recorded tests.

The assistant was tested with five question types covering latest prices, stale data, forecasts, early warnings and historical Oracle records. The browser chat interface was also tested with real questions and responses.

The test results confirm the tested functionality. They do not mean that every possible question, database rule or deployment scenario has been tested.

## 12. Implementation Progress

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
- Final data-pipeline integration validation completed successfully with 11/11 tests passed.
- Three Oracle read-only AI views created and verified.
- Dedicated `AI_READONLY` account connected and tested.
- Python Oracle read-only data service implemented.
- Flask API endpoints for Oracle status and historical search implemented.
- Python question-answering service implemented and tested.
- Flask assistant endpoint implemented and tested.
- CommodityIQ AI Assistant browser page created.
- AI Assistant link added to the main dashboard navigation.
- Dashboard, Oracle and assistant API smoke tests completed successfully.
- Development files and evidence screenshots committed and pushed to the project GitHub branch.

### Remaining Work

- Complete the remaining database trigger and business-rule testing.
- Review and expand assistant question coverage based on project requirements.
- Decide whether a generative LLM integration is required; it is not part of the current assistant implementation.
- Review the final forecasting findings and document their limitations.
- Complete the final academic report.
- Prepare the final project presentation and demonstration.

## 13. Technologies Used

- **Oracle Database:** Data storage and management.
- **PL/SQL:** Procedures, functions, packages, triggers, constraints and business rules.
- **Python:** Data exploration, analysis, forecasting, early-warning processing and question answering.
- **Python standard library and CSV:** Data preparation, validation and retrieval.
- **oracledb:** Python connection to Oracle Database.
- **Flask:** Backend API and web application.
- **Matplotlib:** Data visualization.
- **HTML, CSS and JavaScript:** Frontend dashboard, market details and assistant chat interface.
- **VS Code:** Project development.
- **Oracle SQL Developer:** Database development and testing.
- **Git and GitHub:** Version control and project progress.

## 14. Project Folder Structure

```text
Global_Commodity_Price_Prediction/
|
|-- backend/
|   |-- app.py
|   |-- assistant_service.py
|   |-- oracle_service.py
|   |-- test_oracle_readonly.py
|   `-- other data, forecasting and validation scripts
|
|-- commodity_project_docs/
|   |-- README.md
|   `-- screenshots/
|
|-- data/
|   |-- raw/
|   `-- processed/
|
|-- database/
|   |-- design/
|   |-- packages/
|   |-- scripts/
|   `-- triggers/
|
|-- frontend/
|   |-- index.html
|   |-- market.html
|   |-- assistant.html
|   |-- app.js
|   |-- market.js
|   `-- style.css
|
|-- models/
|-- notebooks/
|-- reports/
|   |-- current_market_forecasts/
|   |-- current_market_dashboard/
|   `-- market_series_plots/
|
|-- requirements.txt
`-- README.md
```

Large datasets, private credentials and the Python virtual environment are kept locally and should not be committed unnecessarily to Git.

## 15. Final Deliverables

The final project submission is expected to contain:

- SQL scripts for database creation and implementation.
- PL/SQL packages, procedures, functions and triggers.
- Historical WFP datasets and processed forecasting datasets, as permitted by submission requirements.
- Python scripts for data cleaning, validation, forecasting, early warnings and question answering.
- Forecasting model comparison and prediction results.
- Early-warning alert outputs.
- Charts and dashboard visualizations.
- Flask backend and frontend source code.
- Oracle read-only views and access-control implementation.
- Project documentation and evidence screenshots.
- A PDF report explaining the problem, database design, data preparation, findings, forecasting methods and predictions.
- A final project presentation and demonstration.

## 16. Conclusion

The Global Commodity Price Prediction and Early Warning System combines Oracle Database, PL/SQL, Python and Flask to manage historical commodity prices, enforce database rules, analyze market data, generate price projections and present information through a web application.

The historical Oracle database contains 1,390,020 records from 2023 to 2025. The current forecasting implementation uses eight selected market series from Rwanda, Kenya and Tanzania, with 339 valid observed records in the selected historical dataset.

The forecasting and early-warning components have been implemented and tested. The data-pipeline integration validator passed all 11 programmed tests. The Oracle read-only connection, Flask endpoints and browser-based question-answering assistant were also tested successfully.

The current assistant uses controlled Python question recognition and read-only retrieval from approved Oracle views and project CSV files. It is not yet a generative LLM.

The remaining work focuses on completing database trigger and business-rule testing, reviewing the project findings and limitations, and preparing the final academic report and demonstration.
