# NannyConnect Rwanda
## A Database-Driven Nanny Recruitment and Employment Management System

**Student:** Himbazwe Emerance
**Student ID:** 28769
**Course:** Programming Languages / Oracle PL/SQL
**Database:** Oracle Database
**Project Type:** Database-Driven Application with AI Integration

---

# 1. Project Overview

NannyConnect Rwanda is a database-driven nanny recruitment and employment management system designed to connect parents looking for childcare services with nannies seeking employment.

The system provides a structured platform for managing nanny information, parent accounts, children, job vacancies, applications, employment contracts, services and reviews.

It uses Oracle Database and PL/SQL to manage business operations, enforce business rules, control user access, automate database activities and maintain an audit history.

The system also provides business reports, data analysis, recruitment forecasting and an AI-powered question-answering feature that allows users to ask questions about database information using normal language.

# 2. Problem Statement

Many working parents in Rwanda need reliable childcare services but may find it difficult to identify nannies with suitable qualifications, experience, skills and availability.

At the same time, people looking for nanny employment need a way to find families with available job opportunities.

Without a centralized system, managing recruitment information, applications, employment agreements and service records can become difficult.

NannyConnect Rwanda addresses this problem by providing a centralized database system for managing nanny recruitment and employment activities.

# 3. Project Objectives

The main objectives are to:

1. Develop a well-structured relational database for nanny recruitment and employment management.
2. Manage parent, nanny and administrator accounts.
3. Store and manage job vacancies and applications.
4. Enforce business rules using Oracle PL/SQL.
5. Control access according to user roles and account status.
6. Automate important database operations using triggers.
7. Maintain historical records of database changes.
8. Generate reports, answer business questions and identify useful findings.
9. Forecast future recruitment activity using historical data.
10. Provide an AI-powered interface for asking questions about database information.

# 4. System Users and Roles

The system has three main user roles.

## 4.1 Parent / Employer

Parents use the system to:

- Maintain their parent profiles.
- Post nanny job vacancies.
- Manage their own job postings.
- Review applications.
- Manage employment contracts.
- Submit reviews.

## 4.2 Nanny

Nannies use the system to:

- Maintain their nanny profiles.
- Provide experience and employment information.
- Indicate their availability.
- Associate themselves with relevant services.
- Apply for available job opportunities.

## 4.3 Administrator

Administrators are responsible for managing and supervising the system.

Their responsibilities include:

- Managing user account status.
- Running authorized data-cleaning operations.
- Accessing system reports.
- Monitoring recruitment and employment information.
- Managing administrative activities.

The database checks user roles and account status before allowing protected operations.

# 5. Public Data Source and Data Cleaning

## 5.1 Public Data Source

The project uses the Rwanda Labour Force Survey 2025 dataset from the National Institute of Statistics of Rwanda (NISR).

**Dataset identification:** `RWA-NISR-RLFS-2025-v0.1`

**Catalog record:** 125

