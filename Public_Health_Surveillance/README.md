# Public Health Disease Surveillance & Outbreak Tracking System (PHDS)

## 1. Project Information

| Information | Details |
|---|---|
| Student Name | Shema Cedric |
| Student ID | 29545 |
| Course | INSY 8311 – Database Development with PL/SQL |
| Institution | Adventist University of Central Africa (AUCA) |
| Academic Year | 2026–2027 |
| Database | Oracle Database 21c XE |
| Application | Python and Streamlit |
| Artificial Intelligence | Ollama and Qwen 2.5 |
| Analytics | Oracle SQL and Jupyter Notebook |

## 2. Project Overview

The Public Health Disease Surveillance and Outbreak Tracking System (PHDS) is an intelligent database-driven application designed to monitor infectious diseases, analyze historical surveillance records, identify abnormal disease increases and forecast disease burdens.

The system integrates Oracle PL/SQL, Python, interactive dashboards, statistical forecasting and artificial intelligence to support public health surveillance, healthcare resource planning and analytical decision-making.

PHDS provides a centralized platform through which administrators, health centre data clerks and epidemiologists can perform their respective responsibilities.

## 3. Problem Statement

Public health institutions face challenges in collecting, processing and analyzing disease surveillance information. Delayed reporting, fragmented information and insufficient analytical tools can make outbreak detection and healthcare resource planning difficult.

PHDS addresses these challenges through centralized disease records, automated weekly reporting, analytical outbreak alerts, interactive dashboards and predictive analytics.

## 4. Project Objectives

- Centralize public health surveillance information.
- Automate weekly disease reporting.
- Identify abnormal increases in disease cases.
- Analyze historical disease trends and seasonality.
- Monitor health facility distribution.
- Forecast weekly disease case counts.
- Compare statistical forecasting models.
- Implement role-based access control.
- Provide database-grounded AI assistance.
- Maintain audit trails for important database modifications.
- Improve data quality through automated validation and transformation.

## 5. Public Datasets

The project uses public datasets from the World Health Organization (WHO) and the Humanitarian Data Exchange (HDX).

| Dataset | Imported Records |
|---|---:|
| WHO COVID-19 Surveillance | 600,240 |
| Integrated Disease Surveillance and Response | 144,379 |
| Cholera Surveillance | 29 |
| Health Facilities | 98,745 |
| **Total** | **843,393** |

### Dataset Files

- WHO-COVID-19-global-daily-data.csv
- IDSR_CASES_SUSP_A0.csv
- cholera_adm0_public.csv
- sub-saharan_health_facilities.xlsx

### Data Sources

- https://www.who.int/
- https://data.humdata.org/

The project imported 843,393 public dataset records, exceeding the academic requirement of 10,000 records.

## 6. Database Design

The system contains 20 Oracle database tables organized using relational database design principles, primary keys, foreign keys, unique constraints and validation constraints.

### Database Tables

| Table | Purpose |
|---|---|
| COUNTRIES | Countries and territories |
| DISTRICTS | Administrative districts and areas |
| DISEASES | Disease registry |
| FACILITY_TYPES | Health facility classifications |
| HEALTH_FACILITIES | Health facility information |
| DATA_SOURCES | Dataset source information |
| IMPORT_BATCHES | Dataset import history |
| SURVEILLANCE_RECORDS | Historical disease observations |
| WEEKLY_REPORTS | Weekly health facility reports |
| OUTBREAK_ALERTS | Analytical outbreak alerts |
| DISEASE_FORECASTS | Disease prediction results |
| SUPPLY_ALLOCATIONS | Supply allocation data structure |
| APP_USERS | Application user accounts |
| USER_ROLES | Application roles |
| AUDIT_LOGS | Database modification history |
| REJECTED_RECORDS | Rejected records and reasons |
| STG_COVID19 | Raw COVID-19 data |
| STG_IDSR | Raw IDSR data |
| STG_CHOLERA | Raw cholera data |
| STG_HEALTH_FACILITIES | Raw health facility data |

### Final Database Statistics

| Component | Total |
|---|---:|
| Countries and Territories | 240 |
| Diseases | 124 |
| Districts and Administrative Areas | 558 |
| Health Facilities | 90,304 |
| Surveillance Records | 741,462 |
| Recorded Outbreak Alerts | 139,866 |
| Disease Forecasts | 4,400 |
| User Roles | 3 |
| Database Tables | 20 |

## 7. Data Cleaning and Transformation

Raw datasets are imported into staging tables before being validated and transformed into the normalized database.

The data processing operations include:

- Disease name standardization.
- Country name and country code matching.
- Duplicate consolidation.
- Date format conversion.
- Epidemiological week calculation.
- Numerical value validation.
- Geographical coordinate validation.
- Missing value management.
- Rejected record identification and logging.
- Separation of suspected and reported disease cases.

