# FindBack --- Lost and Found Management System
NAME: MUHIRWA CYUSA BRILLANT
ID: 29609
## 1. Introduction

FindBack  is a database-driven lost-and-found management
system designed to help people report lost belongings, report found
items, submit ownership claims, attach evidence, review possible
matches, and record item handovers.

The project uses **Oracle Database 21c Express Edition** and **PL/SQL**
for data storage, validation, business rules, auditing, and reporting. A
website provides the user interface, while the AI assistant is intended
to answer questions from approved database information in **read-only
mode**. Business rules are enforced in PL/SQL rather than being
implemented only in the website.


## 2. Main Objectives for my system

-   Centralize lost-item and found-item reports.
-   Organize items by category and location.
-   Support claims and evidence submission.
-   Record and review potential matches between lost and found reports.
-   Control and audit important status changes and handovers.
-   Provide reports and analytics about categories, locations, claims,
    matches, and recovery.
-   Demonstrate database programming features including procedures,
    functions, packages, triggers, cursors, custom exceptions,
    `BULK COLLECT`, and `FORALL`.

## 3. Technologies Used

- **Database:** Oracle Database 21c Express Edition
- **Database development:** Oracle SQL Developer
- **Database languages:** SQL and PL/SQL
- **Bulk processing:** BULK COLLECT and FORALL
- **Dataset:** CSV
- **Website technologies:** HTML, CSS, JavaScript, and Python

## 4. Database Design

The database is organized into 12 tables.

  -----------------------------------------------------------------------
  Table                               Purpose
  ----------------------------------- -----------------------------------
  `USERS`                             Stores system user accounts and
                                      user-related information.

  `ROLES`                             Defines available system roles,
                                      such as Owner, Security Officer,
                                      and Administrator.

  `USER_ROLES`                        Associates users with their
                                      assigned roles.

  `CATEGORIES`                        Stores categories used to classify
                                      belongings.

  `LOCATIONS`                         Stores locations where items are
                                      lost or found.

  `ITEMS`                             Stores descriptions and attributes
                                      of belongings.

  `REPORTS`                           Stores lost-item and found-item
                                      reports, including report type and
                                      status.

  `CLAIMS`                            Stores claims made in relation to
                                      reports.

  `EVIDENCE`                          Stores evidence submitted to
                                      support claims.

  `MATCHES`                           Stores potential matches between
                                      lost and found reports and their
                                      review status.

  `HANDOVERS`                         Records the handover of belongings
                                      to the appropriate person.

  `AUDIT_LOGS`                        Records selected system actions and
                                      changes for traceability.
  -----------------------------------------------------------------------

**Database design screenshot**

![FindBack Rwanda ER Diagram](FindBack_Rwanda_ER_Diagram.png)


## 5. Database Relationships

The main relationships in the database are:

-   **Users and Roles:** `USERS` and `ROLES` are connected through
    `USER_ROLES`, allowing a user to have role assignments and a role to
    be assigned to multiple users.
-   **Categories and Items:** A category classifies items in `ITEMS`.
-   **Locations and Reports:** A location is associated with reports
    describing where an item was lost or found.
-   **Items and Reports:** Reports refer to the belongings recorded in
    `ITEMS`.
-   **Reports and Claims:** Claims are associated with the report they
    concern and the user making the claim.
-   **Claims and Evidence:** Evidence records support claims.
-   **Reports and Matches:** `MATCHES` links a lost report and a found
    report for potential recovery.
-   **Handovers and Reports/Claims:** Handover records document the
    completion of a return process and reference the relevant records
    according to the implemented schema.
-   **Users and Audit Logs:** Audit records can identify the user
    associated with an audited action.



## 6. PL/SQL Implementation



### 6.1 Triggers

Triggers automate validation, authorization, synchronization, and
auditing when relevant data changes.

