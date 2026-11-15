Assignment 4 - The AUCA Registrar Module (INSY 8311)

Student: Marwan Essameldin | ID: 28860
Branch: 28860_marwan_essameldin_assignment4 | Database: Oracle XE (XEPDB1), user lecturer

1. How the module is organised

Assignment4/
├── 01_setup_and_baseline.sql      -- Phase 0: REGISTRAR_LOG, sequence, 3 baseline queries
├── 02_functions.sql               -- Phase 1: 5 helper functions
├── 03_procedures.sql              -- Phase 2: core procedures
├── 04_batch_and_reports.sql       -- Phase 3: batch GPA + course report
├── 05_registration_day_test.sql   -- Phase 4: T1-T15, ends with ROLLBACK
├── README.md
└── 28860_marwan_essameldin_assignment4.pdf

Run the scripts in numeric order. Dependencies: fn_seats_left -> fn_can_enroll -> pr_enroll_student;
fn_letter_grade + pr_round_score -> pr_record_score; fn_student_average -> pr_recalculate_gpa ->
pr_recalculate_all_gpas; pr_log_action is called by every procedure that changes data (R8).
No function changes data and no object contains COMMIT or ROLLBACK (R9).

2. Design decisions

Why fn_can_enroll returns VARCHAR2 and not BOOLEAN.

	•	The function must say which rule failed (STUDENT NOT ACTIVE, COURSE FULL, ...). A BOOLEAN gives only TRUE/FALSE,
and pr_enroll_student uses the text for its message and for the details column of the log.
	•	BOOLEAN exists only in PL/SQL, not as an SQL data type. Calling a BOOLEAN function in a SELECT fails
(for example ORA-00902: invalid datatype), so it could not be used in queries on real rows.

Other decisions:

	•	Implemented centralized logging via pr_log_action to maintain a strict audit trail of all data-modifying operations (enrollments, score adjustments, and GPA updates) within the REGISTRAR_LOG table.
	•	Enforced strict transaction separation by keeping all data modification procedures free of COMMIT or ROLLBACK statements, leaving transaction control entirely to the test scripts and test cases.

3. Phase 0 GPA check vs pr_recalculate_all_gpas

Run	Changed	Unchanged
Default (p_min_graded = 1)	[copy from your script 04 output]	[copy from your script 04 output]
Named (p_min_graded => 3)	[copy from your script 04 output]	[copy from your script 04 output]

	•	Explanation: The Phase 0 query only shows students whose stored GPA differs from the R7 value by more than 0.5. pr_recalculate_all_gpas actually recalculates the GPA of every Active student with at least p_min_graded graded courses and counts how many GPAs changed. Both calls run inside the same test block, before the final ROLLBACK, so the second call sees the GPAs already updated by the first call. That is why it reports fewer changed GPAs, and a higher p_min_graded also skips students with few graded courses.

4. Testing

The full table T1-T15 (Expected vs Actual) and the screenshots are in the PDF report.

	•	Testing Approach: Executed script 05_registration_day_test.sql sequentially from test case T1 through T15, validating both success scenarios and rule-violation restrictions (such as inactive status checks and seat capacity limits). All test modifications were safely discarded using a final ROLLBACK statement to preserve environment cleanliness.
	•	T15: after the final ROLLBACK the query returned 70 enrollments and 0 test rows in registrar_log (screenshot in the PDF). The brief expects 75 enrollments. The test leaves no trace in the log. [Explain the 70 vs 75 difference: run SELECT COUNT(*) FROM enrollments; before the test and write what you find.]
	•	Known problem: pr_course_report was reported as INVALID (PLS-00905 / ORA-06550) when script 04 was run, so the report calls in Phase 3 and Step 5 of Phase 4 did not run. [Update this line once it is fixed.]

5. Lessons learned

	•	An aggregate query (MAX, COUNT) returns NULL or 0 instead of raising NO_DATA_FOUND, which made pr_record_score simpler for a missing enrollment.
	•	Calling the same batch procedure twice in one transaction gives different counts the second time, because the first call already changed the data.
	•	A ROLLBACK at the end of a test block lets the test be repeated with the same starting data.

6. Challenges faced

	•	pr_course_report compiled with errors because the cursor uses column names (instructor_id, department_id, ...) that must match the real tables; checking them with DESC was needed.
	•	The final count after ROLLBACK (70) differed from the expected 75 in the brief.
	•	Making sure the scripts run in order 01 to 05 without errors.