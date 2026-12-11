
# Phase 05: Triggers and Audit History

## 1. Introduction

This phase implements automatic database actions, user authorization checks, and audit history for the VisitRwanda Intelligence system.

The purpose is to protect tourism records, maintain data accuracy, automatically calculate important values, and record important changes made by authenticated application users.

## 2. Audit History Management

An audit history table named `VR_AUDIT_HISTORY` was created to record important changes.

It stores:

- Audit ID
- Table name
- Record ID
- Action type (INSERT, UPDATE, DELETE)
- Previous values
- New values
- Application user ID
- Username
- Action date and time

The `VR_AUDIT_PKG` package provides the procedure `PR_LOG_CHANGE`, which records these changes.

The audit operation does not commit independently. Audit records follow the transaction of the original data operation.

## 3. Authorization Triggers

Five authorization triggers were implemented to protect selected tourism tables.

| Trigger | Protected table |
|---|---|
| TRG_PARK_VISITS_AUTH | PARK_VISITS |
| TRG_VISITOR_STATS_AUTH | VISITOR_STATISTICS |
| TRG_CAPACITY_AUTH | ACCOMMODATION_CAPACITY |
| TRG_GORILLA_STATS_AUTH | GORILLA_STATISTICS |
| TRG_INVESTMENT_AUTH | TOURISM_INVESTMENT |

These triggers check the authenticated application user's permissions before INSERT, UPDATE, or DELETE operations.

The required permissions are:

- ADD_RECORD
- UPDATE_RECORD
- DELETE_RECORD

Unauthorized or unauthenticated operations are rejected.

## 4. Audit Triggers

Five audit triggers were implemented:

- TRG_PARK_VISITS_AUDIT
- TRG_VISITOR_STATS_AUDIT
- TRG_CAPACITY_AUDIT
- TRG_GORILLA_STATS_AUDIT
- TRG_INVESTMENT_AUDIT

They automatically record INSERT, UPDATE, and DELETE operations on their respective protected tables.

The audit records identify the application user and preserve the old and new values where applicable.

## 5. Business Triggers

Four business triggers were implemented.

### 5.1 Park Visitor Total Calculation

**Trigger:** `TRG_PARK_VISITS_CALCULATE_TOTAL`

Automatically calculates total park visitors by adding:

- Volcanoes National Park visitors
- Akagera National Park visitors
- Nyungwe National Park visitors

### 5.2 Visitor Statistics Calculation

**Trigger:** `TRG_VISITOR_STATS_CALCULATE`

Automatically calculates:

- Total visitors
- Rwandan residents percentage
- Foreign residents percentage
- Foreign visits percentage

Calculations are performed only when the required values are available.

Missing values remain NULL instead of being converted to zero.

### 5.3 Gorilla Statistics Validation

**Trigger:** `TRG_GORILLA_STATS_VALIDATE`

Prevents negative values from being inserted or updated in `GORILLA_STATISTICS`.

Zero, positive, and NULL values are accepted.

### 5.4 Accommodation Capacity Validation

**Trigger:** `TRG_CAPACITY_VALIDATE`

Prevents negative capacity values from being inserted or updated in `ACCOMMODATION_CAPACITY`.

Zero, positive, and NULL values are accepted.

## 6. Testing and Verification

Testing was performed using SQL Developer and the application's Data Officer account.

The following tests were completed successfully:

| Test | Result |
|---|---|
| Reject unauthenticated updates | Passed |
| Verify authorization triggers | Passed |
| Record an update in audit history | Passed |
| Calculate total park visitors | Passed |
| Calculate visitor totals and percentages | Passed |
| Preserve missing visitor values | Passed |
| Reject negative gorilla statistics | Passed |
| Accept zero, positive, and NULL gorilla values | Passed |
| Reject negative accommodation capacity | Passed |
| Accept zero, positive, and NULL capacity values | Passed |
| Verify all 14 triggers | Passed |
| Check trigger compilation errors | No errors |

All temporary test changes were rolled back after testing.

## 7. Final Database Verification

The final verification confirmed:

- 14 triggers created.
- 14 triggers enabled.
- All 14 triggers compiled successfully.
- No trigger compilation errors.
- `VR_AUDIT_HISTORY` table valid.
- `VR_AUDIT_PKG` package valid.
- `VR_AUDIT_PKG` package body valid.

## 8. Implementation Scope and Limitations

Authorization and audit triggers currently protect five selected tourism tables:

- PARK_VISITS
- VISITOR_STATISTICS
- ACCOMMODATION_CAPACITY
- GORILLA_STATISTICS
- TOURISM_INVESTMENT

The four business triggers provide automatic calculations and validation on selected tourism data.

The implementation does not claim that every table in the database is protected by these triggers.

The application authentication and permission system is implemented separately in Phase 04.

## 9. Conclusion

Phase 05 successfully implements trigger-based authorization, automatic audit history, and business data validation.

The system now automatically performs selected calculations, rejects invalid values, prevents unauthorized changes to the protected tourism tables, and records important database changes.

All 14 triggers passed the final status and compilation verification.