PL/SQL cursors, BULK COLLECT and FORALL are used to support efficient rejection processing.

### Data Transformation Results

| Dataset | Imported Records | Transformed Records | Logged Rejections |
|---|---:|---:|---:|
| COVID-19 | 600,240 | 600,164 | 76 |
| IDSR | 144,379 | 141,269 | 2,859 |
| Cholera | 29 | 29 | 0 |
| Health Facilities | 98,745 | 90,304 | 8,315 |
| **Total** | **843,393** | **831,766** | **11,250** |

Approximately 98.62% of imported rows are represented in the transformed database tables.

Original staging records and data quality reports are preserved to support traceability and verification.

## 8. System Users and Roles

### System Administrator

The administrator is responsible for system administration and monitoring.

Main functionalities:

- Manage health facility status.
- Manage application account status.
- Monitor database activities.
- Review system audit logs.
- Access analytical dashboards.
- Access the AI assistant.

### Health Centre Data Clerk

The data clerk is responsible for submitting disease surveillance information.

Main functionalities:

- Submit weekly disease reports.
- Record suspected cases.
- Record confirmed cases.
- Record recoveries and deaths.
- View previously submitted reports.
- Submit reports associated with the assigned health facility.

### District Epidemiologist

The epidemiologist is responsible for disease surveillance and analytical monitoring.

Main functionalities:

- Analyze historical disease records.
- Monitor outbreak alerts.
- Review weekly reports.
- Verify or reject submitted reports.
- Analyze disease forecasts.
- Compare forecasting models.
- Access the AI assistant.

All three application roles were successfully tested through the Streamlit login interface.

## 9. Business Rules

The system implements the following business rules using PL/SQL procedures, packages, triggers and database constraints.

1. Disease case counts, recoveries and deaths must be nonnegative integers.

2. The combined number of recoveries and deaths must not exceed confirmed cases.

3. Weekly reports must belong to active registered health facilities.

4. Inactive and locked accounts cannot submit or modify weekly reports.

5. An outbreak investigation alert is generated when submitted weekly confirmed cases reach or exceed 150% of a positive historical average for the corresponding epidemiological week across the previous three years, when the required verified history exists.

6. Reports submitted more than seven days after the epidemiological week ends are automatically flagged as late.

7. Modifications to previously verified weekly case counts are recorded in audit logs.

8. Administrative facility and account modifications require the ADMIN role.

9. Permanent deletion of health facilities, application accounts and weekly reports is prohibited through database triggers.

10. Administrators cannot modify their own account status or role through protected administrative operations.

## 10. PL/SQL Implementation

The project demonstrates practical implementation of the following Oracle database programming concepts:

- Stored procedures.
- Stored functions.
- PL/SQL packages.
- Package bodies.
- Explicit cursors.
- BULK COLLECT.
- FORALL.
- Exception handling.
- Custom application errors.
- Database triggers.
- Analytical views.
- Transaction management.
- Database constraints.
- Role authorization.

### PL/SQL Packages

| Package | Responsibility |
|---|---|
| PKG_SURVEILLANCE | Disease surveillance and statistical operations |
| PKG_REPORTING | Weekly reporting and alert generation |
| PKG_ADMINISTRATION | Health facility administration |
| PKG_USER_SESSION | Application session management |
| PKG_SECURITY | Active account and role validation |

### Database Triggers

| Trigger | Responsibility |
|---|---|
| TRG_VALIDATE_WEEKLY_REPORT | Validate weekly disease counts |
| TRG_REPORT_ACCESS | Enforce reporting permissions and late submission logic |
| TRG_FACILITY_OUTBREAK | Detect abnormal weekly disease increases |
| TRG_LATE_SUBMISSION | Original late submission implementation |
| TRG_AUDIT_WEEKLY_REPORT | Record verified report modifications |
| TRG_FACILITY_ADMIN_ACCESS | Protect facility administration |
| TRG_USER_ADMIN_ACCESS | Protect account administration |
| TRG_PREVENT_REPORT_DELETE | Prevent weekly report deletion |
| TRG_ACTIVE_FACILITY_UPDATE | Protect reports belonging to inactive facilities |
| TRG_AUDIT_FACILITY_STATUS | Record facility status changes |
| TRG_AUDIT_USER_STATUS | Record account status and role changes |

The database contains 11 triggers, with 10 enabled. Late submission processing is incorporated into TRG_REPORT_ACCESS.

Final database validation returned zero invalid database objects.

## 11. Security and Audit Management

PHDS implements application authentication and database-level authorization for protected operations.

### Security Features

