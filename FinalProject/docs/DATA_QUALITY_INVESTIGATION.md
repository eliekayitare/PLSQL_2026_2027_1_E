# NTAIMS – Data Quality Investigation

## 1. Purpose

This document records the investigation of the CIC-IDS2017 dataset
before importing it into the Network Threat Analysis and Incident
Management System (NTAIMS).

The purpose is to identify data-quality problems, understand their
effects and establish justified cleaning decisions.

The original dataset files are preserved in the data/raw directory.
Investigation and preparation are performed on copies in
data/processed.

## 2. Dataset Overview

The dataset contains eight CSV files representing network traffic
collected across different weekdays and attack scenarios.

| Measurement | Result |
|---|---:|
| Number of files | 8 |
| Total records | 2,830,743 |
| Original columns | 79 |
| Duplicate column identified | Fwd Header Length |

The Fwd Header Length column appears twice in the original structure.
The duplicate columns were found to contain identical values during
the investigation. Only one copy is needed in the final dataset.

## 3. Missing and Invalid Values

The consolidated inspection of the processed files reported:

| Measurement | Result |
|---|---:|
| Missing cells | 5,734 |
| Infinite numerical values | 0 |

The missing cells include invalid flow-rate measurements associated
with zero-duration records.

### Wednesday raw-versus-processed comparison

The Wednesday dataset was compared in its original and processed
forms.

| Measurement | Raw | Processed |
|---|---:|---:|
| Total records | 692,703 | 692,703 |
| Missing Flow Bytes/s | 1,008 | 1,297 |
| Infinite Flow Bytes/s | 289 | 0 |
| Missing Flow Packets/s | 0 | 1,297 |
| Infinite Flow Packets/s | 1,297 | 0 |

This comparison confirms that, for the Wednesday file, infinite
flow-rate values were converted into missing values during
preparation. The total number of records remained unchanged.

## 4. Zero-Duration Records

The investigation identified 2,867 records with a Flow Duration
of zero across the processed dataset.

These records also had invalid flow-rate measurements.

A zero-duration flow can produce undefined rate calculations.
Therefore, the affected rate values should not be treated as valid
measurements.

The records are retained because zero duration alone does not
establish that a network observation is irrelevant or incorrect.

## 5. Repeated Records

The inspection identified 256,479 repeated row occurrences across
the eight processed files.

These counts represent repeated occurrences beyond the first
matching row within each individual file.

Repeated observations are not automatically accidental duplicates.
They may represent repeated network traffic observations.

Therefore, records are not deleted solely because their feature
values are identical.

Further decisions about duplicates must consider their meaning
and their effect on analysis and prediction.

## 6. Investigation of Repeated DoS Hulk Patterns

A focused investigation of Wednesday's dataset identified
949 DoS Hulk records sharing these attributes:

- Destination Port: 80
- Flow Duration: 0
- Total Forward Packets: 2
- Total Backward Packets: 0
- Total Forward Bytes: 0
- Total Backward Bytes: 0

The records form three distinct complete-row patterns.

Their Init_Win_bytes_forward values and frequencies are:

| Initial forward window | Records |
|---|---:|
| 251 | 594 |
| 274 | 351 |
| 296 | 4 |
| Total | 949 |

The three patterns differ only in Init_Win_bytes_forward.

The same selected pattern was not found in the other seven files.

This finding is documented for further analysis. It is not sufficient
evidence to classify these records as accidental duplication.

## 7. Data Preparation Decisions

| Issue | Decision |
|---|---|
| Original CSV files | Preserve unchanged |
| Infinite flow rates | Represent as missing values |
| Missing values | Retain and handle according to field requirements |
| Zero-duration records | Preserve and treat invalid rates appropriately |
| Repeated rows | Do not delete without justification |
| Duplicate header | Retain one Fwd Header Length column |

## 8. Important Limitations

The investigation describes observed data patterns. It does not
prove the cause of every anomaly.

The Wednesday raw-versus-processed comparison confirms the
conversion of infinite flow-rate values into missing values for
that file. Equivalent comparisons across all eight files should
be performed if a complete processing audit is required.

The duplicate-header removal and final processed-file structure
must also be verified before database import.

## 9. ETL Import Results

The processed Wednesday dataset was loaded into the NTAIMS Oracle
database using the `NTAIMS_ETL_PKG`.

The ETL process validated the records in the staging table before
transferring accepted records into the main traffic table.

### Import Summary

| Measurement | Result |
|---|---:|
| Source records | 692,703 |
| Accepted records | 691,406 |
| Rejected records | 1,297 |
| Pending records | 0 |
| Total processed | 692,703 |

### Accepted Records

A total of 691,406 records passed validation and were transferred
into `TRAFFIC_RECORDS`.

### Rejected Records

A total of 1,297 records were rejected because of invalid flow-rate
measurements associated with zero-duration records.

The rejected records were retained in `STAGING_TRAFFIC` together
with their rejection reasons for traceability and further
investigation.

### Import Status

The import batch finished with the status
`COMPLETED_WITH_ERRORS`.

This status indicates that the ETL process completed, but some
records were rejected during validation.

No records remained pending after processing.

### Conclusion

The ETL process successfully transferred valid network traffic
records into the main database while preserving rejected records
and their rejection reasons.

The accepted records are available for subsequent threat analysis.

### Business Rule 3 – Approved Traffic Classification

**Requirement:** Every network traffic record must be associated with an approved traffic classification, such as BENIGN or an approved attack category.

**Investigation:** Before enforcing the rule, all 691,406 successfully imported traffic records were examined.

**Results:**
- Total records: 691,406
- Records with a classification: 691,406
- Records with unapproved classifications: 0
- Approved classifications: BENIGN, DoS GoldenEye, DoS Hulk, DoS Slowhttptest, DoS slowloris, and Heartbleed.

