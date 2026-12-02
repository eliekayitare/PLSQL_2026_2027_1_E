# Assignment 5:

- **Name:** Buregeya Teta Samuella
- **Student ID:** 28288
- **Group:** E

## What i didd
In this assignment I moved 12 standalone functions and procedures from the previous registrar module into four PL/SQL packages then tested the business rules and cleaned up the old standalone objects from the database.

## Packages Built
1. **reg_constants_pkg** 
   - This holds the shared constants: grade thresholds (e.g., A >= 90), score step (0.5), gpa formula values (average / 25, max 4), tuition rate (RWF 150,000 per credit), active status string, and log action names (ENROLL, ENROLL_REJECTED, SCORE, SCORE_REJECTED, GPA_UPDATE).

2. **reg_util_pkg** 
   - Helper functions: student_name, round_score, letter_grade, and format_rwf.
   - Overloaded seats_left function accepting either course_id or course_code.

3. **registrar_pkg**
   - Main procedures are enroll_student, record_score, recalculate_gpa, print_session_summary, and reset_session.
   - Private validation function can_enroll which are hidden from outside callers.
   - Tracks session-level counters i.e Students enrolled, Enrollments rejected, Scores saved, Scores rejected, GPA updates and prints an initialization message once per session.

4. **report_pkg** 
   - tuition_for_student function.
   - Procedures for printing individual student transcripts and department course reports (seat availability + grade counts).

## Verification and Cleanup
- **Phase 0:** Checked REGISTRAR_LOG and REGISTRAR_LOG_SEQ, recorded baseline tuition for students 1001–1010, CS grade distributions, and the 12 existi ng standalone objects.
- **Phases 1–4:** Compiled each package and verified constants, edge cases (unknown IDs, name trimming/casing, score rounding like 87.3 -> 87.5, boundary grades 89.99 -> B and 90 -> A), session state persistence across multiple calls, and report outputs.
- **Phase 5.1 (Integration Tests P1–P15):**
  - Tested valid enrollments (P1) and rule rejections (P2–P6: already enrolled, GPA too low, student not active, course full, course not found).
  - Verified overloaded seats_left(103) and seats_left('CS202') both return 14 (P7).
  - Tested score rounding (87.3 -> 87.5), out-of-range score rejection (105), GPA recalculation (2.80 -> 3.05), and tuition output (P8–P11).
  - Confirmed ROLLBACK reverts table changes while keeping package session counters intact until reset_session is called (P12–P13, P15).
  - Confirmed calling registrar_pkg.can_enroll directly raises PLS-00302 (P14).
- **Phase 5.2 (Cleanup):** Checkesd USER_DEPENDENCIES to confirm zero dependencies remained on the 12 old standalone functions/procedures, dropped all 12 objects, and verified that all 7 package objects (4 specs, 3 bodies) remain VALID.