- Secure password hashing using bcrypt.
- Active account verification.
- Role-specific dashboard navigation.
- PL/SQL role authorization.
- Administrative operation protection.
- Facility-specific clerk reporting.
- Account locking and deactivation.
- Database deletion protection.
- Parameterized SQL queries.
- Environment-based database credentials.

### Audit History

The audit system records important database modifications, including:

- Application user.
- Oracle database user.
- Modified table.
- Record identifier.
- Operation performed.
- Previous value.
- New value.
- Modification date and time.

### Security Validation

Database security testing successfully rejected an unauthorized administrative operation attempted by a data clerk.

Oracle returned the following custom application error:

    ORA-20103: Access denied. Required role: ADMIN

This demonstrates database-level authorization enforcement independently of the dashboard navigation.

## 12. Analytical Questions

The system provides analytical capabilities to address the following questions:

1. Which diseases have the highest recorded case counts within a selected country and data batch?

2. How do recorded disease case counts change over time?

3. Which historical disease observations exceed analytical outbreak thresholds?

4. How are registered health facilities distributed across countries and facility types?

5. Which epidemiological weeks have higher historical suspected malaria case counts in Rwanda?

6. What are the estimated disease counts for upcoming reporting weeks relative to the available historical observations?

7. Which forecasting model performs better during historical evaluation?

These questions are addressed through Oracle analytical views, SQL queries, interactive dashboards and the Jupyter analytics notebook.

## 13. Analytics Notebook

The project includes an executed Jupyter Notebook located at:

    03_Analytics/PHDS_Analytics.ipynb

The notebook connects directly to Oracle Database and generates analytical tables, visualizations and findings.

### Notebook Contents

- Database overview.
- Data quality analysis.
- Rwanda health facility distribution.
- Historical COVID-19 trends.
- Rwanda malaria seasonality.
- Recorded outbreak alert severity.
- Forecasting model comparison.
- Rwanda malaria forecast visualization.

The notebook was successfully executed and saved with its generated analytical outputs.

## 14. Major Analytical Findings

### Finding 1: Rwanda Health Facility Distribution

The database contains 572 registered health facilities in Rwanda.

| Facility Type | Total |
|---|---:|
| Health Centre | 486 |
| Health Post | 37 |
| District Hospital | 36 |
| Provincial Hospital | 4 |
| National Referral Hospital | 4 |
| Referral Hospital | 3 |
| Secondary Health Post | 2 |
| **Total** | **572** |

Health centres represent approximately 85% of Rwanda's registered health facilities in the dataset.

This finding provides useful information about the distribution of primary healthcare infrastructure.

### Finding 2: Rwanda Malaria Seasonality

Historical suspected malaria observations demonstrate higher average case counts during several late-year epidemiological weeks.

Epidemiological week 45 recorded the highest historical average of 12,009 suspected malaria cases, based on three observations.

This pattern provides a useful starting point for seasonal disease monitoring and healthcare resource planning.

### Finding 3: Forecasting Model Performance

The weighted moving average achieved a lower historical mean absolute error than the simple moving average.

The weighted model reduced mean absolute error by approximately 9.42% across 107,732 evaluated observations per model.

This demonstrates the value of comparing forecasting methods using historical surveillance information.

## 15. Disease Forecasting

PHDS implements two statistical disease forecasting models.

### Model 1: Simple Moving Average

The simple moving average calculates the average of the four most recent consecutive weekly observations.

Formula:

    SMA = (X1 + X2 + X3 + X4) / 4

### Model 2: Weighted Moving Average

The weighted moving average assigns greater importance to recent disease observations.

Formula, where X1 is the newest observation:

    WMA = (4X1 + 3X2 + 2X3 + X4) / 10

### Historical Model Evaluation

The forecasting models are evaluated using:

- Mean Absolute Error (MAE).
- Root Mean Squared Error (RMSE).
- Mean Absolute Percentage Error (MAPE).

| Evaluation Metric | Simple Moving Average | Weighted Moving Average |
|---|---:|---:|
| Evaluated Observations | 107,732 | 107,732 |
| MAE | 1,080.82 | 979.01 |
| RMSE | 9,061.26 | 8,520.45 |
| MAPE | 137.98% | 130.60% |

The weighted moving average achieved better pooled historical performance across all three evaluation metrics.

### Rwanda Malaria Forecast Example

| Forecast Date | Simple Moving Average | Weighted Moving Average |
|---|---:|---:|
| 2026-11-08 | 2,744 | 2,924 |
| 2026-11-15 | 2,744 | 2,924 |
| 2026-11-22 | 2,744 | 2,924 |
| 2026-11-29 | 2,744 | 2,924 |

The system contains 4,400 stored forecasts generated using both forecasting models.

Forecast results are presented through interactive charts and tables in the epidemiologist dashboard for exploratory analysis and planning. The values represent statistical estimates based on historical observations.

## 16. Artificial Intelligence Assistant