**Implementation decision:** Oracle database constraints enforce this rule. A NOT NULL constraint prevents missing classifications, while a CHECK constraint restricts classifications to the six approved values.

**Reason:** Database constraints protect data integrity even when records are inserted outside the normal application packages.

### Business Rule 2 – Imported Traffic Immutability

**Requirement:** Successfully imported network traffic records must remain unchanged to preserve the integrity of the original dataset.

**Implementation:** A database trigger named `TRG_PROTECT_TRAFFIC_RECORDS` was created on the `TRAFFIC_RECORDS` table.

**Trigger behavior:**
- Rejects UPDATE operations with error `ORA-20020`.
- Rejects DELETE operations with error `ORA-20021`.
- Allows INSERT operations so new imported records can be added.

**Testing:** Both UPDATE and DELETE operations were attempted. Oracle rejected both operations using the expected application errors.

**Result:** The imported traffic records are protected against modification and deletion, preserving their integrity.

## Business Rule 4: Automatic Threat Alert Generation

**Requirement:** The system must automatically generate a threat
alert when an imported traffic record meets configured suspicious
traffic detection conditions.

**Implementation:**
- Detection rules are stored in DETECTION_RULES.
- Trigger: TRG_AUTO_THREAT_ALERT.
- Event: AFTER INSERT ON TRAFFIC_RECORDS.
- The trigger checks active detection rules and automatically
  creates alerts for matching traffic records.

**Configured detection thresholds:**

| Detection Rule | Feature | Threshold | Severity |
|---|---|---:|---|
| HIGH_FLOW_VOLUME | FLOW_BYTES_PER_S | 15,500,000 | HIGH |
| HIGH_PACKET_RATE | FLOW_PACKETS_PER_S | 2,000,000 | HIGH |
| LONG_CONNECTION_DURATION | FLOW_DURATION | 117,700,000 | MEDIUM |

Thresholds were selected using the 99th percentile (P99)
of the imported dataset.

**Testing:**
A temporary traffic record with FLOW_BYTES_PER_S = 16,000,000
was inserted. The trigger automatically generated one
HIGH_FLOW_VOLUME alert.

The test transaction was rolled back. Follow-up verification
confirmed that the temporary staging, traffic and alert records
were all removed.

**Result:** PASSED.

**Limitation:** The trigger evaluates newly inserted traffic
records. It does not automatically analyse records imported
before the trigger was created.

## Business Rule 6: Automatic Incident Status History and Auditing

### Requirement

Every incident status change must automatically create an audit record containing the incident, previous status, new status, user responsible for the change, and timestamp.

### Implementation

The system implements this requirement using:

- **Package:** `NTAIMS_INCIDENT_MGMT_PKG`
- **Application context:** `NTAIMS_CTX`
- **Trigger:** `TRG_INCIDENT_STATUS_AUDIT`
- **History table:** `INCIDENT_HISTORY`
- **Audit table:** `AUDIT_LOGS`

The incident management package checks that the acting user is an active Security Analyst before allowing incident status changes.

The package sets the acting user's ID in the application context. The database trigger reads this ID and automatically inserts corresponding records into both history and audit tables whenever an incident status changes.

### Testing

A temporary incident was created and tested using Security Analyst USER_ID 2.

Two status changes were successfully performed:

1. OPEN → UNDER_INVESTIGATION
2. UNDER_INVESTIGATION → CLOSED

The trigger automatically generated:

- 2 incident history records.
- 2 audit records.

### Verification

The test passed successfully. A separate rollback verification confirmed that all temporary test records were removed.

The original 691,406 traffic records remained unchanged.

### Conclusion

Business Rule 6 was successfully implemented and tested. Incident status changes are automatically recorded, including the previous status, new status, responsible user, and timestamp. This improves accountability and provides an investigation history.

## Business Rule 5: Security Analyst Authorization

### Requirement

Only users assigned the Security Analyst role may investigate incidents and update their investigation status.

### Implementation

The system enforces this rule through:

- **Package:** `NTAIMS_USER_SECURITY_PKG`
- **Package:** `NTAIMS_INCIDENT_MGMT_PKG`
- **Account table:** `APP_USERS`
- **Role assignment table:** `USER_ROLES`

Before an incident can be assigned for investigation or closed, the incident management package checks that the acting user has an active account and the SECURITY_ANALYST role.

### Testing

The authorization test used two accounts:

- User ID 1: SYSTEM_ADMINISTRATOR
- User ID 3: SECURITY_ANALYST

The test created a temporary incident assigned to the Security Analyst and attempted two unauthorized operations using the administrator account:

1. Assign the incident for investigation.
2. Close the incident.

Both operations were rejected with the expected authorization error.

### Verification

The incident remained in OPEN status after both attempts. The test completed successfully, and all temporary records were rolled back.

### Conclusion

Business Rule 5 was successfully implemented and tested. Users without the Security Analyst role cannot investigate or update incident statuses.


## Automatic Critical Incident Creation

### Purpose

Ensure that every newly inserted CRITICAL alert automatically creates an incident for investigation.

### Implementation

- **Trigger:** `TRG_AUTO_CREATE_CRITICAL_INCIDENT`
- **Event:** AFTER INSERT ON ALERTS
- **Condition:** The new alert has CRITICAL severity.
- **Assignment:** The trigger selects an active user with the SECURITY_ANALYST role.
- **Result:** A new incident is created with OPEN status and assigned to the selected analyst.

If no active Security Analyst exists, the trigger rejects the critical alert insertion with an application error.

### Testing

A temporary CRITICAL alert was inserted using an existing traffic record.

The trigger automatically created an incident and assigned it to active Security Analyst USER_ID 3.

The incident started with