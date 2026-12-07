
# User Stories
## Autism Care and Development Support Monitoring System

User stories describe system functionality from the perspective of
the people who will use the system.

## 1. Parent/Guardian

### US-01: Register a Child
As a Parent/Guardian, I want to register a child so that the child's
support information can be maintained in the system.

### US-02: View Child Profile
As a Parent/Guardian, I want to view my child's profile so that I can
review the registered information.

### US-03: Manage Support Goals
As a Parent/Guardian, I want to view and manage my child's individual
support goals so that I can organize support activities.

### US-04: Record Home Activities
As a Parent/Guardian, I want to record activities completed at home
so that the child's support history remains documented.

### US-05: Record Observations
As a Parent/Guardian, I want to record observations so that changes
relating to individual support goals can be reviewed over time.

### US-06: Review Reports
As a Parent/Guardian, I want to review progress and activity reports
so that I can understand the support activities recorded for my child.

## 2. Caregiver/Support Worker

### US-07: View Assigned Children
As a Caregiver, I want to view children assigned to me so that I can
access the records I am authorized to manage.

### US-08: Record Completed Activities
As a Caregiver, I want to record completed activities so that the
system maintains an accurate activity history.

### US-09: Add Observations
As a Caregiver, I want to add dated observations for assigned children
so that relevant information can be reviewed later.

### US-10: Review Previous Records
As a Caregiver, I want to review previous activities and observations
for assigned children so that I can coordinate support appropriately.

## 3. System Administrator/Coordinator

### US-11: Manage User Accounts
As an Administrator, I want to manage user accounts so that access
to the system is controlled.

### US-12: Manage Permissions
As an Administrator, I want to assign and manage user permissions
so that users only perform authorized operations.

### US-13: Maintain Activities and Resources
As an Administrator, I want to maintain activity and resource records
so that authorized users can use consistent information.

### US-14: Generate Overall Reports
As a Coordinator, I want to generate overall reports so that I can
review recorded activities and caregiver participation.

### US-15: Review Audit History
As an Administrator, I want to review important system changes so
that accountability can be maintained.

## 4. Reporting and Dataset Analysis

### US-16: Review Activity Completion
As an authorized user, I want to see the number of completed activities
during a selected period so that recorded activity can be reviewed.

### US-17: Review Goal Attention
As an authorized user, I want to identify goals receiving more or
less recorded attention so that support planning can be reviewed.

### US-18: Analyze Population Context
As a project analyst, I want to analyze the approved RDHS dataset
so that general household and population patterns can be examined.

## 5. Acceptance Principles

- Users must be authenticated before accessing protected functions.
- Users must only access records permitted by their roles.
- Caregivers must only access children assigned to them.
- Activities and observations must reference valid child records.
- Mandatory information must be validated before saving.
- Important changes must produce audit records.
- Reports must be based on stored and validated information.
- Population-level dataset analysis must not be presented as
  individual clinical information.

## 6. Database Implementation Principles

- PostgreSQL will be used as the relational database.
- PL/pgSQL will be used for database programming.
- Database constraints will protect data integrity.
- PostgreSQL functions, procedures and triggers will enforce
  appropriate business rules.
- Access restrictions will be enforced at the database and
  application layers as appropriate.
