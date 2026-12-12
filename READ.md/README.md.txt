# Rwandan Agricultural Market Prices and Food Security Intelligence System

## Project Information

**Student Name:** Iranzi Fidele  
**Student ID:** 29604  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)  
**Database Engine:** Oracle Database 21c Express Edition  
**Database Connection:** `localhost:1521/XE`

## 1. Project Overview

The Rwandan Agricultural Market Prices and Food Security Intelligence System is a database-driven analytics and decision-support application designed to monitor agricultural commodity prices across Rwanda.

The system integrates Oracle PL/SQL, Python, predictive analytics, and artificial intelligence to support farmers, traders, and government administrators in making informed decisions.

It provides historical market price analysis, abnormal price detection, commercial shipment monitoring, price forecasting, and role-based data management.

## 2. Problems Addressed

- Limited access to reliable agricultural market price information.
- Difficulty comparing commodity prices across different markets.
- Delayed identification of abnormal food price increases.
- Limited monitoring of commercial agricultural shipments.
- Difficulty predicting future commodity price movements.
- Insufficient centralized information for food security decision-making.

## 3. Project Objectives

- Centralize agricultural market price information.
- Analyze historical commodity price trends.
- Detect abnormal price fluctuations automatically.
- Support agricultural market comparisons.
- Forecast future prices using machine learning.
- Provide secure, role-based access to information.
- Support natural-language queries through an AI assistant.

## 4. Repository Structure

```
Final project/
├── sql/
│   ├── 01_schema_tables.sql
│   ├── 02_staging_and_etl.sql
│   ├── 03_security_and_rules_pkg.sql
│   ├── 04_triggers_and_audit.sql
│   ├── 05_views_and_ai.sql
│   └── 06_demo_interface_pkg.sql
├── analytics_and_ai/
│   ├── analysis_prediction_ai.ipynb
│   └── food_security_charts.png
├── app/
│   ├── .streamlit/
│   │   └── config.toml
│   └── streamlit_app.py
├── proposal/
│   └── 29604_Iranzi_fidele_finalproject.pdf
├── screenshots/
├── report.docx
├── .gitignore
└── README.md
```

## 5. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database 21c XE | Database management |
| SQL | Data retrieval and manipulation |
| PL/SQL | Business rules and database automation |
| Python | Application development and analytics |
| Streamlit | Interactive web dashboard |
| Pandas | Data processing and analysis |
| Scikit-learn | Linear regression and price forecasting |
| Ollama | Local AI assistant |
| Llama 3.2 | Natural-language processing |
| Git and GitHub | Version control |

## 6. Dataset

The project uses historical agricultural market price data containing 154,095 price records.

The data supports commodity price comparisons, regional market analysis, historical trend analysis, and predictive analytics.

Data processing includes staging, transformation, validation, and loading into the relational database.

## 7. System Users and Roles

| Role | Responsibilities |
|---|---|
| Farmer | View commodity prices and compare agricultural markets |
| Trader | Access market information and manage commercial shipments |
| Administrator | Manage system operations, business rules, and monitoring |
| AI Reader | Retrieve authorized database information using read-only access |

## 8. Main System Features

### Market Price Monitoring

Provides agricultural commodity price comparisons across different Rwandan markets.

### Bulk Shipment Management

Supports monitoring and management of commercial agricultural shipments.

### Ministry Administration

Provides administrative access to system operations and business rules.

### Analytics and Alerts

Analyzes historical price movements and detects abnormal price increases using automated database mechanisms.

### Market Map and Province Analysis

Displays geographical market distribution and provincial price-record statistics.

### Predictive Analytics

Uses Linear Regression to estimate future commodity price movements based on historical data.

Forecasts are estimates and do not guarantee future prices.

### AI Assistant

The integrated AI assistant uses Ollama and Llama 3.2 to support natural-language questions about the project and authorized agricultural market information.

The assistant is designed to generate answers dynamically using project context and available database information.

When relevant information is unavailable, the assistant should respond with "No data found."

## 9. Database Implementation

The Oracle database implementation includes:

- Relational tables and constraints.
- Primary and foreign keys.
- Sequences.
- PL/SQL procedures and functions.
- PL/SQL packages.
- Automated database triggers.
- Analytical views.
- Audit logging.
- Exception handling.
- Role-based security.
- Read-only AI database access.

## 10. Installation and Configuration

### Step 1: Configure Oracle Database

Install Oracle Database 21c Express Edition and connect using Oracle SQL Developer.

Execute the SQL scripts in numerical order, starting with `01_schema_tables.sql` and ending with `06_demo_interface_pkg.sql`.

### Step 2: Install Python Dependencies

```powershell
python -m pip install streamlit oracledb pandas scikit-learn plotly
```

Install any additional dependencies required by the application.

### Step 3: Configure Ollama

Install Ollama and download the AI model:

```powershell
ollama pull llama3.2:3b
```

### Step 4: Configure Database Credentials

Inside the `app/.streamlit/` directory, create a local file named `secrets.toml`.

```toml
AGRI_DB_PASSWORD = "your_database_password"
AGRI_AI_PASSWORD = "your_ai_reader_password"
```

Replace the placeholders with the appropriate Oracle database credentials.

Never upload `secrets.toml` to GitHub.

### Step 5: Run the Application

Navigate to the `app` directory and execute:

```powershell
python -m streamlit run streamlit_app.py
```

Open the local URL displayed in the terminal.

## 11. Security Implementation

The system implements security through:

- User authentication.
- Role-based access control.
- Database privileges.
- Read-only AI database access.
- Audit logging.
- Business rule enforcement.
- Local credential configuration.

Sensitive database credentials must not be committed to the repository.

## 12. Expected Benefits

- Improved agricultural market transparency.
- Better decision-making for farmers and traders.
- Early identification of abnormal price movements.
- Improved food security monitoring.
- Centralized agricultural market information.
- Data-driven agricultural planning.

## 13. Conclusion

The Rwandan Agricultural Market Prices and Food Security Intelligence System demonstrates the integration of Oracle PL/SQL, database security, predictive analytics, artificial intelligence, and modern web application development.

The project provides a centralized platform for agricultural market monitoring and supports informed decision-making for farmers, traders, and government administrators.

---

**Developed by:** Iranzi Fidele  
**Student ID:** 29604  
**Institution:** Adventist University of Central Africa (AUCA)  
**Course:** INSY 8311 — Database Development with PL/SQL