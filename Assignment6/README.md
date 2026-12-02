### Phase 0: Setup and SQL Baseline
Baseline results 
1. grade mismatch check: 13 rows returned.
2. Course capacity check: 0 rows returned.
3. Student formatting check: 0 rows returned.

The baseline shown 13 existing grade inconsistencies
No course capacity violation or student formatting violation were found.

### Phase 1: Trigger Support Package
TRG_SUPPORT_PKG was created successfully.
Both its specification and body compiled without errors.

Tests performed:
- Error -20101: PASS
- Error -20108: PASS
- REG_UTIL_PKG.LETTER_GRADE(95): returned A
- REG_UTIL_PKG.ROUND_SCORE(87.3): returned 87.5
- Maintenance mode ON: PASS
- Maintenance mode OFF: PASS

All Phase 1 tests passed.

### Phase 2: Row-Level Validation Triggers, BEFORE
Phase 2: Validation Triggers

Four BEFORE triggers were created successfully:

1. TRG_STUDENTS_VALIDATE enforces R1
2. TRG_ENROLLMENTS_BEFORE_INSERT enforces R2, R3 and R11
3. TRG_ENROLLMENTS_SCORE enforces R5 and  R6
4. TRG_COURSES_PROTECT  R9

Verification:
- All four triggers are ENABLED.
**prooof**
TRIGGER_NAME                                                                                                                     STATUS  
-------------------------------------------------------------------------------------------------------------------------------- --------
TRG_COURSES_PROTECT                                                                                                              ENABLED 
TRG_ENROLLMENTS_BEFORE_INSERT                                                                                                    ENABLED 
TRG_ENROLLMENTS_SCORE                                                                                                            ENABLED 
TRG_STUDENTS_VALIDATE                                                                                                            ENABLED


- USER_ERRORS returned no compilation errors.
**proof**
no rows selected

The triggers enforce student validation, enrollment defaults
and eligibility, score and grade validation, and course protection.

### Phase 3  Audit and Cascade Triggers
I created 4 triggers 
1. Trg_enrollments_audit enforces R7
2. TRG_STUDENTS_STATUS_CASCADE enforces R8
3. TRG_ENROLLMENTS_CAPACITY enforces R4
4. TRG_ENROLLMENTS_MAINTENANCE enforces  R10
These triggers handle the enrollment auditing,automatic dropping of enrollments when a student's status becomes inactive,course capacity enforcement and maintenance mode protection.

### Phase 4: Audit Report
This phase involves updating the package we had before(It was created in assignment 5) by adding new AUDIT_REPORT procedure.and is only adding this new procedure the existing features was preserved.

Emplementation.
The procedure uses p_since to select audit records from a given date and time.

An outer cursor uses explicit OPEN, FETCH and CLOSE.

An inner parameterized cursor uses a cursor FOR loop to get changes for each enrollment.

The report displays enrollment, student, course and audit change details.

A CASE expression counts INSERT, UPDATE and DELETE operations.
Compilation and Testing

The package specification and body compiled successfully.

The report displayed a temporary UPDATE made to enrollment 83.

It correctly showed the score change from 71 to 72 and counted one UPDATE.

I performed a ROLLBACK after testing.

Final verification confirmed that the original score (71), grade (C) and empty audit table were restored.

Result:check in pdf currently cause nothing we did would create a record so I made a temporary update to student 83 then the result is pasted in pdf then I rolled back to back in original database state.

### Phase 5: Go-Live Testing

**G1: Recalculate Existing Grade**
The test updated all enrollments with non-null to trigger grade recalculation.

Result:Grade validation passed cause no mismatches were found but the numbr of enrollment records differs from the expected becuase normal database Lecturer bases on has 75 enrollments while min ehas 72.

 Actual results:

Rows updated: 68 (expected: 71).

Grade mismatches: 0.

Total enrollments: 72 (expected: 75).

Enrollments with NULL scores: 4

**G2: Student Details Validation**
The test inserted a student name with extra spaces and uppercase letters in the email.

actual results:
first name:Jane
Last name:Doe
Email: jane.doe@email.com
Status:Active

Result: Pass.
The trigger correctly formatted the names,converted the email to lowercase and set the default status to active.

**G3: Reject invalid email**
The test attempted to insert a student with an invalid email address 

Actual results:
expected error:-20101
The invalid email was rejected

Result: Pass,the trigger correctly rejected email.

**G4: Invalid Student Status Rejection**
This test attempted to shange student 1001 to the invalid status `Expelled`

Actual results
Expected error:-20101
The invalid status rejected.

Result:Pass,the trigger correctly prevented the invalid student status.

**G5:  Default Enrollment Values**
This test Involved inserting an enrollment without specifying it date or status.
Actual results:
Enrollment date:01-Dec-2026
Status:Active

Result:Pass, the trigger well supllied all default values

**G6: GPA Requirement for 500-Level Courses**
This test involves enrolling a student in CS501 course who has a gpa of 2.7 and the minimum gpa to be enrolled in this course is 3.0
Actual result
Expected error:-20109
The enrollment rejected

