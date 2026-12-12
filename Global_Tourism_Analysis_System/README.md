# Global Tourism Analysis System (GTAS)

## Project Information

**NAMES:** MANZI Dickson  
**ID:** 29863  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Database:** Oracle Database  
**Application:** Python and Streamlit  
**Git branch:** `29863_manzi_dickson_finalproject`


**Demo:** https://docs.google.com/videos/d/14VowSCs_sRo7tESz6nL6xcuB9DDrIrJo75saA8dTt9I/play?usp=sharing

## 1. Project Overview

The Global Tourism Analysis System (GTAS) is a database-driven application for analyzing international tourism performance. It combines Oracle SQL and PL/SQL with an interactive Streamlit application to provide historical analysis, country comparisons, forecasts, alerts, reports and an AI assistant.

## 2. Problem Statement

International tourism statistics are difficult to analyze manually across many countries, indicators and years. GTAS centralizes historical information and provides tools for identifying trends, comparing tourism destinations and supporting informed tourism planning.

## 3. Objectives

- Store and process real-world tourism data in a relational database.
- Automate validation, calculations and monitoring using PL/SQL.
- Compare tourism performance across countries and years.
- Maintain historical changes and generate alerts.
- Estimate future tourism performance using two forecasting methods.
- Provide role-based access and natural-language assistance.

## 4. Dataset

