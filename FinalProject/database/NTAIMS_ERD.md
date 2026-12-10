
# NTAIMS(Network Threat Analysis and Incident Management System)

## Database Entity Relationship Design

### 1. Project Overview

**Project Name:** Network Threat Analysis and Incident Management System (NTAIMS)

NTAIMS is a network security system that analyses network traffic, identifies potentially malicious activity, generates alerts, manages security incidents, and maintains accountability through auditing.

The database uses Oracle Database and PL/SQL as its core. Python supports machine learning, analytics, visualizations, and the read-only natural-language query feature.

## 2. Database Design Summary

The database contains 15 entities:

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

The design separates raw imported data from validated traffic records. This allows PL/SQL to validate and convert imported values while retaining rejected records and their rejection reasons.

---

## 3. Entity Definitions

### 3.1 APP_USERS

Stores accounts of people who access NTAIMS.

| Attribute | Description |
|---|---|
| user_id (PK) | Unique user identifier |
| username | Unique username |
| email | Unique email address |
| password_hash | Securely stored password hash |
| account_status | ACTIVE or INACTIVE |
| created_at | Account creation timestamp |

### 3.2 ROLES

Stores the system's access roles.

| Attribute | Description |
|---|---|
| role_id (PK) | Unique role identifier |
| role_name | Unique role name |
| description | Role responsibilities |

Initial roles:

- SECURITY_ANALYST
- SYSTEM_ADMINISTRATOR
- AUDITOR

### 3.3 USER_ROLES

Associates users with their assigned roles.

| Attribute | Description |
|---|---|
| user_id (PK, FK) | References APP_USERS |
| role_id (PK, FK) | References ROLES |
| assigned_at | Role assignment timestamp |

Role rules:

- A user may have multiple roles.
- An AUDITOR cannot be assigned another role.
- A SYSTEM_ADMINISTRATOR may also be a SECURITY_ANALYST.
- These cross-row restrictions will be enforced through PL/SQL.

### 3.4 DATASETS

Stores information about the datasets used by NTAIMS.

| Attribute | Description |
|---|---|
| dataset_id (PK) | Unique dataset identifier |
| dataset_name | Dataset name |
| source_name | Original data source |
| source_url | Dataset source URL |
| description | Dataset description |
| created_at | Dataset registration timestamp |

### 3.5 IMPORT_BATCHES

Tracks individual dataset file imports.

| Attribute | Description |
|---|---|
| batch_id (PK) | Unique import batch identifier |
| dataset_id (FK) | References DATASETS |
| file_name | Imported file name |
| import_date | Import timestamp |
| total_rows | Number of rows received |
| accepted_rows | Number of accepted rows |
| rejected_rows | Number of rejected rows |
| batch_status | Import processing status |

### 3.6 STAGING_TRAFFIC

Temporarily stores imported CSV records before validation.

All 77 numeric feature values are initially stored as VARCHAR2 so that malformed numeric values can be examined and rejected by PL/SQL rather than causing the entire import to fail.

| Attribute | Description |
|---|---|
| staging_id (PK) | Unique staging record identifier |
| batch_id (FK) | References IMPORT_BATCHES |
| source_row_number | Original row number in the source file |
| All 77 feature columns | Raw imported feature values, stored as VARCHAR2 |
| actual_label | Original dataset label, stored as VARCHAR2 |
| processing_status | PENDING, ACCEPTED, or REJECTED |
| rejection_reason | Explanation for rejection |
| staged_at | Time the row entered staging |

Constraints and rules:

- UNIQUE(batch_id, source_row_number).
- Processing status must be PENDING, ACCEPTED, or REJECTED.
- Accepted rows are transferred into TRAFFIC_RECORDS.
- Rejected rows remain in staging with their rejection reasons.
- The original CSV files are also preserved in the project data lake.
- Staging records are not deleted simply because they are rejected.

### 3.7 TRAFFIC_RECORDS

Stores validated network traffic records.

Each record references the staging record from which it was successfully processed.

| Attribute | Description |
|---|---|
| traffic_id (PK) | Unique traffic record identifier |
| staging_id (FK, UNIQUE) | References STAGING_TRAFFIC |
| batch_id (FK) | References IMPORT_BATCHES |
| 77 numeric feature columns | Validated network traffic attributes |
| actual_label | Actual dataset label; nullable for future unlabeled traffic |
| created_at | Record creation timestamp |

