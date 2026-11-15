-- ============================================================================
-- PACKAGE   : report_pkg
-- PHASE     : Phase 4 - Reports and Tuition Package (Spec and Body)
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : Reporting and billing package providing tuition calculations,
--             comprehensive student academic transcripts, and department
--             course enrollment performance reports with grade distributions.
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ============================================================================
-- PACKAGE SPECIFICATION
-- ============================================================================
CREATE OR REPLACE PACKAGE report_pkg AS

    -- Function 1: Compute tuition for given number of credit hours (Rule R10)
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;

    -- Function 2: Compute tuition for student across Active enrollments
    -- Must invoke tuition_for_credits internally
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

    -- Procedure 1: Print academic transcript using cursor FOR loop
    PROCEDURE student_transcript(p_student_id IN NUMBER);

    -- Procedure 2: Print course enrollment and grade distribution report
    -- Must use explicit outer cursor (OPEN/FETCH/CLOSE) and parameterized inner cursor
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

-- Verify spec compilation
SHOW ERRORS PACKAGE report_pkg;


-- ============================================================================
-- PACKAGE BODY
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ------------------------------------------------------------------------
    -- Function: tuition_for_credits
    -- Purpose : Multiplies credit count by fixed tuition rate constant (Rule R10)
    -- ------------------------------------------------------------------------
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_rate_per_credit;
    END tuition_for_credits;

    -- ------------------------------------------------------------------------
    -- Function: tuition_for_student
    -- Purpose : Sums active credits for a student and delegates calculation
    --           to tuition_for_credits per Rule R10.
    -- ------------------------------------------------------------------------
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        -- Delegate to tuition_for_credits
        RETURN tuition_for_credits(v_total_credits);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END tuition_for_student;

    -- ------------------------------------------------------------------------
    -- Procedure: student_transcript
    -- Purpose  : Uses cursor FOR loop to format student course history, GPA,
    --            credits and tuition formatted with reg_util_pkg.format_rwf.
    -- ------------------------------------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_full_name     VARCHAR2(100);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition_amt   NUMBER;

        -- Cursor FOR loop over active student enrollments
        CURSOR c_transcript IS
            SELECT 
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_status_active
            ORDER BY c.course_code;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_full_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================================================');
        DBMS_OUTPUT.PUT_LINE('AUCA STUDENT ACADEMIC TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student ID   : ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name : ' || v_full_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('COURSE NAME', 30) || LPAD('CREDITS', 8) || LPAD('SCORE', 12) || LPAD('GRADE', 8));
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');

        FOR rec IN c_transcript LOOP
            v_total_credits := v_total_credits + NVL(rec.credits, 0);
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 10) ||
                RPAD(SUBSTR(rec.course_name, 1, 28), 30) ||
                LPAD(TO_CHAR(rec.credits), 8) ||
                LPAD(CASE WHEN rec.score IS NOT NULL THEN TO_CHAR(rec.score, 'FM990.0') ELSE 'Not graded' END, 12) ||
                LPAD(NVL(rec.grade, '-'), 8)
            );
        END LOOP;

        v_tuition_amt := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Cumulative GPA : ' || NVL(TO_CHAR(v_gpa, 'FM9.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits  : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Total Tuition  : ' || reg_util_pkg.format_rwf(v_tuition_amt));
        DBMS_OUTPUT.PUT_LINE('================================================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Error: Student ID ' || p_student_id || ' does not exist.');
    END student_transcript;

    -- ------------------------------------------------------------------------
    -- Procedure: course_report
    -- Purpose  : Uses an explicit outer cursor (OPEN/FETCH/CLOSE) and a
    --            parameterized inner cursor to report seats and grade distribution.
    -- ------------------------------------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        -- Explicit Outer Cursor
        CURSOR c_dept_courses IS
            SELECT course_id, course_code, course_name, department
            FROM courses
            WHERE p_department IS NULL OR department = p_department
            ORDER BY course_code;

        -- Parameterized Inner Cursor
        CURSOR c_course_scores(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course_rec   c_dept_courses%ROWTYPE;
        v_seats        NUMBER;
        v_count_a      NUMBER;
        v_count_b      NUMBER;
        v_count_c      NUMBER;
        v_count_d      NUMBER;
        v_count_f      NUMBER;
        v_count_ungr   NUMBER;
        v_letter_grd   VARCHAR2(2);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE & GRADE DISTRIBUTION REPORT');
        DBMS_OUTPUT.PUT_LINE('Department Filter: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 9) || RPAD('COURSE NAME', 30) || LPAD('SEATS', 6) ||
                             LPAD('A', 6) || LPAD('B', 6) || LPAD('C', 6) || LPAD('D', 6) || LPAD('F', 6) || LPAD('UNGRADED', 10));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------------------------');

        -- Open explicit outer cursor
        OPEN c_dept_courses;
        LOOP
            FETCH c_dept_courses INTO v_course_rec;
            EXIT WHEN c_dept_courses%NOTFOUND;

            v_seats      := reg_util_pkg.seats_left(v_course_rec.course_id);
            v_count_a    := 0;
            v_count_b    := 0;
            v_count_c    := 0;
            v_count_d    := 0;
            v_count_f    := 0;
            v_count_ungr := 0;

            -- Inner cursor iteration using parameter
            FOR s_rec IN c_course_scores(v_course_rec.course_id) LOOP
                IF s_rec.score IS NULL THEN
                    v_count_ungr := v_count_ungr + 1;
                ELSE
                    v_letter_grd := reg_util_pkg.letter_grade(s_rec.score);
                    IF v_letter_grd = 'A' THEN
                        v_count_a := v_count_a + 1;
                    ELSIF v_letter_grd = 'B' THEN
                        v_count_b := v_count_b + 1;
                    ELSIF v_letter_grd = 'C' THEN
                        v_count_c := v_count_c + 1;
                    ELSIF v_letter_grd = 'D' THEN
                        v_count_d := v_count_d + 1;
                    ELSE
                        v_count_f := v_count_f + 1;
                    END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 9) ||
                RPAD(SUBSTR(v_course_rec.course_name, 1, 28), 30) ||
                LPAD(NVL(TO_CHAR(v_seats), 'N/A'), 6) ||
                LPAD(TO_CHAR(v_count_a), 6) ||
                LPAD(TO_CHAR(v_count_b), 6) ||
                LPAD(TO_CHAR(v_count_c), 6) ||
                LPAD(TO_CHAR(v_count_d), 6) ||
                LPAD(TO_CHAR(v_count_f), 6) ||
                LPAD(TO_CHAR(v_count_ungr), 10)
            );
        END LOOP;
        -- Close explicit outer cursor
        CLOSE c_dept_courses;

        DBMS_OUTPUT.PUT_LINE('================================================================================================');
    END course_report;

