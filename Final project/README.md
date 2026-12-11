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
Primary Keys, Foreign Keys, and Constraints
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

# PL/SQL Packages
SELECT
    OBJECT_NAME AS PACKAGE_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_NAME, OBJECT_TYPE;

# Database Triggers

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;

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

# Data Staging and Cleaning

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'STG_HOSPITAL_OPD'
ORDER BY COLUMN_ID;

# Transaction Management / Queue History

SELECT *
FROM QUEUE_HISTORY
ORDER BY HISTORY_ID DESC
FETCH FIRST 20 ROWS ONLY;


# Chapter Four, System Implementation and User Interface
# Introduction and technologies
Chapter Four describes how DQMS was implemented as a web-based application for appointment management and patient queue operations in a healthcare setting. It covers the technologies, frontend and backend, database connectivity, authentication, role-based access, and the main interfaces.
•	Frontend: React and Vite, with HTML, CSS, and JavaScript
•	Backend: Node.js and Express.js
•	Database: Oracle Database, with PL/SQL for procedures, packages, business rules, and authorization
•	Analytics: Python with FastAPI
•	AI assistant: Ollama running the Qwen 2.5 3B model locally
Architecture
The system has four layers:
•	Presentation: the React and Vite interface, which talks to the backend over HTTP.
•	Application: Node.js and Express.js, which validate authentication, process operations, and expose endpoints for authentication, appointments, queues, dashboards, and notifications.
•	Database: Oracle, accessed through the Oracle driver, with business operations handled by DQMS packages.
•	Analytics and AI: Python and FastAPI for analysis and prediction, and the local AI assistant, whose answers depend on the user's role and permitted information.
Frontend components
Navbar, Sidebar, Dashboard, Appointments, Queue, Notifications, Analytics, Predictions, AI Assistant, and Settings.
Authentication and access control
•	Users must log in. The backend checks credentials against the system user records in Oracle and issues an authentication token.
•	Middleware verifies the token and identifies the user's username, staff ID, and role ID.
•	Administrator: manages and monitors the whole system.
•	Receptionist: registers patients, creates and confirms appointments, and checks patients in.
•	Doctor: calls waiting patients, starts and completes services, and performs permitted queue operations.
•	Department Manager: monitors department queues, waiting patients, and service performance.
•	Access is enforced in both the frontend and backend, and key operations are also protected by PL/SQL authorization rules.
Main modules
•	Appointments: receptionists search for patients, choose a department, doctor, and service, enter a future date and time, then create and confirm the appointment. The database validates it using the appointment package.
•	Queue: check-in (generates a queue ticket), call patient, start service, complete service, and skip patient. Each status transition is validated.
•	Notifications: generated for patient checked in, called, service started, service completed, and patient skipped. They appear through the notification bell and popup.
•	Dashboard: statistics depend on the user's role. Administrators see overall system information, and other roles see what is relevant to them.
•	Analytics and prediction: the Python and FastAPI component supports interpreting queue and service performance, accessed through API calls.
•	AI assistant: the local Ollama and Qwen 2.5 3B model answers questions using information available to the user's role, with no dependence on an external AI service.
Backend and database integration
The Node.js and Express.js backend connects the frontend to Oracle. Protected routes use authentication middleware, and operations run through SQL statements or PL/SQL packages, so database business rules and constraints always apply.
Chapter summary
The chapter presents DQMS as an integrated platform for healthcare appointments and patient queues, using role-based access and database-level business rules.

# Chapter Five, System Testing and Results
Introduction and objectives
Chapter Five presents the testing used to evaluate the functionality, reliability, security, and performance of DQMS. It checks that the system meets its functional requirements across authentication, role-based access control, appointment management, queue management, notifications, database operations, analytics, and the AI assistant.
The testing objectives were to verify that:
•	Users can log in with valid credentials, and inactive users cannot access the system.
•	Users can only perform operations permitted by their roles.
•	Appointments can be created and confirmed correctly.
•	The queue process works and its activities are recorded in the database.
•	Notifications are generated for relevant activities.
•	The frontend, backend, and Oracle Database work together.
•	Analytics, prediction, and the AI assistant are available.
Testing approach
Four types of testing were used:
•	Functional: the main modules perform their intended operations.
•	Database: table relationships, constraints, PL/SQL packages, triggers, and business rules.
•	Integration: communication between the React frontend, Node.js backend, Oracle Database, and Python-based services.
•	Security: authentication, account status, role-based permissions, and protection of restricted operations.
Results by area
•	Authentication: tested with registered accounts representing the four roles. Valid users could log in, and unauthorized or inactive users were blocked.
•	Role-based access: each role was confirmed to perform only its permitted operations (administrator, receptionist, doctor, department manager), and key authorization rules are enforced in PL/SQL.
•	Appointments: searching for a patient, selecting a department, doctor, and service, entering a future date and time, creating, and confirming. The appointment package applied the business rules.
•	Queue management: check-in, queue number generation, calling, starting and completing a service, and skipping when permitted. Status transitions and authorization rules were followed, and activities were recorded in the queue history table.
•	Notifications: CHECKED_IN, CALLED, SERVICE_STARTED, SERVICE_COMPLETED, and SKIPPED were tested and appear in the notification interface.
•	Database and PL/SQL: primary and foreign keys, validation constraints, packages and procedures, business rules, exception handling, triggers, authentication and authorization procedures, and queue history and audit records. The database maintains data integrity and enforces business rules.
•	Analytics and prediction: testing focused on the availability of the Python-based services and the application's access to them.
•	AI assistant: tested with the four roles. Users could submit questions and receive responses from the local Qwen 2.5 3B model through Ollama, using role-relevant information.
Data staging and cleaning results
A real hospital outpatient dataset from Mendeley Data was loaded into a staging table before processing.
Description	Number of Records
Total staging records	62,422
Clean records	62,418
Rejected duplicate records	4
Summary of testing results
All twelve test areas had the observed result Passed: user authentication, inactive account protection, role-based access, appointment creation, appointment confirmation, queue check-in, queue calling, service management, queue history, notifications, database business rules, and the AI assistant.
Overall conclusion
The major DQMS modules operate as intended. The system integrates the frontend, backend, Oracle Database, and local AI assistant, and database constraints, PL/SQL packages, and authorization rules support data integrity and controlled access. The results indicate that DQMS provides the main functionality required for appointment-based healthcare queue management.