**Source:** [National Institute of Statistics of Rwanda – Microdata Catalogue](https://microdata.statistics.gov.rw/index.php/catalog/125)

The dataset provides labour-force information used as a public data source for the project's data-cleaning and analytical component.

## 5.2 Staging and Cleaning Process

The original dataset is first loaded into the staging table:

`STG_LFS_2025`

The PL/SQL procedure `CLEAN_LFS_2025` processes the staging records and separates accepted records from rejected records.

The procedure:

- Identifies exact duplicate records.
- Retains rejected records in a separate table.
- Stores the reason for rejection.
- Rounds valid fractional CASH values to whole RWF amounts.
- Loads accepted records into the clean table.
- Checks that all staging records have been accounted for.
- Produces a cleaning report.

## 5.3 Data Cleaning Results

The completed cleaning process produced the following results:

| Category | Records |
|---|---:|
| Original staging records | 100,900 |
| Accepted clean records | 11,900 |
| Rejected duplicate records | 89,000 |
| Unaccounted records | 0 |

All 100,900 staging records were accounted for.

The reconciliation was successful.

## 5.4 Data Cleaning Techniques

The procedure uses:

- PL/SQL procedures.
- Cursors.
- `BULK COLLECT` to retrieve records in batches.
- `FORALL` to perform bulk inserts.
- SQL analytical functions for duplicate identification.
- Exception handling.
- Transaction control using `COMMIT` and `ROLLBACK`.

# 6. Database Design

The system uses Oracle relational database tables with primary keys, foreign keys, unique constraints and check constraints.

## 6.1 Main Database Tables

The project contains the following ten main application tables:

| No. | Table | Purpose |
|---:|---|---|
| 1 | USERS | Stores user account information and roles. |
| 2 | PARENTS | Stores parent and employer information. |
| 3 | NANNIES | Stores nanny profile information. |
| 4 | CHILDREN | Stores children associated with parents. |
| 5 | SERVICES | Stores childcare service categories. |
| 6 | NANNY_SERVICES | Connects nannies with the services they provide. |
| 7 | JOB_POSTINGS | Stores nanny job vacancies posted by parents. |
| 8 | APPLICATIONS | Stores nanny applications for job vacancies. |
| 9 | EMPLOYMENT_CONTRACTS | Stores employment agreement information. |
| 10 | REVIEWS | Stores reviews associated with employment. |

The system also contains supporting tables for data cleaning, staging and history, including:

- `STG_LFS_2025`
- `LFS_2025_CLEAN`
- `LFS_2025_REJECTED`
- `LFS_2025`
- `NANNY_HISTORY_AUDIT`

## 6.2 Database Relationships

The database uses foreign keys to maintain relationships between related records.

Examples include:

- A parent is associated with a user account.
- A nanny is associated with a user account.
- A parent can register multiple children.
- A parent can post multiple job vacancies.
- A nanny can submit applications for job vacancies.
- An employment contract connects the relevant parent, nanny and application.
- Nannies can be associated with multiple services.
- Reviews are associated with employment contracts and the relevant users.

The database includes primary keys, foreign keys, check constraints and unique constraints to maintain data integrity.

# 7. Implementation of the Nine Project Requirements

## Requirement 1: Database Design

A relational database was designed for NannyConnect Rwanda.

The database contains at least ten related application tables with primary keys, foreign keys and integrity constraints.

The database design supports the main operations of nanny recruitment and employment management.

## Requirement 2: Real Data and Data Cleaning

The project uses a public dataset from NISR.

A staging table stores the original records before processing.

The `CLEAN_LFS_2025` procedure cleans the data, identifies duplicates, retains rejected records with rejection reasons and loads accepted records into the clean table.

The procedure also uses `BULK COLLECT` and `FORALL` for bulk processing and produces a reconciliation report.

## Requirement 3: Business Rules

Business rules are implemented in the PL/SQL package:

`NANNY_BUSINESS_RULES`

The package includes operations for:

- Posting jobs.
- Applying for jobs.
- Updating job postings.
- Closing job postings.
- Reviewing applications.
- Managing account status.
- Generating administrator reports.
- Generating recruitment forecasts.

The package checks user permissions and validates operations before allowing database changes.

Custom application errors provide clear explanations when an operation is not permitted or when a business rule is violated.

## Requirement 4: Users, Roles and Access Control

The system supports three roles:

- PARENT
- NANNY
- ADMIN

PL/SQL procedures and packages check the user's role and account status before allowing protected operations.

Inactive accounts cannot perform authorized system activities.

Administrative operations, including data cleaning and system reporting, are restricted to administrators.

The project also uses separate restricted Oracle accounts for website and AI database access.

## Requirement 5: Automatic Actions Using Triggers

The project implements four main automatic database triggers:

| Trigger | Automatic Action |
|---|---|
| `TRG_APPLICATION_ACCEPTED` | Updates a job vacancy to FILLED when an application is accepted. |
| `TRG_VACANCY_CLOSED` | Rejects pending applications when a vacancy is closed or cancelled. |
| `TRG_CONTRACT_END_DATE` | Automatically sets the contract end date when its status changes to COMPLETED or TERMINATED and the end date is missing. |
| `TRG_INACTIVE_NANNY` | Changes a nanny's availability to UNAVAILABLE when the associated user account becomes inactive. |

These triggers automate important database operations in response to events in the system.

## Requirement 6: History and Audit

The project implements an audit mechanism using:

- `NANNY_AUDIT_CONTEXT`
- `NANNY_HISTORY_AUDIT`
- Audit triggers

The audit system records:

- The affected table.
- The affected record.
- The type of operation.
- Previous and new values.
- The actor's user ID.
- The database session user.
- The date and time of the change.

Audit information is maintained for the relevant application tables.

Sensitive password hash information is excluded from the audit values.

## Requirement 7: Answers, Charts and Findings

The project includes SQL queries and reports that answer business questions using the stored database information.

Examples include:

- How many users are registered?
- How many parents and nannies are registered?
- How many job vacancies exist?
- How many vacancies are currently open?
- How many applications have been accepted?
- How many applications are pending?
- How many employment contracts are active?
- How many employment contracts have been completed?
- What are the monthly recruitment figures?
- Which childcare services are available?

The project includes eight charts corresponding to Questions 9–16.

The chart images are stored in `screenshoot/Questions/`.

The SQL queries, findings and analysis notebook are stored in `07_answers_and_facts/`.

### Main Findings

1. **Registered users:** The system contains 1,910 user accounts, consisting of 700 parents, 1,200 nannies and 10 administrators.

2. **Job recruitment:** The database contains 1,000 job postings, including 450 open vacancies and 350 filled vacancies.

3. **Application outcomes:** The system contains 10,000 applications, including 350 accepted, 2,550 pending, 2,550 shortlisted and 4,550 rejected applications.

4. **Employment management:** The database contains 350 employment contracts, including 200 active, 100 completed and 50 terminated contracts.

5. **Nanny availability data limitation:** The current 1,200 nanny records have NULL availability status, which limits analysis of available nannies using that field.

These findings demonstrate how the database can support recruitment monitoring, employment management and decision-making.

## Requirement 8: Recruitment Prediction

The project uses historical monthly recruitment information to estimate future recruitment activity.

Two prediction methods were compared:

1. Three-Month Moving Average.
2. Linear Regression.

The models were evaluated using Mean Absolute Error (MAE).

| Prediction Method | MAE |
|---|---:|
| Three-Month Moving Average | 0.56 |
| Linear Regression | 3.57 |

The Three-Month Moving Average produced the lower MAE and was selected as the preferred method.

The December 2026 recruitment forecast produced:

- Three-Month Moving Average: approximately 30.33 recruitments.
- Linear Regression: approximately 33.2 recruitments.

The selected Moving Average forecast is rounded to approximately 30 recruitments.

The selected forecasting method is also integrated into the PL/SQL business-rules package through the administrator recruitment forecast operation.

## Requirement 9: Ask Your System

The project includes an AI-powered question-answering feature implemented using Option A: a website.

The website allows users to type questions in normal language and receive answers based on database information.

### Technologies Used

- Python
- Streamlit
- Oracle Database
- Java JDBC
- Local Ollama
- Qwen 2.5 3B model

### How It Works

1. A user enters a question in the Streamlit website.
2. Python identifies the relevant database information category.
3. The system selects an approved database view.
4. Java JDBC connects to Oracle and retrieves the information.
5. The retrieved records are passed to the local Ollama model.
6. The AI generates an answer using the retrieved database information.
7. The website displays the answer to the user.

### AI Database Views

The AI assistant reads from seven approved views:

1. `AI_SYSTEM_OVERVIEW`
2. `AI_NANNY_SUMMARY`
3. `AI_JOB_SUMMARY`
4. `AI_APPLICATION_SUMMARY`
5. `AI_EMPLOYMENT_SUMMARY`
6. `AI_MONTHLY_RECRUITMENTS`
7. `AI_SERVICE_SUMMARY`

### Read-Only Access and Security

A separate Oracle account, `NANNY_AI_READER`, is used for AI database access.

This account has permission to read only the seven approved views.

The AI assistant does not receive permission to modify database records.

The website also uses a separate restricted account, `NANNY_WEBSITE`, to execute the authorized PL/SQL system-report wrapper.

Database credentials are stored in Streamlit secrets rather than being written directly into the application source code.

The AI assistant uses retrieved database information rather than generating arbitrary SQL statements.

Unsupported questions are rejected when the requested information is not available through the approved database categories.

# 8. Website and Application Structure

The project includes a Streamlit website for interacting with the system.

The website provides:

- Database information and dashboard summaries.
- Natural-language AI questions.
- AI-generated answers based on approved database views.
- PL/SQL system-report execution.
- Display of database and PL/SQL errors.

The Python application communicates with Oracle through a Java JDBC bridge.

The AI model runs locally through Ollama.

# 9. Testing and Verification

The project includes verification scripts for the database operations and system features.

Testing and verification activities include:

- Database table and constraint verification.
- Data-cleaning procedure compilation and execution.
- Accepted and rejected record reconciliation.
- Business-rule procedure testing.
- User role and account-status validation.
- Automatic trigger testing.
- Audit record verification.
- Business reporting queries.
- Recruitment forecasting.
- AI database view and read-only security checks.
- Website execution of PL/SQL reports.
- Display of Oracle PL/SQL error messages.

### Data Cleaning Verification

| Verification | Result |
|---|---|
| Staging records | 100,900 |
| Accepted records | 11,900 |
| Rejected records | 89,000 |
| Unaccounted records | 0 |
| BULK COLLECT | Implemented |
| FORALL | Implemented |
| Reconciliation | Passed |

### Automatic Trigger Verification

The four automatic event-based triggers were verified as present and enabled in the database.

### AI Assistant Verification

The project includes tests for questions about:

- Total registered users.
- Approved nannies.
- Open job vacancies.
- Accepted applications.
- Active employment contracts.
- Monthly recruitment information.
- Childcare services.

An unsupported question about identifying the parent with the highest income is included to demonstrate handling of information that is not available through the approved AI database categories.

### PL/SQL Website Verification

The website includes PL/SQL report execution through the restricted website database account.

The application is designed to display report results and Oracle errors when an operation is unsuccessful.

# 10. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database | Relational database storage and management. |
| Oracle SQL | Database queries and reporting. |
| PL/SQL | Business rules, procedures, functions, packages and triggers. |
| Python | AI integration and application development. |
| Streamlit | Website interface. |
| Java | JDBC database connection. |
| JDBC | Communication between the application and Oracle Database. |
| Ollama | Local AI model execution. |
| Qwen 2.5 3B | Natural-language question answering. |
| PowerShell | Development and application execution. |
| Git and GitHub | Version control and project management. |

# 11. Project Folder Organization

The project is organized into files and folders according to the nine project requirements.

```text
Final Project/
│
├── 01_create_tables.sql
├── 02_data_cleaning.sql
├── 02_data_loading_report.sql
│
├── 03_business_rules.sql/
│   ├── 01_nanny_business_rules_spec.sql
│   ├── 02_nanny_business_rules_body.sql
│   └── 03_test_business_rules.sql
│
├── 04_roles_and_access/
│   └── 01_test_roles_and_access.sql
│
├── 05_automatic_actions/
│   ├── 01_create_automatic_action_triggers.sql
│   └── 02_test_automatic_action_triggers.sql
│
├── 06_history_and_audit/
│
├── 07_answers_and_facts/
│   ├── 07_findings.md
│   ├── 07_requirement_7_queries.sql
│   └── requirement_7_charts_and_findings.ipynb
│
├── 08_prediction/
│   ├── 08_prediction_data.sql
│   └── requirement_8_prediction.ipynb
│
├── 09_ask_your_system/
│   ├── 01_create_ai_views.sql
│   ├── 02_test_read_only_security.sql
│   ├── 03_ai_question_categories.md
│   ├── 04_ai_sample_questions.md
│   ├── ai_assistant.py
│   ├── app.py
│   └── OracleConnectionTest.java
│
├── screenshoot/
│   ├── Requirements/
│   └── Questions/
│
├── NannyConnect_ER_Diagram.png
├── NannyConnect_Rwanda_Project_Report.pdf
└── README.md
```

Private configuration files, passwords, temporary files and compiled files should not be committed to the public Git repository.

# 12. Running the Application

## 12.1 Database Setup

1. Open Oracle SQL Developer.
2. Connect to the NANNYCONNECT database.
3. Execute the database creation script.
4. Execute the data staging and data-cleaning scripts.
5. Execute the business-rule package specification and body.
6. Execute the roles and access-control scripts.
7. Execute the automatic trigger scripts.
8. Execute the history and audit scripts.
9. Execute the reporting and prediction scripts.
10. Create and verify the AI database views and restricted application accounts.

Use the requirement-specific SQL scripts in the project folders.

## 12.2 AI Website Setup

Install the Python dependencies required by the application:

```powershell
python -m pip install streamlit pandas requests
```

Install Java and configure the Oracle JDBC driver.

The project uses the Oracle JDBC driver `ojdbc11.jar`.

Configure the required database credentials in the local Streamlit secrets configuration:

```text
09_ask_your_system/.streamlit/secrets.toml
```

Do not publish database passwords or private credentials.

Make sure Oracle Database and Ollama are running locally.

The AI model used by the project is:

```text
qwen2.5:3b
```

From the `09_ask_your_system` folder, start the website using:

```powershell
python -m streamlit run .\app.py
```

Open the local website in a browser:

```text
http://localhost:8501
```

# 13. Project Findings and Decision Support

NannyConnect Rwanda demonstrates how database information can support recruitment monitoring and employment management.

The system provides information about:

- Registered parents and nannies.
- Job vacancy statuses.
- Application outcomes.
- Employment contract statuses.
- Recruitment trends.
- Childcare services.

The findings and charts help administrators understand the current recruitment situation and identify areas that may require attention.

The recruitment forecast provides an estimated future recruitment value based on historical information.

# 14. Project Limitations

The system was developed as an academic database project and has some limitations:

- The AI assistant can answer only questions supported by its approved database views.
- The recruitment forecast is based on available historical recruitment information.
- The website requires a working local Oracle Database connection.
- The AI assistant requires Ollama and the selected local model to be available.
- The current website demonstration uses a supplied administrator user ID for PL/SQL report authorization rather than a complete public user-login system.
- The current nanny records have missing availability status values, limiting availability analysis.

# 15. Conclusion

NannyConnect Rwanda demonstrates how Oracle Database and PL/SQL can be used to develop a practical database-driven recruitment and employment management system.

The project combines relational database design, public data cleaning, business-rule enforcement, role-based access control, automatic triggers, historical auditing, reporting, forecasting and AI integration.

The system provides a structured way to manage nanny recruitment activities while demonstrating how database technologies can support a real-world problem in Rwanda.

The AI-powered Ask Your System feature further improves accessibility by allowing users to ask questions about available database information using normal language.

Overall, the project demonstrates the application of database development, PL/SQL programming, data analysis and AI technologies to a real-world problem in Rwanda.

---

**Project:** NannyConnect Rwanda
**Student:** Himbazwe Emerance
**Student ID:** 28769
**Database:** Oracle Database
**Project Branch:** `28769_emerance_himbazwe_project`
