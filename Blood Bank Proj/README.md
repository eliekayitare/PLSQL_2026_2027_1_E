
# Blood Supply and Stock Out Risk Monitoring System (BSORMS)

## 1. Project Information

- Student Name: Dukuze Hubert Tobi
- Student ID: 29673
- Institution: Adventist University of Central Africa (AUCA)
- Course: INSY 8311 — Database Development with PL/SQL
- Database: Oracle Database Express Edition
- Backend: Python and FastAPI
- Frontend: HTML, CSS and JavaScript
- Artificial Intelligence: Ollama (Qwen 2.5 0.5B)

## 2. Project Overview

The Blood Supply and Stock Out Risk Monitoring System
(BSORMS) is a database-driven analytical and management
system designed to monitor blood inventory, identify
potential shortages, forecast blood demand and support
blood replenishment and distribution operations.

The system integrates Oracle PL/SQL, predictive analytics,
interactive dashboards, geographical mapping and a local
Ollama AI assistant.

Blood inventory, demand, forecasts and distribution
operations are simulated for academic purposes.

## 3. Problem Statement

Blood supply management faces several challenges:

- Delayed identification of potential blood shortages.
- Difficulty forecasting future blood demand.
- Inefficient blood replenishment processes.
- Blood wastage caused by expiration.
- Limited centralized inventory monitoring.
- Difficulty tracking blood distribution and deliveries.
- Limited access to analytical decision-support tools.

BSORMS demonstrates how database technology can
support the management of these challenges.

## 4. Project Objectives

- Monitor blood inventory across selected facilities.
- Analyze donor distribution and eligibility.
- Identify potential stock-out risks.
- Forecast future blood demand.
- Monitor expiry and historical blood wastage.
- Manage blood requests and replenishment orders.
- Track simulated blood distribution and deliveries.
- Provide geographical visualization of facilities.
- Provide database-grounded AI assistance.
- Enforce business rules and role-based security.

## 5. Dataset Information

| Dataset | Records |
|---|---:|
| Raw donor dataset | 10,000 |
| Cleaned donor records | 9,642 |
| Raw Rwanda facility records | 1,359 |
| Cleaned facility records | 1,086 |
| Combined cleaned source records | 10,728 |
| Monitored facilities | 26 |
| Simulated historical demand records | 75,920 |
| Simulated historical stock records | 75,920 |
| Forecast backtesting records | 68,432 |
| Forecast model evaluation records | 205,296 |

The donor dataset originates from India.

The healthcare facility geographical dataset represents
Rwanda and includes geographical coordinates, provinces
and districts.

Historical demand, inventory and delivery records are
simulated and do not represent actual hospital operations.

Private donor information and sensitive database backups
are excluded from the public repository.

## 6. System Architecture

The system consists of five major layers:

1. Presentation Layer — HTML, CSS and JavaScript.
2. Application Layer — Python and FastAPI.
3. Database Layer — Oracle Database and PL/SQL.
4. Analytical Layer — Forecasting and risk monitoring.
5. AI Layer — Ollama with Qwen 2.5 0.5B.

The frontend communicates with FastAPI endpoints.
FastAPI retrieves information from Oracle and executes
approved PL/SQL procedures.

Ollama generates explanations using approved database
results and project knowledge.

## 7. System Modules

### Dashboard Overview

Displays major system indicators, donor totals,
monitored facilities, inventory, stock-out risks,
historical demand and distribution statistics.

### Donor Analytics

Analyzes donor blood groups, eligibility and
donor distribution.

### Blood Inventory

Monitors simulated current, reserved and available
blood units across monitored facilities.

### Stock-Out Risk Monitoring

Classifies potential shortages into:

- STOCK_OUT
- CRITICAL
- HIGH
- MODERATE
- LOW

### Demand Forecasting

Estimates future blood demand using historical
simulated demand records.

### Blood Requests

Allows authorized hospital clinicians to submit
blood requests for their assigned facilities.

### Replenishment Orders

Allows blood bank officers to review approved
requests and reserve available source inventory.

