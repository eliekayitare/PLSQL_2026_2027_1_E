# NannyConnect Rwanda
## A Database-Driven Nanny Recruitment and Employment Management System

**Student:** Himbazwe Emerance
**Student ID:** 28769
**Course:** PL/SQL
**Database:** Oracle Database

---

# 1. Project Overview

NannyConnect Rwanda is a database-driven nanny recruitment and employment management system designed to connect parents looking for childcare services with nannies seeking employment.

The system manages user accounts, nanny profiles, parent information, children, services, job postings, applications, employment contracts, and reviews.

It also provides database security, automatic actions, audit history, reporting, recruitment predictions, and an AI-powered feature called Ask Your System.

# 2. Problem Statement

Many working parents in Rwanda need reliable information when searching for nannies to care for their children. At the same time, nannies need a platform where they can find employment opportunities and present their qualifications and experience.

Without a centralized system, recruitment information can be difficult to manage, applications can be poorly tracked, and employment records may not be properly maintained.

NannyConnect Rwanda addresses these challenges through a structured database system that supports nanny recruitment and employment management.

# 3. Project Objectives

The main objectives are to:

1. Design a relational database for nanny recruitment and employment management.
2. Use real public data and apply data cleaning techniques.
3. Implement business rules using PL/SQL.
4. Provide role-based access and account validation.
5. Automate important business processes using database triggers.
6. Maintain an audit history of important database changes.
7. Generate reports and answer business questions using SQL.
8. Compare prediction methods and forecast successful recruitments.
9. Provide an AI assistant that answers questions about approved system data.

# 4. System Users and Roles

The system supports three main user roles.

| Role | Responsibilities |
|---|---|
| Parent / Employer | Register, post nanny jobs, manage applications, and review completed employment. |
| Nanny | Maintain a nanny profile and apply for available jobs. |
| Administrator | Manage accounts, oversee the system, access administrative reports, and perform authorized administrative operations. |

# 5. Database Design

The database was designed using relational database principles. It contains 15 tables, including the main business tables and supporting tables for data cleaning and auditing.

## 5.1 Main Database Tables

| Table | Purpose |
|---|---|
| USERS | Stores user account information and roles. |
| PARENTS | Stores parent or employer information. |
| NANNIES | Stores nanny profile information. |
| CHILDREN | Stores information about children associated with parents. |
| SERVICES | Stores available childcare services. |
| NANNY_SERVICES | Connects nannies with the services they provide. |
| JOB_POSTINGS | Stores nanny job opportunities posted by parents. |
| APPLICATIONS | Stores nanny applications for job postings. |
| EMPLOYMENT_CONTRACTS | Stores employment agreement information. |
| REVIEWS | Stores reviews and ratings. |
| STG_LFS_2025 | Stores raw staged public dataset records. |
| LFS_2025_CLEAN | Stores accepted cleaned dataset records. |
| LFS_2025_REJECTED | Stores rejected records and rejection reasons. |
| LFS_2025 | Stores processed public labour force data. |
| NANNY_HISTORY_AUDIT | Stores database change history and audit information. |

The database uses primary keys, foreign keys, and constraints to maintain data integrity and relationships.

## 5.2 Entity Relationship Diagram

The Entity Relationship Diagram shows the relationships between the main database entities.

![NannyConnect Entity Relationship Diagram](NannyConnect_ER_Diagram.png)

# 6. Requirement 2: Public Data and Data Cleaning

NannyConnect uses real public data from the Rwanda National Institute of Statistics (NISR).

**Dataset:** Rwanda Labour Force Survey 2025
**Source:** NISR Microdata Catalog
**Dataset identifier:** RWA-NISR-RLFS-2025-v0.1

The dataset was loaded into a staging table before being processed.

## 6.1 Data Cleaning Process

The PL/SQL procedure `CLEAN_LFS_2025` performs the data cleaning process.

The process includes:

- Loading raw public data into the staging table.
- Checking records for validity.
- Identifying duplicate records.
- Separating accepted and rejected records.
- Recording rejection reasons.
- Loading valid records into the cleaned dataset.
- Producing a reconciliation report.

## 6.2 Data Cleaning Results

| Description | Records |
|---|---:|
| Raw staging records | 100,900 |
| Accepted clean records | 11,900 |
| Rejected records | 89,000 |
| Exact duplicate rejections | 89,000 |
| Unaccounted records | 0 |

The reconciliation confirms that all 100,900 raw records were accounted for.

The cleaning procedure also checks administrative authorization before allowing the cleaning operation.

## 6.3 Data Cleaning Evidence

![Requirement 2 - Data Cleaning](screenshoot/Requirements/R2_Data_Cleaning.png)

Additional evidence:

- `screenshoot/Requirements/R2_01_Raw_Staging.png`
- `screenshoot/Requirements/R2_02_Cleaning_Procedure.png`
- `screenshoot/Requirements/R2_03_Loaded_Rejected_Report.png`
- `screenshoot/Requirements/R2_04_Rejection_Reconciliation.png`