Result: PASS, the trigger correctly rejected them enforcing the minimum gpa requirement of 3.0

**G7: Automatic Enrollment Drop**
This test is about changing state of student 1049 from `active` to `Suspended`
Actual result:
Dropped enrollment:1

Result: PASS, the trigger automatically dropped the student's active enrollment.

**G8 Prevent Inactive Students from Enrolling**
This test attempted to enroll student `1049`,whose status was `suspended` in course 105.
Actual result
expeccted error:-20102
the enrollment was rejected

Result:PASS, The trigger correctly prevented a suspended student from being enrolled.

**G9  Allow Course Capacity at Current Enrollment**
The test changed course 115 maximum capacity 3, while it already had 3 active enrollments.
Actual results:
Maximum students:3
Active enrollments:3

Result: PASS, the trigger allowed the capacity because it was not below the current active enrollment count.

**G10 Prevent Exceeding Course Capacity**
The test attempted to enroll student 1020 in course 115, which already had 3 active enrollments.

Actual result:
Expected error: -20103
The enrollment was rejected.
Result: PASS. The trigger correctly prevented the course capacity from being exceeded.

**G11  Prevent Capacity Below Existing Enrollments**
The test attempted to reduce course 115 capacity from 3 to 2, while it had 3 active enrollments.
Actual result:
Expected error: -20107
The update was rejected.
Result: PASS. The trigger correctly protected existing active enrollments.

**G12 Score Rounding and Grade Calculation**
The test updated enrollment 5 with a score of 87.3
Actual results:
Stored score: 87.5
Grade: B
Result: PASS. The trigger correctly rounded the score and calculated the grade automatically.

**G13: Reject Invalid Scores**
The test attempted to update enrollment 5 with a score of 105.

Actual result:
- Expected error: -20104
- The invalid score was rejected.
Result: PASS. The trigger correctly prevented scores outside the valid range.

**G14 Prevent Manual Grade Changes**
The test attempted to delete course 101, which has existing enrollments.
Actual result:
Expected error: -20106
The deletion was rejected.
Result: PASS. The trigger correctly protected courses that are being used by students.

**G15: Prevent Deletion of a Course in Use**

The test attempted to delete course 101, which has existing enrollments.

Actual result:
Expected error: -20106
The deletion was rejected.
Result: PASS. The trigger correctly protected courses that are being used by students.

**G16 Maintenance Mode**
The test enabled maintenance mode and attempted to delete enrollment 75.
Actual results:
 Maintenance mode: ON
-Expected error: -20108
-Maintenance mode: OFF
Result: PASS, The trigger correctly blocked enrollment deletion during maintenance mode.

**G17: Audit Record Verification**

The test checked the audit records generated during the Go-Live tests.
Actual results:
INSERT: 1 (expected 1)
UPDATE: 70 (expected 73)
DELETE: 0 (expected 0)
Result: The audit records were generated, but the UPDATE count was 3 below the lecturer's expected result because G1 updated 68 rows instead of 71.

### Phase 5: Go-Live Testing

In this phase, I tested the triggers against the Go-Live test cases G1–G18. The tests checked student validation, enrollment rules, score and grade validation, course capacity, maintenance mode, auditing and rollback.

#### Go-Live Test Results

| Test | Expected Result | Actual Result |
|---|---|---|
| G1 | 71 rows updated; 0 grade mismatches | 68 rows updated; 0 mismatches |
| G2 | Names formatted, email lowercase, default Active status | Jane, Doe, jane.doe@email.com, Active — PASS |
| G3 | Error -20101 for invalid email | -20101 — PASS |
| G4 | Error -20101 for invalid student status | -20101 — PASS |
| G5 | Enrollment date defaults to today; status Active | 01-DEC-2026; Active — PASS |
| G6 | Error -20109 for GPA below 3.0 in a 500-level course | -20109 after correcting the course-code check — PASS |
| G7 | Active enrollments become Dropped when student becomes Suspended | 1 enrollment Dropped — PASS |
| G8 | Error -20102 for enrollment by a non-Active student | -20102 — PASS |
| G9 | Allow capacity to be set to the current active enrollment count | Capacity 3; active enrollments 3 — PASS |
| G10 | Error -20103 when enrollment exceeds course capacity | -20103 — PASS |
| G11 | Error -20107 when capacity is reduced below active enrollments | -20107 — PASS |
| G12 | Score 87.3 rounded to 87.5 and grade B | 87.5; B — PASS |
| G13 | Error -20104 for score above 100 | -20104 — PASS |
| G14 | Error -20105 when grade is changed without changing score | -20105 — PASS |
| G15 | Error -20106 when deleting a course with enrollments | -20106 — PASS |
| G16 | Error -20108 when maintenance mode is ON | -20108 — PASS |
| G17 | Audit counts: 1 INSERT, 73 UPDATEs, 0 DELETEs | 1 INSERT, 70 UPDATEs, 0 DELETEs |
| G18 | Rollback restores 75 enrollments, 50 students, capacity 35 and 0 audit records | 74 enrollments, 51 students, capacity 35 and 70 audit records |

