# PL/SQL Assignment 5
## Registrar Module

**Student:** Manzi Kevin  
**Student ID:** 28242  
**Branch:** `28242_manzi_kevin_assignment5`

---

## Phase 0: Setup and SQL Baseline

### Purpose
Prepare the database environment and establish the initial database baseline before implementing the Registrar Module.

### Implementation
- Checked the existing database tables and their structures.
- Created the `REGISTRAR_LOG` table if it did not already exist.
- Created the `REGISTRAR_LOG_SEQ` sequence if it did not already exist.
- Verified the table constraints and column default values.
- Checked the existing database objects and their validity.
- Executed baseline queries involving students, enrollments, courses, and grade distributions.

### Verification
The setup script executed successfully.

The database checks confirmed the existence of the required logging table and sequence. The table's constraints and default values were also inspected.

---

## Phase 1: reg_constants_pkg (10 points)

### Purpose
Create a package specification named `reg_constants_pkg` to store fixed values used throughout the Registrar Module.

### Implementation
Created the package specification containing the following groups of constants:

1. **Grade boundaries**
   - Grade A: 90
   - Grade B: 80
   - Grade C: 70
   - Grade D: 60
   - Pass mark: 60

2. **Score rules**
   - Minimum score: 0
   - Maximum score: 100
   - Rounding step: 0.5

3. **GPA rules**
   - GPA divisor: 25
   - Maximum GPA: 4
   - Minimum GPA for 500-level courses: 3.0

4. **Tuition**
   - Tuition per credit: 150,000

5. **Status values**
   - Student status: `Active`
   - Enrollment status: `Active`

6. **Log action names**
   - `ENROLL`
   - `ENROLL_REJECTED`
   - `SCORE`
   - `SCORE_REJECTED`
   - `GPA_UPDATE`

### Testing and Verification
- Executed the package creation script in Oracle SQL Developer.
- Confirmed that the package specification compiled successfully.
- No package body was created.

### README Question 1: Why does this package have no body?

The package has no body because it contains only public constant declarations. It does not contain functions, procedures, or other executable implementations that require a package body.

### What would happen if the tuition rate changed next year?

If the tuition rate changes, the value of `c_tuition_rate` must be updated in the package specification and the package must be recompiled.

This allows the Registrar Module to use the updated tuition rate without manually changing the value in every program that references it.

---

## Submission and Version Control

The work is organized into separate SQL files according to the assignment phases.

Each completed phase is committed and pushed to the GitHub repository using the designated assignment branch.