# 7. Requirement 3: PL/SQL Business Rules

The system implements business rules using the PL/SQL package `NANNY_BUSINESS_RULES`.

The package contains procedures for managing important recruitment operations.

## 7.1 Implemented Business Operations

1. `POST_JOB` – Allows authorized parents to post jobs.
2. `APPLY_FOR_JOB` – Allows eligible nannies to apply for open jobs.
3. `UPDATE_OWN_JOB` – Allows parents to update their own job postings.
4. `CLOSE_OWN_JOB` – Allows parents to close their own job postings.
5. `REVIEW_APPLICATION` – Allows authorized application review operations.
6. `ADMIN_SET_ACCOUNT_STATUS` – Allows administrators to manage account status.
7. `ADMIN_SYSTEM_REPORT` – Provides an administrative system report.
8. `ADMIN_RECRUITMENT_FORECAST` – Provides the selected recruitment prediction.

## 7.2 Business Rule Enforcement

The package checks user roles, account status, ownership, job availability, and application conditions.

Custom application errors are used to prevent unauthorized or invalid operations.

Examples include:

- Inactive users cannot perform protected operations.
- Users cannot perform operations outside their assigned roles.
- Nannies must meet the required profile and approval conditions before applying.
- Applications can only be submitted for open jobs.
- Parents can only update or close their own job postings.

## 7.3 Verification Results

The business-rule verification tests recorded:

**7 PASS / 0 FAIL**

![Requirement 3 - Business Rules Verification](screenshoot/Requirements/R3_01_Business_Rules_Verification.png)

# 8. Requirement 4: Roles and Access Control

The system implements role-based access control to protect database operations.

The main roles are:

- Parent / Employer
- Nanny
- Administrator

The system checks both the user's role and account status before allowing protected operations.

## 8.1 Security Controls

The implemented controls include:

- Active account validation.
- Role validation.
- Restriction of unauthorized operations.
- Administrative-only access to protected operations.
- Prevention of users accessing operations belonging to other roles.

The data cleaning procedure also requires an authorized administrator.

## 8.2 Verification Evidence

![Requirement 4 - Roles and Access Control](screenshoot/Requirements/R4_01_Roles_and_Access_Control.png)

# 9. Requirement 5: Automatic Database Actions

The system uses database triggers to automate important business events.

Four event-based triggers were implemented.

| Trigger | Automatic Action |
|---|---|
| TRG_APPLICATION_ACCEPTED | Updates a job posting to FILLED when an application is accepted. |
| TRG_VACANCY_CLOSED | Rejects pending applications when a vacancy is closed. |
| TRG_CONTRACT_END_DATE | Updates a contract to COMPLETED when its end date is reached. |
| TRG_INACTIVE_NANNY | Updates a nanny's availability when the associated user account becomes inactive. |

These triggers reduce the need for manual updates and help maintain consistent database information.

## 9.1 Verification Evidence

![Requirement 5 - Automatic Triggers](screenshoot/Requirements/R5_01_Automatic_Triggers.png)

# 10. Requirement 6: History and Audit

NannyConnect maintains an audit history of important database changes.

The audit system records changes to ten business tables.

## 10.1 Audit Information

The audit system records:

- Audit ID.
- Table name.
- Record ID.
- Action type.
- Old values.
- New values.
- Actor user ID.
- Database session user.
- Date and time of the change.

The system uses the `NANNY_AUDIT_CONTEXT` package to identify the user responsible for a database operation.

Sensitive password hash information is excluded from the audit values.

## 10.2 Audit Evidence

![Requirement 6 - History and Audit](screenshoot/Requirements/R6_01_History_and_Audit.png)

# 11. Requirement 7: Business Questions and Data Visualization

The system uses SQL queries and reports to answer business questions about nanny recruitment and employment.

Eight questions were answered and visualized.

## 11.1 Business Questions

1. How many nannies are registered in the system?
2. How many nannies are available?
3. How are available nannies distributed by district?
4. What are the job categories?
5. How many job vacancies exist by status?
6. How many applications exist by status?
7. What percentage of job vacancies were successfully filled?
8. How many successful recruitments occurred each month?

## 11.2 Charts and Results

### Question 9: Registered Nannies

![Registered Nannies](screenshoot/Questions/Req7_01_Q9_Registered_Nannies.png)

### Question 10: Available Nannies

![Available Nannies](screenshoot/Questions/Req7_02_Q10_Available_Nannies.png)

### Question 11: Available Nannies by District

![Available Nannies by District](screenshoot/Questions/Req7_03_Q11_Available_Nannies_By_District.png)

### Question 12: Job Categories

![Job Categories](screenshoot/Questions/Req7_04_Q12_Job_Categories.png)

### Question 13: Job Vacancies by Status

![Job Vacancies by Status](screenshoot/Questions/Req7_05_Q13_Job_Vacancies_By_Status.png)

### Question 14: Applications by Status

