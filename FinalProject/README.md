# NTAIMS – Network Threat Analysis and Incident Management System

## 1. Project Overview

NTAIMS is a network threat analysis and incident management system developed to identify suspicious network traffics, detect possible attacks and support security investigations making them simple and systematic.

The project uses the CIC-IDS2017 dataset and combines Oracle PL/SQL, Python, machine learning and a Flask web application.

Its purpose is to turn raw network traffic into useful information that can help security users understand threats and manage incidents once are detected.

## 2. Main Features

- Import and validate network traffic data.
- Clean records and retain rejected data with reasons.
- Store accepted traffic in an Oracle database.
- Classify network traffic using machine learning.
- Manage detection rules, alerts and incidents.
- Control access using user roles and permissions.
- Maintain audit records and incident history.
- Present results through dashboards and analytics.
- Answer questions about stored data using a natural-language chatbot.

## 3. Technologies Used

| Area | Technology |
|---|---|
| Database | Oracle Database 21c XE |
| Database programming | PL/SQL |
| Backend | Python, Flask |
| Frontend | HTML, CSS, JavaScript |
| Data analysis | Pandas, Matplotlib |
| Machine learning | Scikit-learn |
| Model storage | Joblib |
| Chatbot | Ollama, Llama 3.2 |
| Version control | Git and GitHub |

## 4. System Architecture

The system follows this general workflow:

1. Network traffic data is obtained from the CIC-IDS2017 dataset.
2. The data is prepared and checked.
3. PL/SQL processes the records through the staging area.
4. Accepted records are stored in the main traffic table, while rejected records are retained with reasons.
5. Machine learning produces traffic predictions.
6. Database business rules support alert and incident management.
7. The Flask application presents the information to users.
8. The chatbot answers questions using approved read-only database views.

## 5. Database Design

The database is organised under the `NTAIMS` schema and contains 15 main tables:

1. APP_USERS
2. ROLES
3. USER_ROLES
4. DATASETS
5. IMPORT_BATCHES
6. STAGING_TRAFFIC
7. TRAFFIC_RECORDS
8. ML_MODELS
9. PREDICTIONS
10. DETECTION_RULES
11. ALERTS
12. INCIDENTS
13. INCIDENT_HISTORY
14. AUDIT_LOGS
15. DATA_QUALITY_LOGS

Primary keys, foreign keys and constraints maintain relationships and protect data integrity.

### Entity Relationship Diagram

![NTAIMS database design](docs/NTAIMS_ERD.png)

### Database implementation

These screenshots show the database connection, table creation and relationship verification.

![Database connection](docs/Screenshots/01_NTAIMS_CONNECTION_VERIFIED.png)

![Database tables](docs/Screenshots/02_DATABASE_TABLES_CREATED1.png.png)

![Foreign key verification](docs/Screenshots/02_VERIFY_FOREIGN_KEYS.png)

## 6. Dataset and Data Preparation

The project uses the CIC-IDS2017 dataset from the Canadian Institute for Cybersecurity.

Dataset source: https://www.unb.ca/cic/datasets/ids-2017.html

The source data was examined before loading. This included checking its structure, investigating duplicate columns and identifying data-quality problems. Oracle external tables were used to access the CSV data.

![Dataset registration](docs/Screenshots/04_DATASET_REGISTERED1.png.png)

![Duplicate column verification](<docs/Screenshots/Duplicate column verification.png>)

![Wednesday external table](<docs/Screenshots/Wednesday external table.png>)

## 7. Data Cleaning and ETL

The ETL process moves data from the staging area into the main traffic records table.

Each record is checked before acceptance. Records that fail validation are retained with rejection reasons instead of being silently discarded.

The completed Wednesday dataset loading produced the following results:

| Result | Records |
|---|---:|
| Records processed | 692,703 |
| Accepted records | 691,406 |
| Rejected records | 1,297 |

The rejected records had zero flow duration and missing flow-rate values. They were retained for data-quality investigation.

![ETL package](<docs/Screenshots/ETL pkg1.png>)

![ETL execution](<docs/Screenshots/ETL working.png>)

![ETL batch summary](docs/Screenshots/12_ETL_BATCH_SUMMARY.png.png)

![Staging processing status](docs/Screenshots/13_STAGING_PROCESSING_STATUS.png.png)

![Loaded traffic records](docs/Screenshots/14_WAREHOUSE_LOADED_RECORDS.png.png)

![Rejection reasons](docs/Screenshots/15_ETL_REJECTION_REASONS.png.png)

![Data quality analysis](docs/Screenshots/17_DATA_QUALITY_REJECTION_ANALYSIS.png.png)

Additional documentation:

- `docs/DATA_QUALITY_INVESTIGATION.md`
- `docs/ETL_CLEANING_DECISIONS.md`

**Data scope:** The completed loading results above relate to the Wednesday working-hours dataset, not all CIC-IDS2017 files.

## 8. PL/SQL, Business Rules and Security

PL/SQL handles important database operations and business rules. Packages, triggers and constraints help enforce these rules at database level.

The system includes user security, account management, alert management and incident management functionality.

Important controls include:

- Role-based access for administrators, security analysts and auditors.
- Restrictions on changing or deleting protected traffic records.
- Validation of approved traffic labels.
- Automatic threat-alert handling.
- Critical incident handling.
- Incident history and audit recording.
- Protection against unauthorised access.

### Implementation and testing evidence

![Initial system roles](docs/Screenshots/18_INITIAL_SYSTEM_ROLES.png.png)

![User security package](docs/Screenshots/19_USER_SECURITY_PACKAGE_COMPILED1.png.png)

![Alert management package](docs/Screenshots/20_ALERT_MANAGEMENT_PACKAGE_COMPILED.png.png)

![Incident management package](docs/Screenshots/21_INCIDENT_MANAGEMENT_PACKAGE_COMPILED1.png.png)

![Account management package](docs/Screenshots/22_ACCOUNT_MANAGEMENT_PACKAGE_COMPILED1.png)

![Traffic immutability trigger](docs/Screenshots/24_BUSINESS_RULE_2_TRAFFIC_IMMUTABILITY_TRIGGER1.png.png)

![Update blocked test](docs/Screenshots/25_BUSINESS_RULE_2_UPDATE_BLOCKED.png.png)

![Delete blocked test](docs/Screenshots/26_BUSINESS_RULE_2_DELETE_BLOCKED.png.png)

![Automatic threat alert test](docs/Screenshots/31_AUTO_THREAT_ALERT_TEST_PASSED1.png)

![Incident history and audit test](docs/Screenshots/33_INCIDENT_HISTORY_AUDIT_TEST_PASSED1.png)

![Unauthorised access test](docs/Screenshots/35_BUSINESS_RULE_5_UNAUTHORIZED_ACCESS_TEST1.png)

![Critical incident test](docs/Screenshots/37_AUTO_CRITICAL_INCIDENT_TEST_PASSED1.png)

![Automatic alert resolution test](docs/Screenshots/39_AUTO_RESOLVE_ALERT_TEST_PASSED1.png)

## 9. Machine Learning and Analysis

Machine learning is used to classify network traffic and identify possible malicious activity.

Two models were evaluated:

- Random Forest
- Decision Tree

Random Forest was selected because it achieved stronger macro precision, recall and F1-score, although Decision Tree achieved slightly higher accuracy.

### Random Forest evaluation

| Metric | Result |
|---|---:|
| Accuracy | 99.9364% |
| Macro Precision | 99.6431% |
| Macro Recall | 99.6499% |
| Macro F1-score | 99.6465% |

These results come from a held-out test set. The Heartbleed category had very few test records, so its individual evaluation should be interpreted carefully.

![Attack label distribution](<docs/Screenshots/Attack label distribution.png>)

![Random Forest registration script](docs/Screenshots/40_random_forest_registration_script.png)

![Random Forest registration result](docs/Screenshots/41_random_forest_registration_result.png)

The analysis notebook is located at:

`ml/NTAIMS_Analysis_Notebook.ipynb`

## 10. Web Application

The Flask web application provides an interface for users to access the system's information and management features.

Its main pages include login, dashboard, traffic records, alerts, incidents, audit logs and analytics.

### Application screenshots

**Login**

![NTAIMS login](docs/Screenshots/42_WEBSITE_LOGIN.png)

**Dashboard**

![NTAIMS dashboard](docs/Screenshots/43_WEBSITE_DASHBOARD.png)

**Traffic records**

![Traffic records](docs/Screenshots/44_WEBSITE_TRAFFIC.png)

**Alerts**

![Alerts](docs/Screenshots/45_WEBSITE_ALERTS.png)

**Incident management**

![Incident management](docs/Screenshots/46_WEBSITE_INCIDENTS.png)

**Audit logs**

![Audit logs](docs/Screenshots/47_WEBSITE_AUDIT.png)

**Analytics**

![Analytics view 1](docs/Screenshots/48_WEBSITE_ANALYTICS1.png)

![Analytics view 2](docs/Screenshots/48_WEBSITE_ANALYTICS2.png)

![Analytics view 3](docs/Screenshots/48_WEBSITE_ANALYTICS3.png)

![Analytics view 4](docs/Screenshots/48_WEBSITE_ANALYTICS4.png)

