# SkillMatch Rwanda
### Job Matching and Skills Gap Identification System

## Name: Nelia Pius Okumu
## ID: 28215
## FINAL PROJECT:


## 1. Project Overview

SkillMatch Rwanda is a web-based job matching and skills gap identification system developed to help jobseekers identify employment opportunities that match their qualifications, skills and experience.

Unlike traditional job-posting platforms, SkillMatch Rwanda goes beyond displaying job vacancies. It compares jobseeker profiles with employer requirements, identifies missing skills and recommends relevant training opportunities.

The system also provides labour-market analysis and employment forecasting using data from the Rwanda Labour Force Survey 2024 published by the National Institute of Statistics of Rwanda (NISR).

## 2. Project Objectives

- Develop a database-driven job matching system.
- Help jobseekers identify suitable employment opportunities.
- Identify skills gaps between jobseeker profiles and job requirements.
- Recommend training opportunities to address identified skills gaps.
- Allow employers to publish job opportunities and manage applications.
- Analyse Rwanda's labour-market and education data.
- Generate employment forecasts to support labour-market insights.
- Provide an assistant for platform questions and supported database questions.

## 3. Main Features

### Jobseeker Module
- Account registration and login.
- Profile creation and management.
- Skills and qualifications management.
- Job opportunity discovery.
- Job matching based on skills, education and experience.
- Job application management.
- Skills gap identification.
- Training recommendations.

### Employer Module
- Employer account management.
- Job opportunity publication.
- Required skills definition.
- Job application management.

### Analyst Module
- Rwanda labour-market analysis.
- Employment-status analysis.
- Education-level analysis.
- Skills-gap insights.
- Labour-market visualisations.
- Employment forecasting.

### Administrator Module
- User and role management.
- System administration.
- Database auditing and monitoring.

### Ask SkillMatch Assistant
The system integrates a locally hosted Ollama language model for conversational responses and Oracle PL/SQL functionality for supported database-related questions. Database answers are limited to the functionality implemented in the database package; the assistant should not be treated as an unrestricted source of database information.

## 4. Website Screenshots

The following screenshots show the main implemented areas of SkillMatch Rwanda.

### Homepage
![SkillMatch Rwanda homepage](Screenshots/homepage.png)

### Jobseeker Dashboard
![Jobseeker dashboard](Screenshots/jobseeker_dashboard.png)

### Job Matching, Skills and Training
![Jobseeker skills matching and training recommendations](Screenshots/jobseeker_skills_matching.png)

### Employer Dashboard
![Employer dashboard showing received applications and job listings](Screenshots/employer_dashboard.png)

### Analyst Dashboard
![Analyst dashboard showing survey metrics and labour-market charts](Screenshots/analyst_dashboard.png)

### Labour-Market Trends and Forecasting
![Labour-market trends, forecast comparison and skills-gap analysis](Screenshots/labour_market_forecasting.png)

### Ask SkillMatch Assistant
![Ask SkillMatch assistant showing a training recommendation](Screenshots/ask_skillmatch.png)

## 5. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database 21c XE | Relational database management |
| SQL and PL/SQL | Database logic, business rules and ETL |
| Python | Backend application development |
| Flask | Web application framework |
| HTML and CSS | Website structure and styling |
| JavaScript | Frontend interactivity |
| Chart.js | Data visualisation |
| Ollama | Local language-model runtime |
| Qwen2.5:0.5b | Local conversational language model |
| Ubuntu Linux | Development environment |

## 6. Database Design

The project uses a relational Oracle database with interconnected tables.

### Main Tables