### Expiry and Wastage

Analyzes historical simulated blood wastage and
separate legacy inventory expiry information.

### Healthcare Facility Map

Displays healthcare facilities geographically
using Leaflet and geographical coordinates.

### Distribution Management

Manages simulated delivery creation, dispatch,
completion and cancellation.

### AI Assistant

Uses Ollama to answer supported analytical
questions and explain system procedures.

### Audit Logs

Records selected database activities to support
accountability and system monitoring.

## 8. User Roles

| Role | Responsibilities |
|---|---|
| System Administrator | Monitor analytics, operations and audit logs |
| Blood Bank Officer | Review requests, create orders and manage deliveries |
| Hospital Clinician | Create and view requests for assigned facility |
| Analytics Viewer | Access analytical information without modifying records |

## 9. Business Rules

1. Only authorized hospital clinicians can create
   blood requests for their assigned facilities.

2. Requested blood quantities must be positive
   whole numbers.

3. Only authorized blood bank officers can approve
   or reject pending blood requests.

4. Approved quantities cannot exceed requested
   quantities for each individual request.

5. Replenishment orders require approved requests.

6. Source inventory must be sufficient before
   creating a replenishment order.

7. Duplicate simulated replenishment orders for
   the same request are prohibited.

8. Reserved inventory cannot exceed total inventory.

9. Completed deliveries cannot be completed again.

10. Delivery completion automatically updates
    simulated source and destination inventory.

11. Only queued deliveries can be cancelled through
    the simulated distribution workflow.

12. Unauthorized users cannot perform restricted
    management operations.

## 10. Analytical Questions

The system addresses the following questions:

1. Which blood group has the highest donor population?
2. Which facilities have the highest stock-out risk?
3. Which blood groups require replenishment?
4. Which forecasting model has the lowest prediction error?
5. Which province has the highest historical blood wastage?
6. How many simulated blood units are available?
7. How many simulated blood units have been delivered?
8. Which facilities require additional blood supplies?

## 11. Forecasting and Predictive Analytics

### Moving Average

The system compares three moving-average models:

- MA7: Seven-day moving average.
- MA14: Fourteen-day moving average.
- MA30: Thirty-day moving average.

### Burn Rate

Measures average historical blood consumption.

### Stock Coverage

Estimates how long historical closing stock may
last at the calculated burn rate.

### Gap Buffer

Compares historical closing stock against
predicted blood demand.

### Forecast Evaluation

Forecast performance is evaluated using:

- Mean Absolute Error (MAE).
- Root Mean Squared Error (RMSE).
- Mean Absolute Percentage Error (MAPE).

The model-selection evaluation selected MA14
for the simulated seven-day demand forecast.

## 12. PL/SQL Implementation

Oracle PL/SQL is used to implement:

- Stored procedures.
- Packages and package bodies.
- Database triggers.
- Exception handling.
- Transaction management.
- Business rule enforcement.
- Data transformation.
- Inventory reservation.
- Blood request processing.
- Distribution management.
- Audit logging.

Important packages include:

- BLOOD_ACCESS_RULE_PKG
- BLOOD_REQUEST_PKG
- SIM_REPLENISHMENT_PKG
- SIM_DISTRIBUTION_PKG

Analytical views support forecasting, stock-out
risk monitoring, donor statistics, inventory,
wastage and distribution analysis.

## 13. Artificial Intelligence Integration

BSORMS integrates Ollama using the Qwen 2.5 0.5B
language model.

The AI assistant supports:

- Database analytical questions.
- Blood request guidance.
- Forecasting explanations.
- User role explanations.
- Business rule explanations.
- Inventory and distribution guidance.

The assistant uses approved read-only Oracle
queries and project knowledge.

It does not execute AI-generated SQL or directly
modify database records.

Question filtering restricts unsupported topics.
AI-generated answers may contain inaccuracies
and should be checked against database evidence.

## 14. System Security

The system implements:

- Password hashing using Argon2.
- Session-based authentication.
- Account locking after repeated failed logins.
- Role-based access control.
- Backend permission enforcement.
- PL/SQL business rule validation.
- Database audit logging.
- Parameterized database operations.
- Restricted AI database access.

The application is an academic prototype and
is not certified for production healthcare use.

## 15. Technologies Used

- Oracle Database XE
- Oracle SQL Developer
- PL/SQL
- Python
- FastAPI
- Uvicorn
- Python-oracledb
- Ollama
- Qwen 2.5
- HTML5
- CSS3
- JavaScript
- Chart.js
- Leaflet
- Visual Studio Code
- Git and GitHub

## 16. Project Structure

    Blood Bank Proj/
    |
    |-- Backend/
    |   |-- app.py
    |   |-- db.py
    |   |-- auth.py
    |   |-- analytics.py
    |   |-- operations.py
    |   |-- ai_assistant.py
    |
    |-- frontend/
    |   |-- index.html
    |   |-- styles.css
    |   |-- app.js
    |
    |-- Sql/
    |-- Scripts/
    |-- Datasets/
    |-- screenshots/
    |-- Relational_1.pdf
    |-- .gitignore
    |-- README.md

## 17. Installation and Execution

Install Oracle Database XE, Python and Ollama.

Configure the Oracle schema using the SQL scripts
and appropriate source datasets.

Create a Python virtual environment:

    python -m venv .venv

Install the required Python libraries:

    .\.venv\Scripts\python.exe -m pip install fastapi uvicorn oracledb argon2-cffi ollama pandas requests shapely

Download the Ollama model:

    ollama pull qwen2.5:0.5b

Configure the environment in PowerShell:

    $env:ORACLE_USER = "BLOOD_BANK_PROJ"
    $env:ORACLE_DSN = "localhost:1521/XEPDB1"
    $env:ORACLE_PASSWORD = [System.Net.NetworkCredential]::new("", (Read-Host "Oracle password" -AsSecureString)).Password
    $env:OLLAMA_MODEL = "qwen2.5:0.5b"
    $env:OLLAMA_HOST = "http://localhost:11434"

Start the application:

    .\.venv\Scripts\python.exe -m uvicorn Backend.app:app --reload

Open the application:

    http://127.0.0.1:8000

## 18. System Testing

Testing covered the following areas:

- Database connectivity.
- Dataset validation.
- Database constraints.
- User authentication.
- Role-based permissions.
- Forecasting calculations.
- Blood request creation and approval.
- Replenishment and inventory reservation.
- Simulated delivery processing.
- Inventory reconciliation.
- Audit logging.
- AI database connectivity.
- AI project knowledge.
- Unsupported question filtering.

Testing was conducted during development using
Oracle SQL Developer and the application dashboard.

## 19. Project Limitations

- Donor data originates from India, not Rwanda.
- Blood demand and inventory records are simulated.
- Forecasting performance is evaluated on simulated data.
- Distribution operations do not connect to actual
  delivery service providers.
- Ollama response speed depends on available hardware.
- AI-generated explanations may contain inaccuracies.
- The system is not intended for clinical decisions.

## 20. Future Improvements

- Integration with authorized real-world blood supply data.
- Real-time inventory synchronization.
- Advanced predictive forecasting models.
- Automated shortage notifications.
- Integration with authorized delivery providers.
- Improved AI question understanding.
- Mobile application development.
- Additional production security controls.

## 21. Conclusion

The Blood Supply and Stock Out Risk Monitoring
System demonstrates the integration of Oracle
PL/SQL, predictive analytics, web application
development and local artificial intelligence.

The project provides a centralized platform for
analyzing blood supply, identifying potential
shortages, managing simulated replenishment
operations and monitoring blood distribution.

It demonstrates how database technologies can
support analytical decision-making and improve
the management of blood supply information.

## 22. Author

Dukuze Hubert Tobi

Student ID: 29673

Adventist University of Central Africa (AUCA)

INSY 8311 — Database Development with PL/SQL

Academic Year: 2026–2027