Source: [World Bank World Development Indicators](https://data.worldbank.org/).

The demonstrated dataset contains:

| Metric | Count |
|---|---:|
| Tourism observations | 22,742 |
| Countries | 208 |
| Indicators | 6 |
| Regions | 7 |

The observation count exceeds the minimum requirement of 10,000 records. Historical coverage varies by country and indicator.

| Indicator code | Description |
|---|---|
| ST.INT.ARVL | International tourist arrivals |
| ST.INT.DPRT | International tourist departures |
| ST.INT.RCPT.CD | International tourism receipts (current US$) |
| ST.INT.XPND.CD | International tourism expenditure (current US$) |
| ST.INT.RCPT.XP.ZS | Tourism receipts as a percentage of total exports |
| ST.INT.XPND.MP.ZS | Tourism expenditure as a percentage of total imports |

## 5. Technologies

- Oracle Database and SQL Developer — relational storage and database development.
- SQL and PL/SQL — queries, calculations, procedures, packages and triggers.
- Python and Streamlit — application logic and interactive interface.
- Pandas and Plotly — data handling and visualization.
- Ollama and Llama 3.2 — local AI assistance.
- Visual Studio Code, Git and GitHub — development and version control.

## 6. System Architecture

```mermaid
flowchart TD
    A[World Bank tourism dataset] --> B[Staging table]
    B --> C[PL/SQL data processing]
    C --> D[Oracle Database]
    D <--> E[Python application]
    E <--> F[Streamlit dashboard]
    E <--> G[Local Ollama AI service]
    H[Authorized users] <--> F
```

## 7. Database Design

GTAS contains 12 tables:

| Table | Purpose |
|---|---|
| COUNTRIES | Country information |
| REGIONS | Geographical regions |
| TOURISM_INDICATORS | Tourism indicator definitions |
| TOURISM_OBSERVATIONS | Historical tourism measurements |
| DATA_SOURCES | Dataset source information |
| STAGING_TOURISM_DATA | Intermediate imported data |
| USERS | Application user accounts |
| ROLES | User role definitions |
| TOURISM_HISTORY | Observation change history |
| TOURISM_ALERTS | Tourism monitoring alerts |
| PREDICTION_RESULTS | Prediction result storage structure |
| SYSTEM_LOGS | System activity logging structure |

Primary and foreign keys support relational integrity. The database design is documented through the relational model imported from Oracle SQL Developer. The main analytical table, TOURISM_OBSERVATIONS, references countries and tourism indicators; USERS references ROLES.

## 8. User Roles and Permissions

| Module | Administrator | Tourism Officer | Tourism Analyst |
|---|:---:|:---:|:---:|
| Dashboard | Yes | Yes | Yes |
| Country Analysis | Yes | Yes | Yes |
| Tourism Analytics | Yes | No | Yes |
| Predictions | Yes | No | Yes |
| AI Assistant | Yes | Yes | Yes |
| Reports and Alerts | Yes | Yes | No |
| User Management | Yes | No | No |

All three roles were tested through the application. Authentication and role-based navigation control access to the displayed modules.

## 9. Business Rules

1. Tourism observations must satisfy database validation requirements.
2. Observations must reference valid countries and tourism indicators.
3. Observation changes are tracked through the history mechanism.
4. Significant tourism changes can generate alerts.
5. Users must authenticate before accessing application modules.
6. Available application modules depend on the assigned user role.
7. Observation modification timestamps are maintained automatically.
8. Predictions require sufficient historical data: three available years for Moving Average and at least two distinct years for Linear Regression.

## 10. PL/SQL Implementation

### Functions

| Function | Purpose |
|---|---|
| FN_GET_OBSERVATION | Retrieve observation values |
| FN_GROWTH_RATE | Calculate growth rates |
| FN_GROWTH_STATUS | Classify growth status |
| FN_PREDICT_TOURISM | Generate tourism estimates |
| FN_REVENUE_PER_ARRIVAL | Calculate receipts per arrival |
| FN_TOURISM_BALANCE | Calculate receipts minus expenditure |

### Procedures

| Procedure | Purpose |
|---|---|
| PR_ADD_OBSERVATION | Add observations |
| PR_UPDATE_OBSERVATION | Update observations |
| PR_COUNTRY_REPORT | Generate country reports |
| PR_GENERATE_HISTORICAL_ALERTS | Generate historical alerts |
| PR_LOAD_COUNTRIES | Load countries |
| PR_LOAD_REGIONS | Load regions |
| PR_LOAD_OBSERVATIONS | Load observations |
| PR_PROCESS_DATASET | Coordinate dataset processing |

### Package

`PKG_TOURISM` organizes related tourism operations into a reusable package specification and body.

### Triggers

| Trigger | Automatic action |
|---|---|
| TRG_VALIDATE_OBSERVATION | Validate observations |
| TRG_UPDATE_TIMESTAMP | Maintain modification timestamps |
| TRG_OBSERVATION_HISTORY | Track observation changes |
| TRG_TOURISM_ALERT | Support automatic alert generation |

The demonstrated database contains six standalone functions, eight standalone procedures, one package with its body and four enabled triggers. Exception handling is used in the prediction function to reject insufficient historical data and unsupported methods.

## 11. Data Processing

The dataset is imported into STAGING_TOURISM_DATA and processed into the main relational tables using PL/SQL loading procedures. Staging separates imported data from the analytical tables and supports validation and organized loading.

## 12. Application Features

- **Dashboard:** Displays dataset totals and historical tourism trends.
- **Country Analysis:** Filters historical measurements by country and indicator.
- **Tourism Analytics:** Compares countries using charts and tables.
- **Predictions:** Generates estimates using Moving Average and Linear Regression.
- **AI Assistant:** Accepts natural-language tourism questions through a local AI model.
- **Reports and Alerts:** Displays tourism monitoring information and supports country reporting.
- **User Management:** Provides administrator access to account management.

## 13. Business Questions

1. Which countries receive the most international tourists in a selected year?
2. Which countries generate the highest tourism receipts?
3. How does tourism performance change over time in a selected country?
4. Which historical tourism changes generate monitoring alerts?
5. What is the estimated future value of a selected tourism indicator?

## 14. Forecasting

### Moving Average

The corrected function selects the three most recent available non-null historical years before the target year, averages their annual values and returns a nonnegative result rounded to two decimal places.

Demonstrated Rwanda tourist arrivals:

| Year | Arrivals |
|---|---:|
| 2017 | 1,570,000 |
| 2018 | 1,711,000 |
| 2019 | 1,634,000 |

Moving Average = (1,570,000 + 1,711,000 + 1,634,000) / 3 = **1,638,333.33**.

The corrected function compiled successfully and produced this result for 2027 in both SQL Developer and the Streamlit dashboard. Since the latest available Rwanda arrivals record is from 2019, this is a constant historical baseline, not a reliable measurement of actual 2027 arrivals.

### Linear Regression

The function uses Oracle's `REGR_SLOPE` and `REGR_INTERCEPT` to estimate a linear trend from historical observations before the target year. The trend is evaluated at the requested year. Forecasts are estimates, not guaranteed outcomes.

## 15. AI Integration

GTAS integrates a local Ollama model with the Python application. Users can ask questions about tourism information, such as the number of international tourists who visited Rwanda in 2019. AI answers should be checked against Oracle records, particularly when numerical accuracy matters.

## 16. Demonstrated Findings

- Rwanda's recorded tourist arrivals increased from 531,000 in 2006 to 1,634,000 in 2019, an increase of approximately 207.7%.
- Rwanda's arrivals declined from 1,711,000 in 2018 to 1,634,000 in 2019, a decrease of approximately 4.5%.
- The three latest available Rwanda arrivals observations average 1,638,333.33, providing the demonstrated Moving Average baseline.

These findings describe the loaded historical dataset, not current tourism conditions.

## 17. Project Organization

```text
Global_Tourism_Analysis_System/
├── 01_Dataset/
│   ├── Raw_Data/
│   └── Cleaned_Data/
├── 03_SQL_PLSQL/
│   ├── 01_create_tables.sql
│   ├── 02_load_data.sql
│   ├── 03_data_validation.sql
│   ├── 04_data_processing.sql
│   ├── 05_functions.sql
│   ├── 06_procedures.sql
│   ├── 07_triggers.sql
│   ├── 08_packages.sql
│   ├── 09_analytics.sql
│   └── 10_predictions.sql
├── 04_Application (python)/
│   ├── ai_assistant.py
│   ├── app.py
│   ├── auth.py
│   ├── create_users.py
│   └── database.py
├── 05_Screenshots/
├── 06_Documentation/
└── README.md
```

The dataset directory contains raw and cleaned tourism data. The SQL directory contains database implementation scripts, the application directory contains Python source code, and the screenshots and documentation directories contain project evidence and documentation. The proposal PDF is stored separately at the repository root.

Local credentials and generated Python cache files are intentionally excluded from this structure.

## 18. Installation and Execution

### Prerequisites

- Oracle Database with the GTAS schema and loaded dataset.
- Oracle SQL Developer.
- Python with the application dependencies installed.
- Ollama for the local AI assistant.

Execute the project's database scripts in their intended dependency order, starting with schema creation, then data loading and PL/SQL objects. Configure the application for the existing GTAS Oracle connection. Keep the Oracle password in local Streamlit secrets under `oracle.password`; never publish it in GitHub.

From the project root, install the main Python dependencies if needed:

```powershell
python -m pip install streamlit oracledb pandas plotly requests
```

Start the local AI model if it is not already available:

```powershell
ollama pull llama3.2:1b
ollama serve
```

If Ollama is already running, do not start a second server. Open a separate terminal at the project root and run:

```powershell
python -m streamlit run "04_Application (python)/app.py"
```

Open the local URL printed by Streamlit (normally `http://localhost:8501`). Sign in using an existing authorized GTAS account. Passwords are intentionally not included in this public documentation.

## 19. Database Verification

Run the following queries in the GTAS schema:

```sql
SELECT COUNT(*) AS total_observations FROM tourism_observations;

SELECT table_name FROM user_tables ORDER BY table_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

SELECT fn_predict_tourism('RWA', 'ST.INT.ARVL', 2027, 'MOVING_AVERAGE')
       AS predicted_arrivals
FROM dual;
```

The demonstrated Moving Average result is 1638333.33. Dataset counts may change if new records are imported.

## 20. Security and Submission

Keep database credentials, `.streamlit/secrets.toml`, `.env`, virtual environments and Python cache files out of version control. Submit the project using the personal branch `29863_manzi_dickson_finalproject`, not the main branch. Review staged files before pushing.

## 21. Limitations and Future Improvements

Historical data coverage varies between countries. Forecast accuracy is limited by missing recent observations and unexpected events. Local AI performance depends on available computing resources. Future improvements include automatic dataset updates, forecast evaluation, geographical maps and improved AI grounding.

## 22. Conclusion

GTAS demonstrates the integration of relational database design, PL/SQL automation, historical tourism analytics, role-based application access, forecasting and local AI assistance. It provides a practical platform for exploring international tourism information and demonstrates the application of database development concepts to a real-world problem.

## References

- [World Bank Open Data](https://data.worldbank.org/)
- [Oracle Database Documentation](https://docs.oracle.com/en/database/)
- [Python Documentation](https://docs.python.org/)
- [Streamlit Documentation](https://docs.streamlit.io/)
- [Ollama](https://ollama.com/)
- [Plotly Python Documentation](https://plotly.com/python/)

**Academic project — MANZI Dickson | 29863 | AUCA**