END report_pkg;
/

-- Verify body compilation
SHOW ERRORS PACKAGE BODY report_pkg;


-- ============================================================================
-- VERIFICATION 4.1: Compare tuition_for_student with Phase 0 Baseline
-- ============================================================================
PROMPT 
PROMPT --- VERIFICATION 4.1: tuition_for_student for Students 1001 to 1010 ---
COLUMN student_id FORMAT 9999 HEADING "Student ID"
COLUMN full_name FORMAT A25 HEADING "Student Name"
COLUMN package_tuition FORMAT 999,999,999 HEADING "Package Tuition"
COLUMN formatted_tuition FORMAT A18 HEADING "Formatted Tuition"

SELECT 
    s.student_id,
    reg_util_pkg.student_name(s.student_id)             AS full_name,
    report_pkg.tuition_for_student(s.student_id)       AS package_tuition,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;


-- ============================================================================
-- VERIFICATION 4.2: Sample Student Transcript (Student 1001)
-- ============================================================================
PROMPT 
PROMPT [VERIFICATION 4.2: Sample Transcript for Student 1001]
EXEC report_pkg.student_transcript(1001);


-- ============================================================================
-- VERIFICATION 4.3: Computer Science Course Report (Comparing to Phase 0)
-- ============================================================================
PROMPT 
PROMPT [VERIFICATION 4.3: Course Report for Computer Science]
EXEC report_pkg.course_report('Computer Science');

PROMPT 
PROMPT [05_report_pkg.sql executed successfully]
