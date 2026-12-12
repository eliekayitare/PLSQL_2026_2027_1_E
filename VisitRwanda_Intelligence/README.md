# VisitRwanda Intelligence: Tourism Analytics and Seasonal Demand Prediction System

## 1. Project Overview

VisitRwanda Intelligence is a tourism data management, analytics, and demand prediction system developed using Oracle PL/SQL and Python.

The system organizes Rwanda tourism-related data, validates and cleans raw datasets, applies database business rules, maintains data integrity, generates analytical reports, and predicts future visitor numbers.

It also includes a web application with a local AI assistant that allows users to ask questions about tourism data using approved Oracle database views.

### Project Objectives

- Design a relational Oracle database for tourism information.
- Import and clean raw tourism datasets.
- Preserve rejected records and record loading results.
- Implement business rules using PL/SQL.
- Use database triggers to enforce automatic database actions.
- Apply user access controls.
- Generate tourism analytics and visualizations.
- Predict future visitor numbers using machine learning.
- Provide a simple web application for accessing project features.
- Integrate a local AI assistant for questions about approved tourism data.

## 2. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database | Database management and storage |
| PL/SQL | Business rules, procedures, triggers, and validation |
| Python | Data processing, analytics, and prediction |
| Pandas | Data manipulation |
| Matplotlib | Data visualization |
| Scikit-learn | Machine learning and prediction |
| Streamlit | Web application |
| Ollama | Local AI model execution |
| Qwen 2.5:3b | AI assistant language model |
| Git and GitHub | Version control and project hosting |
| SQL Developer | Oracle database development and administration |

## 3. Database Design

The project uses the Oracle schema `VR_INTELLIGENCE` and contains **26 database tables**.

The database is designed to organize tourism information and maintain relationships between related records using primary keys, foreign keys, and integrity constraints.

The database covers areas including:

- Geographic information
- Tourism destinations and parks
- Park visits
- Tourism establishments
- Visitor statistics
- Accommodation capacity
- Gorilla statistics
- Tourism activities
- Tourism investments
- Tourism indicators and reporting periods
- Data loading and rejection records

The database also includes staging tables used during raw data processing.

### Data Loading Support Tables

- `VR_DATA_LOAD_LOG` â€“ stores data loading summaries.
- `VR_DATA_REJECTIONS` â€“ preserves rejected records and their rejection reasons.

### Entity Relationship Diagram

[![VisitRwanda Entity Relationship Diagram](VisitRwanda_ERD.png)](VisitRwanda_ERD.png)

[Open the Full Database ER Diagram](VisitRwanda_ERD.png)

## 4. Data Cleaning and Loading

The project follows a staging-first data processing approach.

Raw datasets are first loaded into staging tables. PL/SQL procedures then validate and process the records before inserting valid records into the destination tables.

Rejected records are retained with explanations instead of being silently discarded.

### Final Loading Summary

| Description | Records |
|---|---:|
| Total raw records | 62,452 |
| Successfully loaded | 62,428 |
| Rejected records | 24 |

### Loading Results by Dataset

| Dataset | Raw | Loaded | Rejected |
|---|---:|---:|---:|
| Establishment records | 61,947 | 61,947 | 0 |
| Park visits | 21 | 20 | 1 |
| Visitor statistics | 18 | 17 | 1 |
| Accommodation capacity | 435 | 418 | 17 |
| Gorilla statistics | 22 | 19 | 3 |
| Tourism investment | 9 | 7 | 2 |
| **Total** | **62,452** | **62,428** | **24** |

The rejected records include issues such as duplicate records, invalid values, missing values, and records outside the intended geographic level.

For example, national aggregate accommodation records were excluded from a destination table designed for district-level data.

## 5. Business Rules and Validation

Business rules are implemented using PL/SQL procedures and database constraints to protect the quality and consistency of tourism data.

Examples of implemented validation include:

1. Visitor numbers cannot be negative.
2. Only approved data sources are accepted by the source validation procedure.
3. Source periods must pass the applicable validation checks.
4. Annual comparisons are validated against available observations.
5. Prediction datasets must pass validation before being used.
6. Invalid records are rejected with an explanation rather than loaded as valid data.
7. Database operations are subject to the project's access-control rules.