#### Actual CIC-IDS2017 traffic attributes

The dataset contains 78 columns: 77 numeric features and one classification label.

The following names are normalized into lowercase snake_case for Oracle column names.

| No. | Original dataset column | Oracle data type |
|---:|---|---|
| 1 | Destination Port | NUMBER(19,0) |
| 2 | Flow Duration | NUMBER(19,0) |
| 3 | Total Fwd Packets | NUMBER(19,0) |
| 4 | Total Backward Packets | NUMBER(19,0) |
| 5 | Total Length of Fwd Packets | NUMBER(19,0) |
| 6 | Total Length of Bwd Packets | NUMBER(19,0) |
| 7 | Fwd Packet Length Max | NUMBER(19,0) |
| 8 | Fwd Packet Length Min | NUMBER(19,0) |
| 9 | Fwd Packet Length Mean | NUMBER(19,0) |
| 10 | Fwd Packet Length Std | NUMBER(19,0) |
| 11 | Bwd Packet Length Max | NUMBER(19,0) |
| 12 | Bwd Packet Length Min | NUMBER(19,0) |
| 13 | Bwd Packet Length Mean | NUMBER(19,0) |
| 14 | Bwd Packet Length Std | NUMBER(19,0) |
| 15 | Flow Bytes/s | BINARY_DOUBLE |
| 16 | Flow Packets/s | BINARY_DOUBLE |
| 17 | Flow IAT Mean | NUMBER(19,0) |
| 18 | Flow IAT Std | NUMBER(19,0) |
| 19 | Flow IAT Max | NUMBER(19,0) |
| 20 | Flow IAT Min | NUMBER(19,0) |
| 21 | Fwd IAT Total | NUMBER(19,0) |
| 22 | Fwd IAT Mean | NUMBER(19,0) |
| 23 | Fwd IAT Std | NUMBER(19,0) |
| 24 | Fwd IAT Max | NUMBER(19,0) |
| 25 | Fwd IAT Min | NUMBER(19,0) |
| 26 | Bwd IAT Total | NUMBER(19,0) |
| 27 | Bwd IAT Mean | NUMBER(19,0) |
| 28 | Bwd IAT Std | NUMBER(19,0) |
| 29 | Bwd IAT Max | NUMBER(19,0) |
| 30 | Bwd IAT Min | NUMBER(19,0) |
| 31 | Fwd PSH Flags | NUMBER(19,0) |
| 32 | Bwd PSH Flags | NUMBER(19,0) |
| 33 | Fwd URG Flags | NUMBER(19,0) |
| 34 | Bwd URG Flags | NUMBER(19,0) |
| 35 | Fwd Header Length | NUMBER(19,0) |
| 36 | Bwd Header Length | NUMBER(19,0) |
| 37 | Fwd Packets/s | BINARY_DOUBLE |
| 38 | Bwd Packets/s | BINARY_DOUBLE |
| 39 | Min Packet Length | NUMBER(19,0) |
| 40 | Max Packet Length | NUMBER(19,0) |
| 41 | Packet Length Mean | NUMBER(19,0) |
| 42 | Packet Length Std | NUMBER(19,0) |
| 43 | Packet Length Variance | NUMBER(19,0) |
| 44 | FIN Flag Count | NUMBER(19,0) |
| 45 | SYN Flag Count | NUMBER(19,0) |
| 46 | RST Flag Count | NUMBER(19,0) |
| 47 | PSH Flag Count | NUMBER(19,0) |
| 48 | ACK Flag Count | NUMBER(19,0) |
| 49 | URG Flag Count | NUMBER(19,0) |
| 50 | CWE Flag Count | NUMBER(19,0) |
| 51 | ECE Flag Count | NUMBER(19,0) |
| 52 | Down/Up Ratio | NUMBER(19,0) |
| 53 | Average Packet Size | NUMBER(19,0) |
| 54 | Avg Fwd Segment Size | NUMBER(19,0) |
| 55 | Avg Bwd Segment Size | NUMBER(19,0) |
| 56 | Fwd Avg Bytes/Bulk | NUMBER(19,0) |
| 57 | Fwd Avg Packets/Bulk | NUMBER(19,0) |
| 58 | Fwd Avg Bulk Rate | NUMBER(19,0) |
| 59 | Bwd Avg Bytes/Bulk | NUMBER(19,0) |
| 60 | Bwd Avg Packets/Bulk | NUMBER(19,0) |
| 61 | Bwd Avg Bulk Rate | NUMBER(19,0) |
| 62 | Subflow Fwd Packets | NUMBER(19,0) |
| 63 | Subflow Fwd Bytes | NUMBER(19,0) |
| 64 | Subflow Bwd Packets | NUMBER(19,0) |
| 65 | Subflow Bwd Bytes | NUMBER(19,0) |
| 66 | Init_Win_bytes_forward | NUMBER(19,0) |
| 67 | Init_Win_bytes_backward | NUMBER(19,0) |
| 68 | act_data_pkt_fwd | NUMBER(19,0) |
| 69 | min_seg_size_forward | NUMBER(19,0) |
| 70 | Active Mean | NUMBER(19,0) |
| 71 | Active Std | NUMBER(19,0) |
| 72 | Active Max | NUMBER(19,0) |
| 73 | Active Min | NUMBER(19,0) |
| 74 | Idle Mean | NUMBER(19,0) |
| 75 | Idle Std | NUMBER(19,0) |
| 76 | Idle Max | NUMBER(19,0) |
| 77 | Idle Min | NUMBER(19,0) |

