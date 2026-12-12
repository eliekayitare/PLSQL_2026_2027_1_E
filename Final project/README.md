# Report: Digital Queue Management System (DQMS)
# Chapter 1: Introduction

Digital Queue Management System (DQMS) manually face long and unpredictable waits, delays in calling patients, limited visibility of department and staff performance, and extra administrative work. DQMS is a computerized platform that handles appointment registration and confirmation, patient check-in, queue number generation, patient calling, service tracking, and performance monitoring. It also includes database-level business rules, role-based access control, analytics, prediction, and an AI Assistant.
    1. Main objective: design and implement a system that improves patient appointment and queue management.
    2.	Specific objectives: build a relational database; write PL/SQL packages, procedures, functions, and triggers; implement role-based authentication; build a web application; add notifications; clean data; produce reports and visualizations; add prediction; and integrate an AI Assistant.
    3.	Roles: Administrator, Receptionist, Doctor, and Department Manager.
# Chapter 2: System Analysis and Design
    1.	Existing system problems: appointment, queue, information, performance-monitoring, and security challenges when records are manual or disconnected.
    2.	Proposed system: a centralized web application. Receptionists register patients, create and confirm appointments, and check patients in, which generates a queue number. Doctors call patients and start and complete services. Managers and administrators monitor activity.
    3.	Requirements: functional (authentication, patients, appointments, queues, notifications, reporting, prediction and AI) and non-functional (security, reliability, performance, usability, maintainability, data integrity, scalability).
    4.	Architecture: three tiers. React frontend, Node.js/Express backend, and Oracle database, plus a Python analytics layer and a local AI Assistant (Ollama with the Qwen 2.5 3B model).
    5.	Workflow: appointment creation, confirmation, check-in, calling, service start, and service completion.
    6.	Queue statuses: Waiting, Called, In Service, Completed, Skipped. Each transition is recorded in the queue history.
    7.	Access control: each role has permissions matched to its duties (for example, only receptionists create and confirm appointments and check patients in, and only doctors call, start, and complete services). All four roles can use the AI Assistant, but the data it receives is limited by role.
# Chapter 3: Database Design and PL/SQL Implementation
    1.	DBMS: Oracle Database, under the DQMS schema.
    2.	Tables (10): PATIENTS, DEPARTMENTS, STAFF, APPOINTMENTS, QUEUE_TICKETS, QUEUE_HISTORY, ROLES, SYSTEM_USERS, SERVICES, and COUNTERS.
    3.	Relationships and constraints: primary keys, foreign keys, unique, NOT NULL, and CHECK constraints keep data consistent.
    4.	PL/SQL packages: CONSTANTS_PKG, QUEUE_UTIL_PKG, QUEUE_PKG, AUDIT_PKG, REPORT_PKG, DQMS_AUTH_PKG, and APPOINTMENT_PKG.
    5.	Triggers: appointment department and status validation, queue counter and number management, queue history and status management, and protection against invalid service deactivation.
    5.	Security: application-level authentication through the backend plus database-level authorization through PL/SQL, using the DQMS_CTX application context. Disabled accounts are blocked.
    6.	Exception handling: application-defined Oracle errors are raised for rule violations, such as unauthorized actions, invalid status transitions, and doctors acting outside their permissions.
    7.	Data staging and cleaning: the Mendeley Hospital OPD dataset was loaded into the staging table STG_HOSPITAL_OPD. Of 62,422 records, 62,418 were classified as clean and 4 duplicates were rejected. Patient and doctor information was then mapped to DQMS records.
    8.	Transactions: COMMIT and ROLLBACK keep the database consistent when an operation fails.
    9.	Integration: the Node.js backend connects to Oracle through its driver and serves results to the React frontend.
# Database Schema Design
 ![alt text](<Screenshot 2026-12-11 132325.png>)


# Database Relationships
SELECT
    FK.TABLE_NAME AS CHILD_TABLE,
    FK.CONSTRAINT_NAME AS FOREIGN_KEY,
    PK.TABLE_NAME AS PARENT_TABLE,
    PK.CONSTRAINT_NAME AS REFERENCED_KEY
FROM USER_CONSTRAINTS FK
JOIN USER_CONSTRAINTS PK
    ON FK.R_CONSTRAINT_NAME = PK.CONSTRAINT_NAME
