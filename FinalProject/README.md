# Rwanda Elderly Care and Benefits Management System (RECBMS)

## INSY 8311 – Database Development with PL/SQL

**Student Name:** Umwali Keza Kenia  
**Student ID:** 29079  
**Database:** Oracle Database  
**Pluggable Database:** XEPDB1  
**Database Schema:** RECBMS_USER  

---

## 1. Project Overview

The Rwanda Elderly Care and Benefits Management System (RECBMS) is a database-driven application designed to support the management of social assistance and benefits for older people in Rwanda.

The system manages older-person beneficiary registration, benefit applications, application decisions, financial payments, food benefits, healthcare assistance, and beneficiary follow-ups.

It uses Oracle PL/SQL to implement business rules, data validation, user access control, automatic database actions, and audit history. It also includes analytical reporting, demand prediction, and a natural-language question-answering feature.

The system recognizes that some older people may face difficulties accessing digital services. Therefore, Social Workers are responsible for registering beneficiaries and managing assistance on their behalf.

## 2. Project Objectives

The main objectives are to:

- Design and implement a relational database for elderly care and benefits management.
- Clean and load data from a public Rwanda dataset.
- Implement business rules using PL/SQL procedures and packages.
- Introduce user roles and access control.
- Automate important database actions using triggers.
- Maintain an audit history of important database changes.
- Analyze benefit applications and beneficiary information.
- Predict future benefit application demand.
- Provide a natural-language interface that answers questions using authorized database views.

## 3. Main System Features

### 3.1 Beneficiary Management

- Register older-person beneficiaries.
- Validate beneficiary information.
- Enforce the minimum eligibility age of 60 years.
- Maintain beneficiary records.

### 3.2 Benefit Application Management

- Submit benefit applications.
- Review and decide applications.
- Track application statuses.
- Manage different benefit categories.

### 3.3 Financial Assistance

- Process financial benefit payments.
- Record payment information.
- Track paid and unpaid approved financial assistance.

### 3.4 Food Benefits

- Record food benefit usage.
- Manage food suppliers.
- Track food assistance provided to beneficiaries.

### 3.5 Healthcare Assistance

- Record healthcare assistance.
- Manage healthcare service providers.
- Track scheduled, provided, and cancelled healthcare assistance.

### 3.6 Beneficiary Follow-ups

- Record follow-up activities.
- Track follow-up statuses.
- Maintain information about Social Workers handling beneficiaries.

### 3.7 Notifications and Automatic Actions

Database triggers automatically perform important actions, including creating notifications and updating payment statuses when related application decisions change.

### 3.8 Audit and History

The system records important INSERT, UPDATE, and DELETE operations on selected tables to support accountability and traceability.

### 3.9 Analytical Reporting

The system provides SQL queries, charts, and analytical findings to help understand beneficiaries, applications, financial assistance, and benefit demand.

### 3.10 Demand Prediction

The system compares two prediction methods:

- Three-Month Moving Average
- Linear Regression

The selected method is used to estimate future application demand.

### 3.11 Ask Your System

The system includes a Streamlit website where users can ask questions in normal language.

A locally running Ollama language model interprets questions, while Python retrieves information from approved Oracle database views. The feature is designed to answer using project data rather than inventing database facts.

## 4. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database | Database management |
| PL/SQL | Business logic, procedures, packages, triggers, and validation |
| SQL | Database queries and analytical reporting |
| Python | Data processing, prediction, and application integration |
| Jupyter Notebook | Analytical charts and demand prediction |
| Streamlit | Web application interface |
| Ollama | Local language model |
| Git and GitHub | Version control and project management |

## 5. Dataset and Data Preparation

### 5.1 Dataset Source

The project uses data from the Rwanda National Data Archive.

**Dataset:** Integrated Household Living Conditions Survey (EICV7), 2023–2024 – VUP.

**Source:** National Institute of Statistics of Rwanda (NISR).

**Dataset link:**

https://www.quality.dashboard.statistics.gov.rw/index.php/catalog/121/datafile/f1

### 5.2 Data Cleaning and Loading

The project uses staging tables and PL/SQL data-cleaning procedures to validate, clean, and load the source data.

The data-cleaning process includes:

- Cleaning and standardizing values.
- Validating person records.
- Validating direct-support records.
- Identifying invalid records.
- Recording rejection reasons.
- Generating data-quality reports.
- Loading accepted records into clean tables.

### 5.3 Data Quality Results

The verified data-cleaning results are:

| Dataset | Raw Records | Accepted Records | Rejected Records |
|---|---:|---:|---:|
| Person | 15,039 | 15,039 | 0 |
| Direct Support | 1,003 | 1,000 | 3 |
| **Total** | **16,042** | **16,039** | **3** |