![Analytics view 5](docs/Screenshots/48_WEBSITE_ANALYTICS5.png)

![Analytics view 6](docs/Screenshots/48_WEBSITE_ANALYTICS6.png)

## 11. Natural-Language Chatbot

The chatbot allows users to ask questions about NTAIMS data using ordinary language.

It uses Ollama with Llama 3.2 to understand questions. Database answers are obtained through approved read-only views. This helps ensure that answers are based on available information and that the chatbot cannot directly change database records.

### Chatbot screenshots

![Chatbot interface](docs/Screenshots/49_CHATBOT_INTERFACE.png)

![Traffic question and answer](docs/Screenshots/50_CHATBOT_TRAFFIC_QUESTION.png)

![Attack analysis question and answer](docs/Screenshots/51_CHATBOT_ATTACK_ANALYSIS.png)

![Incident question and answer](docs/Screenshots/52_CHATBOT_INCIDENT_QUESTION.png)

## 12. Requirements Before Installation

To run the project on another computer, prepare the following:

- Oracle Database 21c XE.
- Oracle SQL Developer or another Oracle SQL client.
- Python 3.13 or a compatible version supported by the project dependencies.
- Git.
- The CIC-IDS2017 dataset files required by the project.
- Ollama and the Llama 3.2 model for chatbot functionality.

The raw and processed dataset files may need to be downloaded separately. They are not included in the Git repository because of their large size.

## 13. Installation and Setup

### Step 1: Get the project

Clone the GitHub repository:

```bash
git clone https://github.com/eliekayitare/PLSQL_2026_2027_1_E.git
```

Enter the project folder:

```bash
cd PLSQL_2026_2027_1_E/FinalProject
```

If the repository contains several student projects, use the NTAIMS project folder for the following steps.

### Step 2: Prepare Oracle Database

1. Install and start Oracle Database 21c XE.
2. Create or configure the `NTAIMS` database schema using the project's database scripts.
3. Connect to the database using the NTAIMS account.
4. Configure the Oracle directory object to point to the location of the raw dataset files on your computer.
5. Grant the required directory and database privileges.
6. Run the database setup scripts in their intended order.

**Important:** Oracle directory paths are computer-specific. Update the directory path to match the new computer. Do not copy the original computer's Windows path without checking it.

### Step 3: Prepare the dataset

Download the required CIC-IDS2017 CSV files from the official dataset source:

https://www.unb.ca/cic/datasets/ids-2017.html

Place the files in the appropriate project data folders:

- `data/raw/`
- `data/processed/`
- `data/rejected/`

Use the file names expected by the external table and ETL scripts.

### Step 4: Configure the Python environment

Open Git Bash and navigate to the web application folder:

```bash
cd backend/webapp/ntaims_webapp_starter
```

Create a virtual environment:

```bash
python -m venv ../venv
```

Activate it:

```bash
source ../venv/Scripts/activate
```

On Windows Command Prompt, the activation command is:

```bat
..\venv\Scripts\activate
```

Install the required packages:

```bash
pip install -r requirements.txt
```

### Step 5: Configure environment variables

Create a private `.env` file using `.env.example` as a guide.

Update the database connection settings and other required values to match the new computer.

Do not upload the actual `.env` file or expose database passwords and secret keys.

### Step 6: Start the web application

From the `ntaims_webapp_starter` folder, with the virtual environment activated, run:

```bash
python app.py
```

Open a browser and visit:

```text
http://127.0.0.1:5000
```

Log in using an account configured in the NTAIMS database.

### Step 7: Set up the chatbot

Install Ollama from:

https://ollama.com/

Download the required model:

```bash
ollama pull llama3.2:3b
```

Make sure Ollama is running and that the chatbot's model and connection settings match the application configuration.

The chatbot also requires the Flask application and Oracle database connection to be working.

## 14. Project Structure

The main folders are organised as follows:

```text
FinalProject/
│
├── backend/
│   └── webapp/
│
├── data/
│   ├── raw/
│   ├── processed/
│   └── rejected/
│
├── database/
│
├── docs/
│   ├── Screenshots/
│   ├── DATA_QUALITY_INVESTIGATION.md
│   ├── ETL_CLEANING_DECISIONS.md
│   └── NTAIMS_Report.pdf
│
│
├── ml/
│   └── NTAIMS_Analysis_Notebook.ipynb
│
└── README.md
```

## 15. Project Conclusion

NTAIMS brings database programming, data preparation, machine learning and web development together in one system.

It demonstrates how network traffic can be processed and analysed, how database rules can support security operations, and how results can be presented through a web application.

The project also gives importance to data quality, access control and audit records so that system activities can be reviewed and managed responsibly.