# Chapter Six, Conclusion and Recommendations
# Introduction and project summary
Chapter Six concludes the DQMS project. It summarizes the work completed, explains how the objectives were addressed, highlights the system's contributions, identifies limitations, and gives recommendations for future improvements.
DQMS was developed to improve the management of healthcare appointments and patient queues. It is a centralized platform where staff manage appointments, check patients into queues, call patients, manage service activities, and monitor queue operations. It integrates React for the frontend, Node.js and Express.js for backend services, Oracle Database and PL/SQL for data management and business rules, and Python-based services for analytics and prediction. It also includes a locally running AI assistant using Ollama and the Qwen 2.5 3B model.
Achievement of objectives
The main objective of building a DQMS for appointment-based healthcare queue management was achieved. The specific objectives were addressed as follows:
1. Appointment management: patient appointment registration and confirmation.
2.	Queue management: check-in, queue number generation, calling patients, starting and completing services, and permitted skipping.
3.	Database management: structured storage, constraints, packages, procedures, triggers, and business rule validation in Oracle and PL/SQL.
4.	Authentication and authorization: four user roles with role-based access restrictions.
5.	Data preparation: a real outpatient dataset was staged, cleaned, and processed.
6.	Notifications: generated for important queue activities.
7.	Analytics and prediction: Python-based services provide the foundation.
8.	AI assistance: a local AI assistant responds to relevant user questions.
Contributions
•	It centralizes appointment and queue information, reducing dependence on manual queue management.
•	It introduces role-based access control for administrators, receptionists, doctors, and department managers.
•	It uses Oracle PL/SQL to enforce business rules and protect database operations.
•	It maintains queue activity history and generates notifications to improve communication.
•	It incorporates analytics, prediction-related services, and a local AI assistant to support more informed queue management.
Limitations
•	It depends on a functioning network and on the availability of its application and database services.
•	The AI assistant's responses depend on the information supplied to the local model and its capabilities.
•	Prediction accuracy depends on the quality, completeness, and relevance of the data.
•	It may need further adaptation before deployment in a real healthcare institution.
•	Further security, performance, and usability evaluations are needed before production deployment.
Recommendations
1.	Real-world deployment: deploy in a healthcare environment for evaluation and feedback.
2.	Performance improvement: optimize database queries and application services for more users and appointments.
3.	Prediction enhancement: improve models with additional high-quality historical data.
4.	Security improvement: conduct further security assessments and strengthen protection of sensitive healthcare information.
5.	System integration: consider integration with other hospital information systems where appropriate.
6.	User training: train administrators, receptionists, doctors, and department managers.
7.	Backup and recovery: establish regular database backups and tested recovery procedures.
Future enhancements
•	Patient self-service appointment booking
•	SMS or email appointment reminders, subject to institutional requirements
•	More advanced waiting-time prediction models
•	Expanded analytics and performance reporting
•	Mobile application support
•	Additional AI capabilities for operational reporting and decision support
•	More detailed system monitoring and audit reporting
These enhancements could improve the system's usability, scalability, and usefulness in healthcare environments.
Final conclusion
DQMS addresses the challenges of managing healthcare appointments and patient queues by combining modern web technologies, Oracle Database, PL/SQL business logic, Python-based analytics, and a local AI assistant. It provides appointment management, queue operations, role-based access control, notifications, and supporting analytics. Testing showed that the major modules operate as intended, so the project demonstrates how database technologies and modern application tools can support more organized and efficient healthcare queue management. DQMS is a foundation for improving appointment-based patient queue management and can be extended to support further healthcare operational requirements.