The three rejected direct-support records are retained in the rejection table with their rejection information.

**Data-cleaning evidence**

![Data Cleaning Results](screenshots/03_data_cleaning.jpeg)

## 6. Database Design

The database uses related tables with primary keys, foreign keys, and integrity constraints to maintain data consistency.

The main business tables include:

- ROLES
- SYSTEM_USERS
- BENEFICIARIES
- BENEFIT_TYPES
- BENEFIT_APPLICATIONS
- BENEFIT_PAYMENTS
- SERVICE_PROVIDERS
- HEALTHCARE_ASSISTANCE
- BENEFIT_USAGE
- BENEFICIARY_FOLLOWUPS

Additional tables support data staging, data quality reporting, notifications, audit history, and demand forecasting.

### 6.1 Database Tables

![Database Tables](screenshots/01_database_tables.jpeg)

### 6.2 Database Constraints

![Database Constraints](screenshots/02_database_constraints.jpeg)

### 6.3 Data Population

![Data Population](screenshots/04_data_population.jpeg)

### 6.4 User Roles

The system defines three main roles:

| Role | Responsibility |
|---|---|
| ADMINISTRATOR | Manages system administration and authorized operations |
| SOCIAL_WORKER | Registers beneficiaries and manages their assistance |
| OLDER_PERSON | Represents an older-person account within the system |

Social Workers perform beneficiary registration and assistance management on behalf of older people.

![User Roles](screenshots/06_user_roles.jpeg)

### 6.5 Eligibility Rule

A beneficiary must be at least 60 years old to qualify for registration under the system's age eligibility rule.

## 7. PL/SQL Business Rules

The `RECBMS_BUSINESS_PKG` package implements the main business operations.

It includes procedures for:

1. Creating benefit types.
2. Registering beneficiaries.
3. Submitting benefit applications.
4. Deciding benefit applications.
5. Processing benefit payments.
6. Recording food benefit usage.
7. Recording healthcare assistance.
8. Recording beneficiary follow-ups.

The procedures validate input data and raise clear application-specific errors when business rules are violated.

![Business Rules](screenshots/05_business_rules.jpeg)

## 8. User Roles and Access Control

The project implements authentication and authorization functionality using PL/SQL packages.

Access checks ensure that users have the appropriate role and account status before performing protected operations.

The system includes checks for administrator, Social Worker, and older-person access, as well as active account and login validation.

![User roles and account statuses](screenshots/06_user_roles_and_status.png)

## 9. Automatic Database Triggers

The project implements automatic triggers for important database events.

Examples include:

- `TRG_FOLLOWUP_NOTIFICATION` – creates a notification when a beneficiary follow-up is recorded.
- `TRG_HEALTHCARE_NOTIFICATION` – creates a notification when healthcare assistance is recorded.
- `TRG_FOOD_USAGE_NOTIFICATION` – creates a notification when food benefit usage is recorded.
- `TRG_CANCEL_REJECTED_PAYMENTS` – updates related payments when an application is rejected or cancelled.
- `TRG_BENEFICIARY_REG_DATE` – handles beneficiary registration-date automation.

These triggers reduce the need for users to perform certain database actions manually.

![Automatic Triggers](screenshots/07_automatic_triggers.jpeg)

## 10. Audit and History Management

The system uses the `SYSTEM_AUDIT_HISTORY` table to record important database changes.

The audit implementation includes six triggers:

- `TRG_AUDIT_BENEFICIARIES`
- `TRG_AUDIT_BENEFIT_APPLICATIONS`
- `TRG_AUDIT_BENEFIT_PAYMENTS`
- `TRG_AUDIT_BENEFIT_USAGE`
- `TRG_AUDIT_HEALTHCARE_ASSISTANCE`
- `TRG_AUDIT_BENEFICIARY_FOLLOWUPS`

The audit table stores information such as the database user, action type, affected table, record identifier, action description, old values, new values, and action date.

**Audit trigger verification**

![Audit Triggers](screenshots/08_audit_triggers.png)

## 11. Analytical Reporting and Findings

The project includes analytical SQL queries, charts, and written findings.

The following are the main findings from the project database:

### Finding 1: Beneficiary Distribution

The project database contains 5,002 registered older-person records across 30 districts. Gasabo has the highest number of registered beneficiaries, with 170 records.

### Finding 2: Benefit Application Status

The analytical results report:

- Approved applications: 7,201
- Pending applications: 2,399
- Rejected applications: 1,801

### Finding 3: Most Requested Assistance

The reported application distribution by benefit category is:

| Benefit Category | Applications |
|---|---:|
| Financial | 4,001 |
| Healthcare | 4,000 |
| Food | 4,000 |

### Finding 4: Financial Assistance

The reported approved financial allowances are:

| Description | Amount (RWF) |
|---|---:|
| Total approved allowances | 215,567,124 |
| Amount paid | 86,832,544.80 |
| Amount unpaid | 128,734,579.20 |

### Finding 5: Beneficiary Age Distribution

| Age Group | Number of Beneficiaries |
|---|---:|
| 60–69 | 1,673 |
| 70–79 | 2,029 |
| 80–89 | 1,300 |

The 70–79 age group has the highest number of beneficiaries.

**Note:** These findings describe the records and results in the project database. They should not be interpreted as national statistics for all older people in Rwanda.

**Analytical findings evidence**

![Analytical Findings](screenshots/09_analytical_findings.png)

## 12. Demand Prediction

The project compares two methods for predicting future benefit application demand.

### 12.1 Prediction Methods

1. Three-Month Moving Average
2. Linear Regression

The historical monthly application data covers 24 months, from November 2024 to October 2026.

The final six months, May to October 2026, are used as the test period.

### 12.2 Model Evaluation

The models are evaluated using Mean Absolute Error (MAE).

| Prediction Method | MAE |
|---|---:|
| Three-Month Moving Average | 10.95 |
| Linear Regression | 7.39 |

Linear Regression produces the lower MAE and is selected as the better-performing method in this comparison.

**Model comparison evidence**

![Demand Prediction Model Comparison](screenshots/10_model_comparison.png)

### 12.3 Forecast Result

The selected model predicts approximately **510 benefit applications for January 2027**.

The prediction is made available through the database view `VW_ADMIN_DEMAND_FORECAST`.

The forecast can help administrators plan staff workloads and prepare sufficient resources.

**January 2027 forecast evidence**

![January 2027 Demand Forecast](screenshots/10_demand_prediction.png)

**Note:** The forecast is an estimate based on historical data. Its accuracy is not guaranteed, and actual future demand may differ.

## 13. Ask Your System – Natural-Language Question Answering

The project includes a Streamlit application that allows users to ask questions about RECBMS using normal language.

### 13.1 How It Works

1. A user enters a question through the website.
2. The local Ollama language model helps interpret the question.
3. Python identifies the relevant approved database view.
4. Oracle retrieves the requested information.
5. The application presents the answer to the user.

### 13.2 Data Access Restrictions

The AI data-retrieval component is designed to use only approved project-created views.

The database account used for AI data retrieval has read-only access. The question-answering feature does not use the AI account to insert, update, or delete database records.

Unsupported questions are rejected rather than answered with invented database information.

### 13.3 Approved Data Categories

The application supports questions about:

- Beneficiaries
- Benefit applications
- Financial assistance
- Food benefit usage
- Healthcare assistance
- Beneficiary follow-ups
- Service providers
- Demand forecasts

### 13.4 Example Questions

Users can ask questions such as:

- How many beneficiaries are in the Northern Province?
- How many financial applications have been approved?
- How much money has been paid for approved financial applications?
- How many food benefit usages were recorded in Rubavu?
- How many active food suppliers are in Rubavu?
- How many healthcare assistance records have been provided?
- How many benefit applications are pending?
- What is the predicted number of applications for January 2027?

**Ask Your System website evidence**

![Ask Your System Website](screenshots/11_ask_your_system.png)

## 14. Project Folder Structure

The main project files are organized as follows:

```text
FinalProject/
│
├── README.md
├── screenshots/
│   ├── 01_database_tables.png
│   ├── 02_database_constraints.png
│   ├── 03_data_cleaning.png
│   ├── 04_data_population.png
│   ├── 05_business_rules.png
│   ├── 06_user_roles.png
│   ├── 07_automatic_triggers.png
│   ├── 08_audit_triggers.png
│   ├── 09_analytical_findings.png
│   ├── 10_model_comparison.png
│   ├── 10_demand_prediction.png
│   └── 11_ask_your_system.png
│
├── database/
│   ├── 01_create_tables.sql
│   ├── 02_data_cleaning_and_loading.sql
│   ├── 03_data_population.sql
│   ├── 04_business_rules.sql
│   ├── 05_users_roles_and_access.sql
│   │
│   ├── 06_automatic_actions/
│   │   ├── 01_create_automatic_triggers.sql
│   │   └── 02_test_automatic_triggers.sql
│   │
│   ├── 07_history_and_audit/
│   │   ├── 01_create_audit_history.sql
│   │   └── 02_test_audit_history.sql
│   │
│   ├── 08_analytical/
│   │   ├── 08_analytical_charts.ipynb
│   │   ├── 08_analytical_findings.md
│   │   └── 08_analytical_queries.sql
│   │
│   ├── 09_demand_prediction/
│   │   ├── 09_demand_prediction.ipynb
│   │   └── 09_demand_prediction.sql
│   │
│   └── 10_ask_your_system/
│       ├── ai_data_retrieval.py
│       ├── app.py
│       ├── question_logic.py
│       └── test_ai_data_retrieval.py
│
├── .streamlit/
│   └── secrets.toml
│
├── .gitignore
└── test_app_connection.py
```