![Applications by Status](screenshoot/Questions/Req7_06_Q14_Applications_By_Status.png)

### Question 15: Successful Fill Percentage

![Successful Fill Percentage](screenshoot/Questions/Req7_07_Q15_Successful_Fill_Percentage.png)

### Question 16: Successful Recruitments per Month

![Successful Recruitments per Month](screenshoot/Questions/Req7_08_Q16_Successful_Recruitments_Per_Month.png)

## 11.3 Main Findings

The analysis provides the following findings:

1. The system contains registered nanny and parent information that can be used to support recruitment activities.
2. Job postings and applications have different statuses, allowing administrators to monitor recruitment progress.
3. The recruitment reports provide monthly successful recruitment information that can support future planning.

# 12. Requirement 8: Recruitment Prediction

The system uses historical successful recruitment data to forecast future recruitment activity.

Two prediction methods were compared:

1. Three-Month Moving Average.
2. Linear Regression.

## 12.1 Prediction Method Comparison

The prediction methods were evaluated using Mean Absolute Error (MAE).

| Prediction Method | MAE |
|---|---:|
| Three-Month Moving Average | 0.56 |
| Linear Regression | 3.57 |

The Three-Month Moving Average achieved the lower MAE and was selected as the prediction method.

## 12.2 December 2026 Predictions

| Prediction Method | December 2026 Forecast |
|---|---:|
| Three-Month Moving Average | 30.33 |
| Linear Regression | 33.2 |

**Selected prediction method:** Three-Month Moving Average

**Predicted successful recruitments for December 2026:** 30

The selected prediction method is integrated into the PL/SQL procedure `ADMIN_RECRUITMENT_FORECAST`.

## 12.3 Prediction Evidence

![Requirement 8 - Prediction](screenshoot/Requirements/R8_Prediction.png)

# 13. Requirement 9: Ask Your System (AI Assistant)

NannyConnect includes an AI-powered feature called **Ask Your System**.

It allows users to ask questions about system information using natural language.

The assistant uses approved Oracle database views to retrieve information.

## 13.1 Technologies Used

- Streamlit for the application interface.
- Ollama for local AI model execution.
- Qwen 2.5:3B as the language model.
- Oracle Database for system information.
- Java JDBC for database connectivity.

## 13.2 Database Security

The AI assistant uses a dedicated read-only database account:

`NANNY_AI_READER`

The assistant retrieves information through approved database views rather than receiving unrestricted access to the database tables.

The approved views include:

- `AI_APPLICATION_SUMMARY`
- `AI_EMPLOYMENT_SUMMARY`
- `AI_JOB_SUMMARY`
- `AI_MONTHLY_RECRUITMENTS`
- `AI_NANNY_SUMMARY`
- `AI_SERVICE_SUMMARY`
- `AI_SYSTEM_OVERVIEW`

## 13.3 Example AI Question and Answer

**Question:**

How many nanny records are in the system?

**AI Answer:**

The total number of nanny records in the system is 840.

**Database source:** `AI_NANNY_SUMMARY`

This test demonstrates that the assistant can answer a natural-language question using information from an approved database view.

## 13.4 AI Assistant Evidence

![Requirement 9 - Ask Your System AI Assistant](screenshoot/Requirements/R9_AI_Assistant.png)

# 14. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database | Relational database management. |
| SQL | Database creation, querying, and reporting. |
| PL/SQL | Business rules, procedures, packages, and triggers. |
| Python | Application and prediction development. |
| Jupyter Notebook | Prediction method comparison and forecasting. |
| Streamlit | Ask Your System application interface. |
| Ollama | Local AI model execution. |
| Qwen 2.5:3B | Natural-language question processing. |
| Java JDBC | Oracle database connectivity. |
| Git and GitHub | Version control and project submission. |

# 15. Project Structure

The main project files are organized as follows:

```text
Final Project/
│
├── 01_create_tables.sql
│
├── 02_data_cleaning.sql
├── 02_data_loading_report.sql
│
├── 03_business_rules/
│
├── 04_roles_and_access/
│
├── 05_automatic_actions/
│
├── 06_history_and_audit/
│
├── 07_business_questions/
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
│
└── README.md
```

# 16. Project Demonstration Video

The video demonstrates the NannyConnect Rwanda project, its database implementation, main requirements, and system features.

**Project Demonstration:** NannyConnect Rwanda

https://drive.google.com/file/d/1y1EPpuAmjJL1zWysVjfZwbLe-rU2Y0T4/view?usp=drive_link

# 17. Conclusion

NannyConnect Rwanda demonstrates how Oracle Database, SQL, and PL/SQL can be used to develop a database-driven nanny recruitment and employment management system.

The project includes relational database design, public data cleaning, business rules, role-based access control, automatic database actions, audit history, business reporting, recruitment prediction, and an AI-powered natural-language assistant.

The system is designed to support the management of nanny recruitment activities and provide useful information for administrative decision-making.

---

**Project:** NannyConnect Rwanda
**Student ID:** 28769
**Course:** PL/SQL