### Validation Procedures

| Procedure | Purpose |
|---|---|
| `PR_VALIDATE_VISITOR_NUMBERS` | Checks visitor numbers and rejects negative values. |
| `PR_VALIDATE_SOURCE_PERIOD` | Validates approved sources and source periods. |
| `PR_VALIDATE_ANNUAL_COMPARISON` | Checks annual comparison data. |
| `PR_VALIDATE_PREDICTION_DATASET` | Validates datasets before prediction. |

## 6. Database Triggers

The project contains **14 enabled database triggers**.

Triggers automate database actions and support data validation, integrity, and audit-related functionality.

Their responsibilities include:

- Validating inserted or updated records.
- Protecting selected database records.
- Supporting audit-history logic.
- Performing automatic database actions when specified events occur.

The audit-trigger structure is implemented. However, a committed audit-history event was not demonstrated during final verification.

## 7. User Roles and Access Control

The application and database design provide different user roles to separate responsibilities.

| Role | Responsibility |
|---|---|
| Administrator | Manages authorized system operations. |
| Data Officer | Handles permitted data-related operations. |
| Tourism Analyst | Accesses tourism analytics and reports. |
| Tourism Business User | Uses permitted tourism information and application features. |

Access control is intended to restrict operations according to user permissions.

The AI assistant uses approved, read-only Oracle views and does not provide unrestricted database access.

**Testing note:** The authorization functionality was partially verified during project testing; not every possible role and operation combination was exhaustively tested.

## 8. Tourism Analytics and Reports

The analytics component answers the eight analytical questions defined in the project proposal using available tourism data.

The analysis includes:

- Visitor trends over time.
- Highest and lowest visitor years.
- Park visit analysis.
- Tourism indicator comparisons.
- Tourism-related district and establishment information.
- Other available tourism statistics.

### Example Finding

The visitor statistics dataset identifies **2024 as the year with the highest recorded total visitor value: 150,525**.

The analysis distinguishes national visitor statistics from park visits because they represent different measures.

The analytical SQL scripts and generated charts are stored in the analytics and reporting project folders.

[Open Analytics and Reports Folder](06_Analytics_Reports/)

[Open Analytics Documentation](06_Analytics_Reports/README.md)

## 9. Tourism Demand Prediction

The project uses historical visitor statistics to estimate future visitor numbers.

Two prediction approaches were evaluated:

- Moving Average
- Linear Regression

### Model Evaluation

| Model | Mean Absolute Error (MAE) |
|---|---:|
| Moving Average | 28,257.31 |
| Linear Regression | 20,337.42 |

Linear Regression was selected because it produced the lower MAE on the evaluation performed.

### Forecast Results

| Year | Predicted Visitors |
|---|---:|
| 2025 | 121,182 |
| 2026 | 126,043 |
| 2027 | 130,903 |

The 2027 forecast is approximately 13.04% below the 2024 recorded value of 150,525.

These values are estimates generated from historical data, not guaranteed future visitor numbers.

[Open Prediction and AI Folder](07_Prediction_AI/)

[Open Prediction and AI Documentation](07_Prediction_AI/README.md)

## 10. Local AI Assistant

The project includes a local AI assistant powered by **Qwen 2.5:3b**, executed through Ollama.

The assistant allows users to ask questions about the tourism database using natural language.

### How It Works

1. A user submits a question through the web application.
2. The AI component identifies whether the question is supported.
3. Approved question patterns are mapped to predefined database queries.
4. The application retrieves information through approved Oracle views.
5. The result is presented to the user.

### Example Questions

- Which year had the highest number of visitors?
- How many visitors were recorded in 2024?
- What are the available tourism statistics?

The AI assistant is designed to use approved read-only data access rather than unrestricted SQL execution.

### Verified AI Tests

- The highest visitor year question returned 2024 with 150,525.
- The 2024 visitor question returned 150,525.
- An unsupported population question was safely rejected without accessing Oracle through an unrestricted query.

[Open Ask Your System Folder](08_Ask_Your_System/)