The four rate attributes are stored as BINARY_DOUBLE because they contain floating-point values. The other 73 attributes are stored as NUMBER(19,0), based on the inspected dataset types.

The duplicate Fwd Header Length column found in the original CSV header has been removed from the processed structure. Only one copy is retained.

**Machine-learning rule:** actual_label is the target variable during supervised model training. It must not be used as an input feature, to prevent target leakage.

### 3.8 ML_MODELS

Stores machine-learning model information.

| Attribute | Description |
|---|---|
| model_id (PK) | Unique model identifier |
| model_name | Model name |
| model_version | Model version |
| training_date | Model training date |
| model_path | Model file location |
| accuracy | Model accuracy |
| precision_score | Precision metric |
| recall_score | Recall metric |
| f1_score | F1 score |
| model_status | Model status |

### 3.9 PREDICTIONS

Stores machine-learning predictions made on traffic records.

| Attribute | Description |
|---|---|
| prediction_id (PK) | Unique prediction identifier |
| traffic_id (FK, UNIQUE) | References TRAFFIC_RECORDS |
| model_id (FK) | References ML_MODELS |
| predicted_label | Predicted traffic class |
| confidence_score | Prediction confidence |
| prediction_date | Prediction timestamp |

For the operational system, one traffic record receives one stored prediction from the selected model. Different models can still be compared during model evaluation without storing competing operational predictions for the same traffic record.

### 3.10 DETECTION_RULES

Stores configurable rules used to identify suspicious traffic.

| Attribute | Description |
|---|---|
| rule_id (PK) | Unique rule identifier |
| rule_name | Unique rule name |
| description | Rule explanation |
| condition_type | Type of detection condition |
| threshold_value | Configured threshold |
| severity | Rule severity |
| is_active | Whether the rule is active |
| created_by (FK) | References APP_USERS |
| created_at | Rule creation timestamp |

Rules will be evaluated against actual traffic attributes. PL/SQL will enforce rule-management permissions and validation.

### 3.11 ALERTS

Stores security alerts generated by predictions, detection rules, or both.

| Attribute | Description |
|---|---|
| alert_id (PK) | Unique alert identifier |
| traffic_id (FK) | References TRAFFIC_RECORDS |
| prediction_id (FK, nullable) | References PREDICTIONS |
| rule_id (FK, nullable) | References DETECTION_RULES |
| severity | Alert severity |
| alert_status | Alert processing status |
| generated_at | Alert generation timestamp |

Constraints and rules:

- Every alert must reference the traffic record that caused it.
- An alert may originate from a prediction, a detection rule, or both.
- At least one of prediction_id or rule_id must be supplied.
- A supplied prediction must belong to the same traffic_id recorded by the alert; this consistency will be enforced through PL/SQL.
- Alerts are retained even when later classified as false positives.

### 3.12 INCIDENTS

Stores security incidents created from alerts.