The following triggers have been used in the project:

  -----------------------------------------------------------------------
  Trigger                             Responsibility
  ----------------------------------- -----------------------------------
  `TRG_CLAIM_AUTHORIZATION`           Enforces authorization rules for
                                      claim-related actions.

  `TRG_EVIDENCE_VERIFICATION`         Enforces evidence-verification
                                      rules.

  `TRG_HANDOVER_AUDIT`                Records relevant handover actions
                                      for audit purposes.

  `TRG_HANDOVER_AUTHORIZATION`        Enforces authorization rules for
                                      handovers.

  `TRG_MATCH_AUDIT`                   Records relevant match actions for
                                      audit purposes.

  `TRG_MATCH_AUTHORIZATION`           Restricts match review to
                                      authorized active roles.

  `TRG_REPORT_DUPLICATE_CHECK`        Checks for duplicate report
                                      submissions according to the
                                      implemented rule.

  `TRG_REPORT_STATUS_AUDIT`           Audits relevant report-status
                                      changes.

  `TRG_REPORT_STATUS_VALIDATION`      Validates report-status
                                      transitions, including rules around
                                      marking reports as returned.
  -----------------------------------------------------------------------



![Trigger implementations](tgr.JPG)

### 6.2 Functions

Functions return a value and can be used by reports, PL/SQL programs, or
other database components.

Functions identified in the project include:

-   `FN_GET_REPORT_STATUS` --- returns the status of a report and raises
    a clear application error when the report ID does not exist.
-   `FN_GET_AVG_RECOVERY_DAYS` --- calculates the average recovery time
    using the project's recovery records.
-   `FN_GET_CATEGORY_LOST_COUNT` --- supports counting lost reports by
    category.

The project also exposes analytics through the views
`VW_AI_LOST_BY_CATEGORY`, `VW_AI_LOST_BY_LOCATION`,
`VW_AI_CLAIM_STATUS`, `VW_AI_MATCH_STATUS`, and `VW_AI_RECOVERY_STATS`.
function code

SELECT
    OBJECT_NAME AS FUNCTION_NAME,
    STATUS,
    CREATED,
    LAST_DDL_TIME
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'FUNCTION'
ORDER BY OBJECT_NAME;

  `functions.JPG` 

### 6.3 Packages

SELECT
    OBJECT_NAME AS PACKAGE_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_NAME, OBJECT_TYPE;


 `package.JPG`

### 6.4 Procedures

Procedures perform actions such as submitting reports or claims,
recording evidence or handovers, synchronizing report statuses, and
listing pending claims, depending on the implemented procedure.

Examples identified in the project include: -
`PR_SYNC_CONFIRMED_MATCH_REPORTS` - `PR_LIST_PENDING_CLAIMS` -
`PR_SUBMIT_REPORT` - `PR_SUBMIT_CLAIM` - `PR_SUBMIT_EVIDENCE` -
`PR_RECORD_HANDOVER` - `PR_MARK_ITEM_RETURNED`

 `procedure.JPG`

### 6.5 Cursors

A cursor processes a query's result set row by row when the task
requires per-record processing. Explicit cursors can define a query,
open it, fetch rows, and close it; cursor `FOR` loops can handle these
steps automatically.

In this project, document each cursor actually implemented, including: -
The query and records it processes. - Why row-by-row processing is
needed. - What action is performed for each row. - The test output
proving the cursor worked.

**Cursor screenshot to add**

`cursor.JPG`



### 6.6 `BULK COLLECT` and `FORALL`

### 6.6 `BULK COLLECT` and `FORALL`

`BULK COLLECT` retrieves multiple rows into PL/SQL collections in a single operation. `FORALL` executes bulk DML operations using collection elements, reducing context switching between SQL and PL/SQL.

**Check `BULK COLLECT` implementations:**


SELECT NAME AS OBJECT_NAME,
       TYPE AS OBJECT_TYPE,
       LINE,
       TEXT AS SOURCE_CODE
FROM USER_SOURCE
WHERE UPPER(TEXT) LIKE '%BULK COLLECT%'
ORDER BY NAME, TYPE, LINE;


**Check `FORALL` implementations:**

SELECT NAME AS OBJECT_NAME,
       TYPE AS OBJECT_TYPE,
       LINE,
       TEXT AS SOURCE_CODE
FROM USER_SOURCE
WHERE REGEXP_LIKE(TEXT, 'FORALL([[:space:]]|$)', 'i')
ORDER BY NAME, TYPE, LINE;