## 11. Web Application

The project includes a Streamlit web application that provides an interface for accessing the system.

### Main Application Pages

**Dashboard**

- Presents tourism information and project insights.

**Ask Your System**

- Allows users to ask questions about tourism data through the local AI assistant.

**Data Management**

- Provides the implemented prediction operation through the authenticated application interface.

### Running the Application

Run the following command from the main repository folder in PowerShell:

```powershell
.\.venv\Scripts\python.exe -m streamlit run ".\VisitRwanda_Intelligence\09_Web_Application\app.py"
```

Then open the following address in your browser:

```text
http://localhost:8501
```

### Requirements

- Python installed.
- Project virtual environment configured.
- Required Python packages installed.
- Oracle Database connection configured.
- Ollama installed and the required local model available for AI functionality.

The AI assistant requires the local Ollama service to be running.

[Open Web Application Folder](09_Web_Application/)

## 12. Project Structure and Navigation

The project is organized into folders for database development, data processing, business logic, analytics, prediction, AI, and the web application.

| Phase | Project Component | Folder |
|---|---|---|
| 1 | Database Setup | [01_Database_Setup](01_Database_Setup/) |
| 2 | Data Cleaning | [02_Data_Cleaning](02_Data_Cleaning/) |
| 3 | Business Rules | [03_Business_Rules](03_Business_Rules/) |
| 4 | User Access | [04_User_Access](04_User_Access/) |
| 5 | Triggers and Audit | [05_Triggers_Audit](05_Triggers_Audit/) |
| 6 | Analytics and Reports | [06_Analytics_Reports](06_Analytics_Reports/) |
| 7 | Prediction and AI | [07_Prediction_AI](07_Prediction_AI/) |
| 8 | Ask Your System | [08_Ask_Your_System](08_Ask_Your_System/) |
| 9 | Web Application | [09_Web_Application](09_Web_Application/) |

Additional documentation:

- [Triggers and Audit Documentation](05_Triggers_Audit/README.md)
- [Analytics and Reports Documentation](06_Analytics_Reports/README.md)
- [Prediction and AI Documentation](07_Prediction_AI/README.md)

## 13. Data Limitations

The results of this project should be interpreted with the following limitations:

1. Most available visitor statistics are annual, so the project cannot reliably establish quarterly or monthly seasonal demand patterns from those records.
2. Park visits and national visitor arrivals are different measures and should not be treated as interchangeable.
3. Some supplementary tourism revenue and expenditure statistics were analyzed separately and are not stored in the core destination tables.
4. Some accommodation records were excluded because they represented national aggregates rather than district-level observations.
5. Missing accommodation values should not automatically be interpreted as zero.
6. Prediction results depend on the amount, quality, and historical coverage of available data.
7. Forecasts are estimates and should be reviewed alongside actual tourism conditions before making business decisions.

## 14. Screenshots and Project Evidence

The following screenshots summarize the implementation and results of the main project phases. Click an image to open the original screenshot.

### Phase 1: Database Design

[![Database Tables](screenshots/Database%20Design/01_Database_Tables.png)](screenshots/Database%20Design/01_Database_Tables.png)

[Open Database Tables Screenshot](screenshots/Database%20Design/01_Database_Tables.png)

### Phase 2: Data Cleaning and Loading

[![Data Cleaning and Loading](screenshots/Data%20Cleaning%20and%20Loading/02_Data_Cleaning.png)](screenshots/Data%20Cleaning%20and%20Loading/02_Data_Cleaning.png)

[Open Data Cleaning Screenshot](screenshots/Data%20Cleaning%20and%20Loading/02_Data_Cleaning.png)

### Phase 3: Business Rules

[![Business Rules](screenshots/Business%20Rules/03_Business_Rules.png)](screenshots/Business%20Rules/03_Business_Rules.png)

[Open Business Rules Screenshot](screenshots/Business%20Rules/03_Business_Rules.png)

### Phase 4: Database Triggers

[![Database Triggers](screenshots/Triggers/04_Triggers.png)](screenshots/Triggers/04_Triggers.png)

[Open Triggers Screenshot](screenshots/Triggers/04_Triggers.png)