| Attribute | Description |
|---|---|
| incident_id (PK) | Unique incident identifier |
| alert_id (FK, UNIQUE) | References ALERTS |
| assigned_user_id (FK) | References APP_USERS |
| incident_title | Incident title |
| incident_description | Incident details |
| incident_status | OPEN, UNDER_INVESTIGATION, or CLOSED |
| created_at | Incident creation timestamp |
| closed_at | Incident closure timestamp |

Rules:

- One alert can produce at most one incident.
- Only authorized Security Analysts may classify and manage incidents.
- An incident must be assigned to an eligible user.
- Closing an incident must record the closure timestamp.

### 3.13 INCIDENT_HISTORY

Stores the history of incident status changes.

| Attribute | Description |
|---|---|
| history_id (PK) | Unique history record identifier |
| incident_id (FK) | References INCIDENTS |
| changed_by (FK) | References APP_USERS |
| old_status | Previous incident status |
| new_status | New incident status |
| change_note | Explanation of the change |
| changed_at | Change timestamp |

### 3.14 AUDIT_LOGS

Maintains accountability by recording important system actions.

| Attribute | Description |
|---|---|
| audit_id (PK) | Unique audit record identifier |
| user_id (FK, nullable) | References APP_USERS; nullable for system actions |
| action_type | INSERT, UPDATE, DELETE, LOGIN, or other action |
| table_name | Affected database table |
| record_id | Identifier of affected record |
| old_values | Previous values, where applicable |
| new_values | New values, where applicable |
| action_date | Action timestamp |

Audit records must not be modified or deleted by ordinary application users.

### 3.15 DATA_QUALITY_LOGS

Records data quality problems discovered during import and validation.

| Attribute | Description |
|---|---|
| quality_log_id (PK) | Unique quality log identifier |
| batch_id (FK) | References IMPORT_BATCHES |
| staging_id (FK, nullable) | References STAGING_TRAFFIC |
| row_reference | Source row reference |
| issue_type | Type of data quality issue |
| issue_description | Explanation of the issue |
| detected_at | Detection timestamp |
| resolution_status | Current resolution status |

Examples of recorded issues:

- Missing values
- Invalid numeric values
- Undefined or infinite flow rates
- Duplicate records
- Rejected records

The original imported row and its rejection reason remain available in STAGING_TRAFFIC.

---

## 4. Entity Relationships and Cardinalities

| Parent entity | Child entity | Relationship |
|---|---|---|
| APP_USERS | USER_ROLES | One-to-many |
| ROLES | USER_ROLES | One-to-many |
| DATASETS | IMPORT_BATCHES | One-to-many |
| IMPORT_BATCHES | STAGING_TRAFFIC | One-to-many |
| IMPORT_BATCHES | TRAFFIC_RECORDS | One-to-many |
| STAGING_TRAFFIC | TRAFFIC_RECORDS | One-to-zero-or-one |
| IMPORT_BATCHES | DATA_QUALITY_LOGS | One-to-many |
| STAGING_TRAFFIC | DATA_QUALITY_LOGS | One-to-many, optional |
| TRAFFIC_RECORDS | PREDICTIONS | One-to-zero-or-one |
| ML_MODELS | PREDICTIONS | One-to-many |
| TRAFFIC_RECORDS | ALERTS | One-to-many |
| PREDICTIONS | ALERTS | One-to-many, optional |
| DETECTION_RULES | ALERTS | One-to-many, optional |
| ALERTS | INCIDENTS | One-to-zero-or-one |
| APP_USERS | INCIDENTS | One-to-many |
| INCIDENTS | INCIDENT_HISTORY | One-to-many |
| APP_USERS | INCIDENT_HISTORY | One-to-many |
| APP_USERS | AUDIT_LOGS | One-to-many |
| APP_USERS | DETECTION_RULES | One-to-many |

---

## 5. Business Rules and PL/SQL Enforcement

The following rules will be implemented through PL/SQL packages, procedures, functions, triggers, and constraints.