**Security note:** The `.streamlit/secrets.toml` file contains private database connection settings. It must not be uploaded to GitHub or shared publicly. The `.gitignore` file should exclude secrets, virtual environments, and other private or generated files.

## 15. Installation and Execution

### 15.1 Prerequisites

Before running the project, ensure that the following are installed and configured:

- Oracle Database with the XEPDB1 service.
- Oracle SQL Developer or another Oracle SQL client.
- Python 3.
- Git.
- Ollama.
- A compatible local Ollama model, such as `llama3.2:3b`.

### 15.2 Database Setup

1. Start Oracle Database.
2. Connect to the XEPDB1 service.
3. Use the `RECBMS_USER` schema.
4. Execute the database scripts in the required implementation order.
5. Confirm that the required tables, packages, triggers, views, and supporting objects are valid.

The main SQL scripts are located in the `database/` directory. The automatic-action and audit scripts are in their respective subdirectories.

### 15.3 Python Environment Setup

Open PowerShell in the `FinalProject` directory.

Create a virtual environment if one does not already exist:

```powershell
py -m venv .venv
```

Activate the environment:

```powershell
.venv\Scripts\Activate.ps1
```

Install the Python packages required by the application:

```powershell
py -m pip install streamlit oracledb pandas requests matplotlib scikit-learn
```

### 15.4 Configure Database Connection

Create the private configuration file:

```text
.streamlit/secrets.toml
```

Add the Oracle connection settings required by the application. Use your own database credentials and connection details.

**Do not put real passwords or private connection settings in this README or in public GitHub files.**

### 15.5 Start Ollama

Ensure Ollama is installed and running.

Download the model used by the application:

```powershell
ollama pull llama3.2:3b
```

The application uses the local Ollama service at:

```text
http://localhost:11434/api/chat
```

### 15.6 Run the Streamlit Application

From the `FinalProject` directory, with the virtual environment activated, run:

```powershell
streamlit run database/10_ask_your_system/app.py
```

Keep the terminal running while using the website.

Streamlit will provide a local address in the terminal. Open that address in your web browser to access the application.

## 16. Testing and Verification

The project includes SQL and Python testing scripts for important system components.

Examples include:

- Data-cleaning and loading verification.
- Business-rule procedure testing.
- User-role and access-control testing.
- Automatic-trigger testing.
- Audit-history testing.
- AI data-retrieval testing.
- Natural-language question testing.

Tests for database operations that create or modify sample records were performed with rollback where appropriate to avoid retaining test records.

## 17. Security Considerations

The project applies several security measures:

- Role-based access checks.
- Active-account validation.
- Business-operation authorization.
- Read-only access for the AI data-retrieval account.
- Restricted AI access to approved database views.
- Clear error handling for unsupported or invalid operations.
- Protection of private database credentials.

Private configuration files and passwords should never be committed to a public repository.

## 18. Limitations

- The analytical findings describe the project's database records and are not a complete representation of every older person in Rwanda.
- Prediction results depend on historical application data and may differ from actual future demand.
- The natural-language interface depends on the local Ollama service being available.
- The question-answering feature is limited to its approved data categories and database views.
- Database access and application functionality depend on the correct Oracle and Python configurations.

## 19. Conclusion

The Rwanda Elderly Care and Benefits Management System demonstrates how Oracle Database, PL/SQL, Python, and analytical tools can be combined to manage elderly care and social assistance information.

The project provides structured beneficiary and benefit management, automated database operations, access control, audit history, analytical reporting, demand prediction, and a natural-language interface.

It demonstrates the use of database development and data analysis techniques to support the management of social assistance services for older people in Rwanda.

---

## Project Demonstration Video

[Watch the RECBMS Project Demonstration](https://drive.google.com/file/d/1GE1LHzzxKzwJAg3ScG-DuN0IEVBaQBYT/view?usp=drive_link)

**Project:** Rwanda Elderly Care and Benefits Management System (RECBMS)  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Umwali Keza Kenia  
**Student ID:** 29079