- `SM_ROLES` – stores system roles.
- `SM_USERS` – stores user account information.
- `SM_JOBSEEKERS` – stores jobseeker profiles.
- `SM_EMPLOYERS` – stores employer information.
- `SM_SKILLS` – stores available skills.
- `SM_SEEKER_SKILLS` – connects jobseekers with their skills.
- `SM_JOBS` – stores job opportunities.
- `SM_JOB_REQUIRED_SKILLS` – stores skills required for each job.
- `SM_APPLICATIONS` – stores job applications.
- `SM_MATCH_RESULTS` – stores job matching results.
- `SM_SKILLS_GAP` – stores identified skills gaps.
- `SM_TRAINING` – stores training opportunities and recommendations.
- `SM_NISR_STAGING` – stores staged survey data.
- `SM_NISR_REJECTED` – stores records that fail ETL validation, together with rejection reasons.
- `SM_LFS_RECORDS` – stores transformed labour-force survey records.
- `SM_DATA_LOAD_LOG` – records ETL execution results.
- `SM_AUDIT_LOG` – stores system audit information.
- `SM_LABOUR_TREND` – stores labour-market trend information.
- `SM_FORECAST_RESULTS` – stores forecasting results.

### Analytical Views

The project includes the following views:

- `VW_SM_MATCH_OVERVIEW`
- `VW_SM_SKILLS_TRAINING`
- `VW_SM_EMPLOYMENT_ANALYSIS`
- `VW_SM_EDUCATION_ANALYSIS`
- `VW_SM_FORECAST`

### PL/SQL Packages

- `SM_ETL_PKG` – data extraction, validation, transformation and loading.
- `SM_SECURITY_PKG` – role and access control.
- `SM_RULES_PKG` – business-rule enforcement.
- `SM_MATCHING_PKG` – job matching operations.
- `SM_PREDICTION_PKG` – employment forecasting.
- `SM_ASK_PKG` – supported database question-answering functionality.
- `SM_REGISTRATION_PKG` – user registration operations.

Database triggers support automatic actions, data protection and auditing.

## 7. Data Source and ETL Process

### Data Source

- **Publisher:** National Institute of Statistics of Rwanda (NISR)
- **Dataset:** Rwanda Labour Force Survey 2024
- **Imported records:** 102,562

The source dataset was converted to CSV format for database import.

### ETL Stages

1. Import the original survey data into the raw data table.
2. Extract the required fields into the staging table.
3. Validate and transform the staged records.
4. Load records that pass the implemented validation rules into the clean labour-force table.
5. Store records that fail validation in the rejection table with a reason.
6. Record batch totals and execution status in the ETL log.

The ETL package uses `BULK COLLECT` and `FORALL` for bulk processing.

### Implemented Validation Rules

The current ETL validation checks include:

- Survey year must be 2024.
- Age must be numeric and between 0 and 110.
- Sex must use an accepted code (`1` or `2`).
- Employment status must be NULL or one of the accepted codes (`1.0`, `2.0`, `3.0`).
- Survey weight must be numeric and non-negative.

Missing values are not automatically treated as rejected records. Their treatment depends on the field and the survey structure. For example, the inspected data has missing employment-status values among respondents below age 14, and the current ETL rules allow a NULL employment status.

### Verified ETL Results

The inspected ETL batch produced the following results:

| Measurement | Result |
|---|---:|
| Raw records | 102,562 |
| Staged records | 102,562 |
| Loaded records | 102,562 |
| Rejected records | 0 |
| Duplicate source rows | 0 |

The rejection-handling mechanism is implemented in `SM_ETL_PKG` and stores failed records in `SM_NISR_REJECTED`. The inspected batch had zero rejected records because all records passed the validation conditions implemented for that batch.

**Important distinction:** Zero rejected records does not mean the source dataset contains no missing values. A missing field and a rejected record are different concepts. A record is rejected only when it fails the ETL validation rules.

## 8. Job Matching and Skills Gap Identification

The matching module evaluates jobseekers against job requirements using factors such as:

- Required skills.
- Education qualifications.
- Work experience.
- Preferred skills.

The system calculates a matching score to help jobseekers understand how well their profiles fit available opportunities.

When a required skill is missing from a jobseeker's profile, the system can identify the skills gap and recommend relevant training.

## 9. Labour-Market Analysis and Forecasting

SkillMatch Rwanda uses NISR survey data to provide insights into Rwanda's labour market.

The analytical components include:

- Employment-status distribution.
- Education-level distribution.
- Labour-market trends.
- Employment forecasting.

Two forecasting approaches were evaluated:

- Linear forecasting.
- Three-year moving-average forecasting.

The recorded evaluation results are:

| Forecasting method | Mean Absolute Error (MAE) |
|---|---:|
| Linear forecasting | 4.9058 |
| Three-year moving average | 3.8917 |

The three-year moving average produced the lower MAE in this evaluation.

## 10. Installation and Setup (Ubuntu Linux)

### Prerequisites

- Ubuntu Linux.
- Python 3.
- Oracle Database 21c XE.
- SQL Developer or another Oracle SQL client.
- Ollama, for local language-model functionality.

### Step 1: Open the project directory

If the project is located in the suggested development directory like mine:

```bash
cd ~/Pictures/SkillMatch/Website
```

### Step 2: Create and activate a virtual environment

```bash
python3 -m venv venv
source venv/bin/activate
```

### Step 3: Install Python dependencies

```bash
pip install -r requirements.txt
```

### Step 4: Configure the database connection

Create or update the `.env` file in the project directory using the following structure:

```env
DB_USER=SKILLMATCH_NEW
DB_PASSWORD=your_database_password
DB_HOST=localhost
DB_PORT=1521
DB_SERVICE=XEPDB1
SECRET_KEY=your_secret_key
```

Replace the example values with the credentials and settings for your local Oracle installation.

Do not commit `.env` or publish database passwords and secret keys in a public repository.

### Step 5: Prepare the Oracle database

1. Start the Oracle Database service or Docker container.
2. Connect to the `XEPDB1` service.
3. Connect using the project's database schema.
4. Execute the project's SQL scripts in their required order when creating a fresh database.
5. Confirm that the required tables, packages, triggers and views compile successfully.

The SQL script filenames and execution order should be taken from the actual database project folder.

### Step 6: Configure Ollama

Install Ollama using its official installation instructions, then download the model:

```bash
ollama pull qwen2.5:0.5b
```

Check that the model is available:

```bash
ollama list
```

Ensure the Ollama service is running before testing the local language-model functionality.

### Step 7: Start the Flask application

Activate the virtual environment if it is not already active:

```bash
source venv/bin/activate
```

Start the application:

```bash
python3 app.py
```

Open a browser and visit:

```text
http://127.0.0.1:5000
```

## 11. Project Structure

The main Flask application structure includes:

```text
SkillMatch-Rwanda/
├── README.md
├── Screenshots/
│   ├── homepage.png
│   ├── jobseeker_dashboard.png
│   ├── jobseeker_skills_matching.png
│   ├── employer_dashboard.png
│   ├── analyst_dashboard.png
│   ├── labour_market_forecasting.png
│   └── ask_skillmatch.png
└── Website/
    ├── app.py
    ├── database.py
    ├── requirements.txt
    ├── .env
    ├── templates/
    │   ├── index.html
    │   ├── login.html
    │   ├── register.html
    │   └── ...
    └── static/
        └── css/
            └── style.css
```

The Oracle SQL scripts are maintained as part of the database project files. Update this section with their exact folder and filenames after checking the final project directory.

The `Screenshots/` folder must remain alongside this README so the images display correctly on GitHub. The `venv/` directory contains the local Python virtual environment and should generally not be committed to Git.

## 12. Security and Data Integrity

The project includes database-level and application-level security mechanisms, including:

- User authentication.
- Role-based access control.
- PL/SQL security functionality.
- Database constraints.
- Business-rule validation.
- Audit logging.
- Protection of original survey data.

A database trigger protects the imported raw survey table against direct updates and deletions.

## 13. Project Components

The implemented project components include:

- Oracle relational database.
- PL/SQL business logic and security packages.
- Survey data staging and ETL processing.
- Data validation and rejection handling.
- Job matching.
- Skills gap identification.
- Training recommendations.
- Labour-market analysis.
- Employment forecasting.
- Flask web application.
- Local language-model integration.

## 14. Conclusion

SkillMatch Rwanda demonstrates how relational database technology, data processing, job matching and labour-market analysis can be combined into one employment-support system.

The system aims not only to connect jobseekers with employment opportunities but also to help them understand their skills gaps and identify training opportunities that can improve their employment prospects.

The use of Rwanda Labour Force Survey 2024 data provides a foundation for analysing labour-market patterns and generating insights relevant to employment and skills development.