- `bulk.JPG`
- `forall.JPG`
### 6.7 Custom Exceptions and Error Handling

Custom exceptions and application errors provide understandable messages
when business rules are violated. The project includes validation and
authorization checks that can prevent invalid actions. Document each
custom exception by its name, the condition that raises it, and the
message the user or caller receives.

Exception or error	                   Condition	                                  Message
ORA-20001 in FN_GET_REPORT_STATUS	The requested report ID does not exist	   Report ID 99999 does not exist.
Other exceptions	              Verify the actual PL/SQL code	               Record the exact message

## 7. Analytics and AI Read-Only Design

The project supports questions about: - The most frequently reported
lost-item categories. - Locations with the highest number of lost
reports. - Specific lost reports that have potential matches. - Pending,
approved, and rejected claims. - Match statuses. - Return percentage and
average recovery time.

The views identified for AI analytics are: - `VW_AI_LOST_BY_CATEGORY` -
`VW_AI_LOST_BY_LOCATION` - `VW_AI_CLAIM_STATUS` - `VW_AI_MATCH_STATUS` -
`VW_AI_RECOVERY_STATS`

The AI assistant is intended to be **read-only**. It should answer only
from approved information available to it and clearly state when the
available data cannot answer a question. It must not write to the
database or bypass PL/SQL business rules.



## 8. Data Cleaning and Preparation

The consolidated file `FindBack_Dataset.csv` contains 217
report-level records and 25 columns. It combines report, item, category,
and location information and includes claim and match summary fields.

Cleaning checks include duplicate checks, missing-value inspection,
consistent category/status labels, date validation, and removal of
personal contact or credential fields from the analysis dataset.
Optional missing values were retained rather than filled with invented
data.

The exported data contains synthetic demonstration records and website
submissions. The results therefore describe the project dataset, not
official statistics for Rwanda.

## 9. Testing and Validation

Testing should demonstrate that: - Valid reports, claims, evidence, and
handovers can be processed. - Invalid actions are blocked with clear
messages. - Only authorized users can perform restricted actions. -
Report status changes follow the defined business rules. - Audit records
are created for the actions covered by audit triggers. - Functions
return the expected values and handle invalid IDs. - Procedures and
packages compile and execute successfully. - Cursor and bulk-processing
code work as intended. - Analytics return results consistent with the
underlying database. - The AI assistant answers only from approved,
read-only data.


## 10. Screenshots and Demonstrations

This section presents screenshots demonstrating the implementation and testing of the FindBack  database system.

### 10.1 Database Tables and Structure
SELECT
    TABLE_NAME,
    NUM_ROWS
FROM USER_TABLES
ORDER BY TABLE_NAME;
![Trigger implementations](tables.JPG)
### 10.2 PL/SQL Packages, Procedures, and Functions
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN (
    'PACKAGE',
    'PACKAGE BODY',
    'PROCEDURE',
    'FUNCTION'
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;
![packages,procedures,functions](objects.JPEG)

### 10.3 Trigger Implementations
SELECT
    TRIGGER_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_CLAIM_AUTHORIZATION',
    'TRG_EVIDENCE_VERIFICATION',
    'TRG_HANDOVER_AUDIT',
    'TRG_HANDOVER_AUTHORIZATION',
    'TRG_MATCH_AUDIT',
    'TRG_MATCH_AUTHORIZATION',
    'TRG_REPORT_DUPLICATE_CHECK',
    'TRG_REPORT_STATUS_AUDIT',
    'TRG_REPORT_STATUS_VALIDATION'
)
ORDER BY TRIGGER_NAME;

![Trigger implementations](tr.JPG)

.

### 10.4 Reports and Analytics

it's in the ai asistant

## 11. Conclusion

FindBack Rwanda demonstrates how a centralized lost-and-found
application can use a relational database and PL/SQL to manage reports,
claims, evidence, matches, and handovers. Triggers, functions,
procedures, packages, cursors, exception handling, and bulk processing
support the database implementation, while analytics and a read-only AI
assistant help users explore available information. The final submission
should include the actual screenshots and tests that verify each
feature.
