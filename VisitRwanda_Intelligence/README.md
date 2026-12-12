\# VisitRwanda Intelligence

\## Tourism Analytics and Seasonal Demand Prediction System



\### 1. Project Overview

VisitRwanda Intelligence is an Oracle PL/SQL tourism intelligence system designed to help tourism stakeholders analyze Rwanda's tourism data, understand visitor trends, and prepare for changes in visitor demand.



The system combines Oracle database management, PL/SQL procedures and triggers, data cleaning, analytics, prediction, role-based access control, and a Streamlit web application with a read-only AI assistant.



\### 2. User Roles

The application implements four roles:

\- Administrator

\- Data Officer

\- Tourism Analyst

\- Tourism Business User



Access to application operations is controlled through PL/SQL authentication and permission checks.



\### 3. Database Design

The project contains 26 tables covering tourism data, administrative locations, staging records, application users and permissions, data loading, rejected records, and audit history.



Primary keys, foreign keys, and constraints support data integrity.



\### 4. Data Cleaning and Loading

Raw datasets are processed through staging tables and PL/SQL cleaning procedures.



| Measure | Records |

|---|---:|

| Total raw records | 62,452 |

| Successfully loaded | 62,428 |

| Rejected and preserved | 24 |



Rejected records and their reasons are stored in VR\_DATA\_REJECTIONS. Load summaries are stored in VR\_DATA\_LOAD\_LOG.



\### 5. Business Rules, Security and Triggers

PL/SQL procedures and triggers validate tourism data, check source periods, validate prediction datasets, enforce permissions, and maintain audit history.



Fourteen project triggers are enabled, covering authorization, validation, audit logging, and automatic calculations.



\### 6. Analytics and Reports

Phase 06 addresses the eight questions in the project proposal using Oracle SQL and Python visualizations.



Main data sources include VISITOR\_STATISTICS, PARK\_VISITS, and ACCOMMODATION\_CAPACITY.



Detailed findings are available in `06\_Analytics\_Reports/2\_phase\_06\_findings.md`.



\### 7. Prediction System

Two methods were compared:



| Method | MAE |

|---|---:|

| Three-Year Moving Average | 28,257.31 |

| Linear Regression | 20,337.42 |



Linear Regression was selected.



Forecasts:

\- 2025: 121,182 visitors

\- 2026: 126,043 visitors

\- 2027: 130,903 visitors



The 2027 forecast is 13.04% below the 2024 actual count. The system generates a demand-decline warning. Forecasts are estimates, not actual visitor counts.



\### 8. AI Assistant

The Ask Your System feature uses a local Qwen model, approved Oracle views, and predefined SQL templates to answer natural-language questions. It is designed for read-only access.



\### 9. Web Application

The Streamlit application provides:

\- Dashboard for tourism analytics.

\- Ask Your System for natural-language questions.

\- Data Management for available operations through authenticated application accounts.



\### 10. Project Structure

\- `01\_Database\_Setup/`

\- `02\_Data\_Cleaning/`

\- `03\_Business\_Rules/`

\- `04\_User\_Access/`

\- `05\_Triggers\_Audit/`

\- `06\_Analytics\_Reports/`

\- `07\_Prediction\_AI/`

\- `08\_Ask\_Your\_System/`

\- `09\_Web\_Application/`

\- `screenshots/`



\### 11. Running the Website

From the repository root in PowerShell:



`.\\.venv\\Scripts\\python.exe -m streamlit run ".\\VisitRwanda\_Intelligence\\09\_Web\_Application\\app.py"`



Open `http://localhost:8501` after Streamlit starts.



Oracle and the required local AI service must be configured for connected features.



\### 12. Data Limitations

\- Annual visitor data was available, so annual forecasting was used instead of quarterly forecasting.

\- Park visits and tourist arrivals are different measures.

\- Supplementary tourism revenue and expenditure figures are not stored in the destination tables.

\- Predictions are estimates.

\- Missing accommodation values were not automatically treated as zero.



\### 13. Documentation

Each project phase contains its own SQL scripts and supporting documentation. The screenshots folder contains implementation and testing evidence. The final project report provides further details about the problem, design, implementation, findings, predictions, and limitations.