1. Only active accounts may perform authorized system operations.
2. Users may only perform actions allowed by their assigned roles.
3. An Auditor cannot receive another role.
4. Only authorized administrators may manage accounts, roles, and detection rules.
5. Imported traffic must pass validation before entering TRAFFIC_RECORDS.
6. Rejected records must remain available with rejection reasons.
7. A traffic record may receive only one operational prediction.
8. Every alert must identify its originating traffic record.
9. An incident must be linked to an existing alert.
10. An alert may have at most one incident.
11. Only eligible Security Analysts may manage incidents.
12. Incident status changes must be recorded in INCIDENT_HISTORY.
13. Important database changes must be recorded in AUDIT_LOGS.
14. Ordinary application users must not modify or delete audit records.

---

## 6. Planned Automatic Trigger Actions

The implementation will demonstrate at least four distinct trigger-driven actions:

1. **Audit trigger:** Automatically records important changes to protected business records.
2. **Incident history trigger:** Records old and new incident statuses whenever an incident status changes.
3. **Audit protection trigger:** Prevents unauthorized modification or deletion of audit records.
4. **Import batch summary trigger:** Keeps accepted and rejected batch counters synchronized when staging records change processing status.

The exact trigger events and exceptions will be finalized during PL/SQL implementation to avoid duplicate or conflicting logic.

---

## 7. Data Import and Processing Workflow

1. Register the dataset in DATASETS.
2. Create an IMPORT_BATCHES record for each source file.
3. Load all original CSV rows into STAGING_TRAFFIC.
4. Assign each row its batch identifier and source row number.
5. Validate numeric values, required fields, and data quality using PL/SQL.
6. Record validation problems in DATA_QUALITY_LOGS.
7. Mark valid records as ACCEPTED and transfer them into TRAFFIC_RECORDS.
8. Mark invalid records as REJECTED and retain their rejection reasons in staging.
9. Update the batch processing summary.
10. Use validated traffic records for detection, machine learning, reporting, and incident management.

The raw CSV files remain preserved in the project data lake.

---

## 8. Security and Access Control

### Security Analyst

- View network traffic and alerts.
- Investigate alerts.
- Classify alerts as incidents or false positives.
- Update incident status and investigation notes.
- Cannot manage user accounts or roles.
- Cannot delete audit records.

### System Administrator

- Manage user accounts and role assignments.
- Manage detection rules and system settings.
- Perform authorized administrative operations.
- May also be assigned the Security Analyst role.

### Auditor

- Read-only access to authorized reports and audit records.
- Cannot modify business records.
- Cannot receive any additional role.

Access restrictions will be enforced by PL/SQL rather than relying only on the user interface.

---

## 9. Analytics, Machine Learning, and Ask Your System

### Analytics

Oracle views and SQL queries will support analysis of:

- Benign and malicious traffic distributions.
- Attack categories and frequencies.
- Traffic characteristics associated with different attack labels.
- Alert and incident trends.
- Data quality and import statistics.

At least three findings will be derived from actual dataset analysis.

### Prediction

At least two machine-learning methods will be evaluated and compared using appropriate metrics.

The selected model will be used by the operational system to predict traffic classifications. Model predictions will be stored in PREDICTIONS.

The actual dataset label will not be supplied as an input feature.

### Ask Your System

Users will be able to ask questions in ordinary language.

The AI component will:

- Translate supported questions into read-only database queries.
- Retrieve information from approved Oracle views.
- Explain results in understandable language.
- Avoid inventing facts not returned by the database.
- Never execute INSERT, UPDATE, DELETE, or other write operations.

---

## 10. Design Decisions

- The original CIC-IDS2017 CSV files are preserved.
- The processed dataset retains one Fwd Header Length column because the original header contained a duplicate.
- Raw imported values are stored separately from validated traffic records.
- Rejected records are retained in staging with their reasons.
- Missing values are handled according to the requirements of individual attributes.
- Undefined flow rates are not automatically replaced with zero.
- Repeated rows are investigated rather than blindly deleted.
- The actual dataset label is treated as the supervised learning target.
- Operational predictions are linked to the model that generated them.
- Alerts directly reference the traffic record that caused them.
- PL/SQL is responsible for business rules, security, validation, and database automation.

---

## 11. Implementation Direction

The project will use:

- Oracle Database for persistent data storage.
- PL/SQL for business logic, validation, security, packages, procedures, functions, cursors, triggers, and audit operations.
- Python for data preparation, machine learning, model evaluation, visualizations, and the natural-language assistant.
- SQL Developer as the primary database development and demonstration environment.

The database design will be implemented and tested incrementally, with each stage documented and committed to Git.