### Phase 5: User Access

[![User Access](screenshots/User%20Access/05_User_Access.png)](screenshots/User%20Access/05_User_Access.png)

[Open User Access Screenshot](screenshots/User%20Access/05_User_Access.png)

### Phase 6: Analytics

[![Analytics](screenshots/Analytics/06_Analytics.png)](screenshots/Analytics/06_Analytics.png)

[Open Analytics Screenshot](screenshots/Analytics/06_Analytics.png)

### Phase 7: Prediction

[![Prediction](screenshots/Prediction/07_Prediction.png)](screenshots/Prediction/07_Prediction.png)

[Open Prediction Screenshot](screenshots/Prediction/07_Prediction.png)

### Phase 8: AI Assistant

[![AI Assistant](screenshots/AI%20Assistant/08_AI_Assistant.png)](screenshots/AI%20Assistant/08_AI_Assistant.png)

[Open AI Assistant Screenshot](screenshots/AI%20Assistant/08_AI_Assistant.png)

### Phase 9: Web Application

[![Web Application](screenshots/Website/09_Website.png)](screenshots/Website/09_Website.png)

[Open Website Screenshot](screenshots/Website/09_Website.png)

### Complete Screenshot Evidence

[View or Download the Complete Screenshot Evidence PDF](screenshots/Screenshot%20Evidence.pdf)

## 15. Documentation and Final Deliverables

The project includes:

- Oracle SQL and PL/SQL implementation scripts.
- Database design and relational structure.
- Data staging, validation, and loading scripts.
- Business rule procedures and tests.
- Database trigger implementation.
- User access implementation.
- Analytics queries and charts.
- Prediction scripts and evaluation results.
- Local AI assistant implementation.
- Streamlit web application.
- Database ER diagram.
- Screenshot evidence.
- Final project report.

### Important Deliverable Links

- [Database ER Diagram](VisitRwanda_ERD.png)
- [Final Project Report (PDF)](28762_Isaro%20Rubagumya%20Roxane_Final%20report.pdf)
- [Complete Screenshot Evidence (PDF)](screenshots/Screenshot%20Evidence.pdf)
- [All Project Screenshots](screenshots/)
- [Database Setup](01_Database_Setup/)
- [Data Cleaning](02_Data_Cleaning/)
- [Business Rules](03_Business_Rules/)
- [User Access](04_User_Access/)
- [Triggers and Audit](05_Triggers_Audit/)
- [Analytics and Reports](06_Analytics_Reports/)
- [Prediction and AI](07_Prediction_AI/)
- [Ask Your System](08_Ask_Your_System/)
- [Web Application](09_Web_Application/)
- [Demo video in drive ]: https://drive.google.com/file/d/1mE3ntePLtaJcFFoqEMuQQiRsA5l7Zo7V/view?usp=sharing

## 16.Data Sources and References

The project uses official statistics published by the National Institute
of Statistics of Rwanda (NISR).

1. **Rwanda Establishment Census 2011**
   - Publisher: National Institute of Statistics of Rwanda (NISR).
   - Source: https://microdata.statistics.gov.rw/index.php/catalog/62/overview

2. **Rwanda Statistical Yearbook 2025**
   - Publisher: National Institute of Statistics of Rwanda (NISR).
   - Source: https://alpha.statistics.gov.rw/statistical-publications/statistical-yearbook/rwanda-statistical-yearbook-2025

3. **Rwanda Park Visits 2005â€“2024**
   - Publisher: National Institute of Statistics of Rwanda (NISR).
   - Source: NISR Statistical Yearbooks and published tourism statistics.
   - Publications: https://alpha.statistics.gov.rw/statistical-publications/statistical-yearbook
## 17. Conclusion

VisitRwanda Intelligence demonstrates how Oracle PL/SQL, Python, machine learning, and a local AI assistant can be combined to support tourism data management and analysis.

The system provides a structured approach to processing tourism datasets, enforcing database rules, generating analytical insights, and estimating future visitor numbers.

It provides a foundation for using organized tourism information to support reporting and tourism-related decision-making in Rwanda.