WHERE FK.CONSTRAINT_TYPE = 'R'
ORDER BY FK.TABLE_NAME;
![alt text](image.png)

# Primary Keys, Foreign Keys, and Constraints

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS
FROM USER_CONSTRAINTS
JOIN USER_CONS_COLUMNS
    USING (CONSTRAINT_NAME, TABLE_NAME)
ORDER BY TABLE_NAME, CONSTRAINT_TYPE, POSITION;
![alt text](image-1.png)


# PL/SQL Packages
SELECT
    OBJECT_NAME AS PACKAGE_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_NAME, OBJECT_TYPE;
![alt text](image-2.png)

# Database Triggers

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;

![alt text](image-3.png)

# Authentication and Authorization
SELECT
    U.USER_ID,
    U.USERNAME,
    U.STAFF_ID,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS
FROM SYSTEM_USERS U
JOIN ROLES R
    ON U.ROLE_ID = R.ROLE_ID
ORDER BY U.USER_ID;

![alt text](image-4.png)

# Data Staging and Cleaning

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'STG_HOSPITAL_OPD'
ORDER BY COLUMN_ID;

![alt text](image-5.png)

# Transaction Management / Queue History

SELECT *
FROM QUEUE_HISTORY
ORDER BY HISTORY_ID DESC
FETCH FIRST 20 ROWS ONLY;

![alt text](image-6.png)

# Chapter Four: System Implementation and User Interface

DQMS was built as a web application for appointment management and patient queue operations in a healthcare setting.

- **Technologies:** React and Vite (frontend), Node.js and Express.js (backend), Oracle Database with PL/SQL, Python with FastAPI (analytics), and Ollama running Qwen 2.5 3B locally (AI assistant).
- **Architecture:** four layers: presentation, application, database, and analytics and AI.
- **Frontend components:** Navbar, Sidebar, Dashboard, Appointments, Queue, Notifications, Analytics, Predictions, AI Assistant, and Settings.
- **Access control:** users log in and receive an authentication token. Middleware identifies their username, staff ID, and role ID. The four roles are Administrator, Receptionist, Doctor, and Department Manager. Access is enforced in the frontend and backend, and key operations are also protected by PL/SQL rules.
- **Main modules:** appointments, queue (check-in, call, start, complete, skip), notifications, role-based dashboard, analytics and prediction, and the AI assistant.
- **Integration:** protected routes use authentication middleware, and operations run through SQL or PL/SQL packages, so database rules and constraints always apply.

# Chapter Five: System Testing and Results

Testing covered functionality, reliability, security, and performance.

- **Approach:** functional, database, integration, and security testing.
- **Results:** authentication, role-based access, appointments, queue management, notifications, database and PL/SQL, analytics and prediction, and the AI assistant were all tested. Analytics testing focused on whether the Python services were available.
- **Data cleaning:** of 62,422 staging records from a Mendeley Data hospital outpatient dataset, 62,418 were clean and 4 duplicates were rejected.

| Description | Number of Records |
|---|---:|
| Total staging records | 62,422 |
| Clean records | 62,418 |
| Rejected duplicate records | 4 |

- **Outcome:** all twelve test areas were recorded as **Passed**. The major modules operate as intended and provide the main functionality needed for appointment-based healthcare queue management.

# Chapter Six: Conclusion and Recommendations

- **Project summary:** DQMS is a centralized platform for managing appointments and queues, combining the technologies above.
- **Objectives:** the main objective and all eight specific objectives were reported as achieved: appointments, queues, database management, authentication and authorization, data preparation, notifications, analytics and prediction, and AI assistance.
- **Contributions:** it centralizes appointment and queue information, adds role-based access control, enforces business rules in PL/SQL, keeps queue history with notifications, and adds analytics and a local AI assistant.
- **Limitations:** it depends on network and service availability, AI responses depend on the information supplied to the model, prediction accuracy depends on data quality, it may need adaptation for a real hospital, and further security, performance, and usability evaluation is needed before production.
- **Recommendations:** real-world deployment, performance improvement, better prediction models, security assessments, integration with other hospital systems, user training, and regular backups with tested recovery.
- **Future enhancements:** patient self-service booking, SMS or email reminders, more advanced waiting-time prediction, expanded reporting, mobile support, more AI capabilities, and more detailed monitoring and audit reporting.
- **Conclusion:** DQMS is a foundation for improving appointment-based queue management and can be extended to support further healthcare operational requirements.