The PHDS AI assistant integrates Oracle Database with a locally installed Qwen 2.5 language model through Ollama.

The assistant retrieves relevant information from approved Oracle read-only views and provides database-grounded answers with optional natural-language explanations.

### AI Database Views

- VW_AI_COUNTRIES
- VW_AI_COUNTRY_STATS
- VW_AI_DISEASES
- VW_AI_DISEASE_STATS
- VW_AI_FACILITY_STATS
- VW_AI_FORECAST_STATS
- VW_AI_OUTBREAK_STATS
- VW_AI_SYSTEM_STATS

All eight views were successfully verified as read-only.

### AI Functionalities

- Retrieve historical disease information.
- Retrieve reported disease cases and deaths.
- Analyze registered health facilities.
- Retrieve database statistics.
- Retrieve disease forecasts.
- Retrieve historical outbreak alert summaries.
- Provide optional natural-language explanations.
- Reject unsupported questions.
- Display original database results for verification.

### Example AI Questions and Results

| Question | Result |
|---|---|
| How many health facilities are registered in Rwanda? | 572 facilities |
| How many diseases are registered in the system? | 124 diseases |
| How many forecasts are available? | 4,400 forecasts |
| Show malaria forecasts for Rwanda | Forecast records from Oracle |
| Who is the president of France? | Unsupported question rejected |

The assistant uses parameterized SQL queries and read-only views for its information retrieval operations.

## 17. System Architecture

The PHDS architecture integrates database management, application development, analytics and artificial intelligence.

    Users
      |
    Streamlit Dashboard
      |
    Python Application
      |
    Oracle SQL and PL/SQL
      |
    Oracle Database 21c XE
      |
    Analytical and AI Views
      |
    Jupyter Analytics / Ollama AI

### Presentation Layer

Provides interactive dashboards, authentication screens, reporting forms and analytical visualizations.

### Application Layer

Manages authentication, database connectivity, application sessions and user interactions.

### Database Layer

Stores normalized information and implements business rules, reporting procedures, database triggers and audit history.

### Analytics Layer

Provides SQL-based analysis, statistical forecasting and Jupyter visualizations.

### Artificial Intelligence Layer

Retrieves relevant Oracle database information and supports natural-language analytical assistance.

## 18. Dashboard Features

### Administrator Dashboard

- System overview.
- Health facility management.
- User management.
- Audit logs.
- AI assistant.

### Data Clerk Dashboard

- System overview.
- Weekly report submission.
- Submitted report history.

### Epidemiologist Dashboard

- System overview.
- Disease surveillance.
- Outbreak alert monitoring.
- Disease forecasting.
- Weekly report review.
- AI assistant.

### Dashboard Visualizations

- Database summary indicators.
- Historical alert severity distribution.
- Health facility distribution by country.
- Disease surveillance trends.
- Forecasting model comparisons.
- Disease forecast charts.
- Interactive analytical tables.

## 19. Project Structure

    Public_Health_Surveillance/
    |
    |-- 01_Datasets/
    |
    |-- 02_Database/
    |   |-- 01_setup.sql
    |   |-- 02_create_tables.sql
    |   |-- 03_staging_tables.sql
    |   |-- 04_data_import.py
    |   |-- 05_data_cleaning.sql
    |   |-- 05b_data_transformation.sql
    |   |-- 06_functions.sql
    |   |-- 07_procedures.sql
    |   |-- 07b_user_roles.sql
    |   |-- 08_packages.sql
    |   |-- 09_triggers.sql
    |   |-- 10_audit.sql
    |   |-- 11_views.sql
    |   |-- 12_reports.sql
    |   |-- 13_predictions.sql
    |   |-- 14_test_system.sql
    |   |-- 15_bulk_processing.sql
    |   |-- 16_data_quality_report.sql
    |
    |-- 03_Analytics/
    |   |-- PHDS_Analytics.ipynb
    |
    |-- 04_Application/
    |   |-- app.py
    |   |-- database.py
    |   |-- auth.py
    |   |-- dashboard.py
    |   |-- admin_pages.py
    |   |-- clerk_pages.py
    |   |-- epidemiologist_pages.py
    |   |-- ai_page.py
    |   |-- setup_users

 ## 20. Entity Relationship Diagram (ERD)

The PHDS database consists of 20 tables connected through
31 foreign key relationships.

![PHDS Entity Relationship Diagram](07_Documentation/PHDS_ER_Diagram.png)
## Project Demonstration Video

The following video demonstrates the Public Health Disease
Surveillance and Outbreak Tracking System (PHDS), including
database design, PL/SQL implementation, business rules,
security, analytics, forecasting and the application.

[Watch the Full Project Demonstration Video](https://www.loom.com/share/d1aa48251d9741ffafa663c110872d80)