#### Important Test Observations

**G1 – Existing data differences**

The test updated 68 enrollments instead of the expected 71. However, the grade mismatch query returned zero rows. My database had 72 enrollments before Assignment 6, with 4 NULL scores. This starting data differed from the lecturer's expected dataset.

**G6 – 500-level course validation**

The first G6 attempt revealed that the original course-code pattern did not correctly identify CS501 as a 500-level course. I corrected the regular expression in the enrollment trigger to recognize course codes such as CS501. After recompiling the trigger, G6 returned the expected error -20109.

**G17 – Audit results**

The actual audit counts were 1 INSERT, 70 UPDATEs and 0 DELETEs. The UPDATE count differed from the expected count because the number of rows processed by G1 was different from the expected dataset.

**G18 – Rollback observation**

The final rollback did not restore all test data. During G6, I used `CREATE OR REPLACE TRIGGER` to correct the trigger. Oracle DDL statements cause implicit commits, so earlier test changes had already been committed before G18 ran.

As a result, G18 did not achieve the expected database state. I then performed a separate cleanup to remove the remaining test enrollments, test student and audit records.

#### Final Database Verification After Cleanup

After cleanup and COMMIT, I verified that the database had returned to its original state:

| Item | Final Actual Value |
|---|---:|
| Enrollments | 72 |
| Students | 50 |
| Course 115 capacity | 35 |
| Enrollment audit records | 0 |

**Result:** The cleanup successfully restored the original database state. G1 had a difference in the number of updated rows, and G18 did not complete the expected rollback. These observations were documented rather than reported as successful tests.

### README QUESTIONS ###
**Question 1 (Phase 3): the capacity check inside trg_enrollments_before_insert.**
When I placed the capacity check inside row level trigger and tested it using INSERT ... SELECT,Oracle raised the error `ORA-04091: table is mutating.` 

This happens because Oracle does not allow a row level trigger to query the same table that the triggering SQL statement is currently modifying.and again row level trigger fires for every row affected and also our Query may affext multiple rows so means our rowlevel trigger is appropriate cause would fire evrytime while processign not yet  done
`Solution:`I solved this problem by using the Statement level trigger becuase it runs once after the entire update or insert is done rather that firing for every row.
At this point the ENROLLMENTS table is no longer mutating so the trigger can safely use GROUP BY and HAVING to check active enerollments counts for all affected courses against their maximum capacity. 

**Question 2 (Phase 5): ALTER TRIGGER is DDL.**
Oracle perfoms an implicicit commit before and after executing  DDL statements. This means that any uncommitted changes in my session are commited when ALTER TRIGGERor CREATE or REPLACE TRIGGER runs, these changes can not be undone using ROLLBACK

The Go-Live test requires one transaction that ends with ROLLBACK so that the original database data can be restored. If a DDL statement were executed during this test, all earlier uncommitted changes would be committed, and the final ROLLBACK would not restore them.

This is why trigger management is kept in a separate script (07_trigger_management.sql). It allows triggers to be enabled or disabled separately from the Go-Live testing transaction, avoiding unintended commits during testing.

**Question 3 Which checks in registrar_pkg hare redundant?**
The checks for STUDENT NOT ACTIVE(R3),COURSE FULL(R4) and GPA TOO LOW(R11) are now also enforced by database triggers.

I would keep these checks in CAN_ENROLL  becuase the package provides user-friendly error message and records rejected attempts using ENROLL_REJECTED in the log.

The triggers provide final datanase level protection, even when users bypass the package. Both use shared error constants from TRG_SUPPORT_PKG to keep error codes consistent.

so keeping both imprves error handling and databse security.

### challenges I faced ###
In this assignment there came many challenges

--Mutating table error: Arow level capacity check caused ORA-04091.and I solved this using a ststement level trigger

--course_code validation:the first regular expression did not recognise cs501 as a 500_level course. becuase I used wrongly the function `REGEXP_LIKE(v_course_code, '500')` so this didn't work that is when I got the correct use of `REGEXP_LIKE` function as it would instead of that wrong use `REGEXP_LIKE(v_course_code, '^[A-Z]+5[0-9]{2}$').

--Transaction management:Recompiling a trigger caused implicit commit,just is the  second readme question asks means I experienced that not only answering but I faced that challenge and this affected the final rollback test.

--Different starting data:My database had only 72 enrollments instead of 7, also this affected some results.

### LESSONS LEARNED ##

--Now I got how trigger is useful in enforcing business rules
--I got best in using rowlevel trigger and statement level triggers
--Also I have seen how triggers are useful in making audit changes and maintain recors
--I got a better way to use `REGEXP_LIKE` and I never knew it before so is new advantage I got from this
--Also I never knew that DDL triggers causes the implicit commits.
--I got why package validation and databse triggers can work together to improve reliability.