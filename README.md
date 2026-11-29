NAMES: CYOMORO BRUCE 
Reg:29843 
SQL Assignment5:Query Logic and Explanations.

Setup and SQL Baseline : 01_setup_and_baseline.sql
The Explanation for for the execution of  01_setup_and_baseline.sql through my work.
01_setup_and_baseline.sql (Phase 0)
Table & sequence creation block: Checks USER_TABLES and USER_SEQUENCES using dynamic SQL (EXECUTE IMMEDIATE) so REGISTRAR_LOG and REGISTRAR_LOG_SEQ are created only when absent, making the script idempotent on both fresh and pre-populated schemas.


-- Task to do: 01_setup_and_baseline.sql

SET SERVEROUTPUT ON SIZE UNLIMITED
-- 0.1 Ensure REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist
DECLARE
    v_table_cnt NUMBER := 0;
    v_seq_cnt   NUMBER := 0;
BEGIN
SELECT COUNT(*)
INTO v_table_cnt
FROM user_tables
WHERE table_name = 'REGISTRAR_LOG';

 IF v_table_cnt = 0 THEN
EXECUTE IMMEDIATE q'[
 CREATE TABLE registrar_log (
log_id     NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
action     VARCHAR2(30)  NOT NULL
  CONSTRAINT chk_reg_log_action
 CHECK (action IN (
 'ENROLL',
 'ENROLL_REJECTED',
'SCORE',
'SCORE_REJECTED',
 'GPA_UPDATE' )),
student_id NUMBER,
course_id  NUMBER,
details    VARCHAR2(400),
 logged_by  VARCHAR2(128) DEFAULT USER NOT NULL,
 logged_at  DATE          DEFAULT SYSDATE NOT NULL )  ]';
    END IF;

    SELECT COUNT(*)
      INTO v_seq_cnt
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    END IF;
END;
/

-- 0.2a Tuition baseline for students 1001 to 1010
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
       NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits END), 0) AS total_credits,
       NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits END), 0) * 150000 AS tuition_rwf
  FROM students s
  LEFT JOIN enrollments e
    ON e.student_id = s.student_id
  LEFT JOIN courses c
    ON c.course_id = e.course_id
   AND e.status = 'Active'
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

-- 0.2b Grade distribution for Computer Science courses using CASE (Rule R6)
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score < 60 THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
    ON e.course_id = c.course_id
 WHERE UPPER(c.course_code) LIKE 'CS%'
 GROUP BY c.course_id, c.course_code
 ORDER BY c.course_code;

-- 0.2c Current standalone functions and procedures before retiring them
SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;

Tuition baseline query (students 1001–1010): Joins STUDENTS, ENROLLMENTS, and COURSES with LEFT JOIN to count Active enrollments, sum credits, and multiply by 150,000 RWF, ensuring students without active enrollments return 0.

Computer Science grade distribution query: Derives letter grades from SCORE using a CASE expression per Rule R6 rather than reading a stored grade value, grouping counts by course code and separating ungraded enrollments (SCORE IS NULL).

Baseline USER_OBJECTS query: Lists existing standalone FUNCTION and PROCEDURE objects and their compilation statuses prior to creating the four packages and retiring standalone routines.

02_reg_constants_pkg.sql (Phase 1)
CREATE PACKAGE reg_constants_pkg: Declares all fixed rule bounds, score limits and rounding step, GPA formula values, 500-level GPA threshold, tuition per credit, active status string, and log action names as CONSTANT items prefixed with c_ so downstream packages reference a single source of truth.

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Letter grade lower bounds (Rule R6)
    c_grade_a_min      CONSTANT NUMBER := 90;
    c_grade_b_min      CONSTANT NUMBER := 80;
    c_grade_c_min      CONSTANT NUMBER := 70;
    c_grade_d_min      CONSTANT NUMBER := 60;
    c_pass_mark        CONSTANT NUMBER := 60;

    -- Score bounds and rounding increment (Rule R5)
    c_score_min        CONSTANT NUMBER := 0;
    c_score_max        CONSTANT NUMBER := 100;
    c_round_step       CONSTANT NUMBER := 0.5;

    -- GPA calculation rules (Rules R4 & R7)
    c_gpa_divisor      CONSTANT NUMBER := 25;
    c_gpa_max          CONSTANT NUMBER := 4.00;
    c_gpa_500_min      CONSTANT NUMBER := 3.00;

    -- Tuition rate per credit in RWF (Rule R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Active status label for students and enrollments (Rules R1 & R3)
    c_status_active    CONSTANT VARCHAR2(20) := 'Active';

    -- Allowed REGISTRAR_LOG action values (Rule R8)
    c_act_enroll       CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej   CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score        CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej    CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update   CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/




03_reg_util_pkg.sql (Phase 2)
CREATE PACKAGE & PACKAGE BODY reg_util_pkg: Implements pure helper functions (letter_grade, round_score, overloaded student_name, overloaded seats_left, and format_rwf) that do not modify database state or call COMMIT/ROLLBACK, delegating course-code seat lookup to the course-ID overload.

Proof SELECT query: Executes every public function in reg_util_pkg inside a single SELECT statement against real rows to verify SQL statement compatibility and read-only behavior.


CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        CASE
            WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN
                RETURN 'A';
            WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN
                RETURN 'B';
            WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN
                RETURN 'C';
            WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN
                RETURN 'D';
            ELSE
                RETURN 'F';
        END CASE;
    END letter_grade;


    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
               * reg_constants_pkg.c_round_step;
    END round_score;


    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
          INTO v_first, v_last
          FROM students
         WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(200);
    BEGIN
        v_full := TRIM(
            INITCAP(TRIM(NVL(p_first_name, ''))) || ' ' ||
            INITCAP(TRIM(NVL(p_last_name, '')))
        );
        IF v_full IS NULL THEN
            RETURN 'Unknown student';
        END IF;
        RETURN v_full;
    END student_name;

 

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students NUMBER;
        v_active_cnt   NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT max_students
          INTO v_max_students
          FROM courses
         WHERE course_id = p_course_id;

        SELECT COUNT(*)
          INTO v_active_cnt
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;



    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;

        RETURN 'RWF ' || TRIM(TO_CHAR(ROUND(p_amount), '999,999,999,999'));
    END format_rwf;
END reg_util_pkg;
/

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
       c.course_code,
       reg_util_pkg.round_score(e.score) AS rounded_score,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000) AS course_tuition
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c  ON c.course_id = e.course_id
 WHERE ROWNUM <= 5;

04_registrar_pkg.sql (Phase 3)
CREATE PACKAGE & PACKAGE BODY registrar_pkg: Exposes enroll_student (ID and course-code overloads), record_score, recalculate_gpa, print_session_summary, and reset_session, while keeping can_enroll, log_action, session counters, and initialization variables private in the body.

Initialization block (BEGIN...END at end of body): Captures SYSTIMESTAMP as the session start time, reads the active semester from COURSES, and outputs registrar_pkg loaded for [semester] when the package is first initialized in a session.


CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
    -- Private session counters and session metadata
    g_enrolled_cnt      PLS_INTEGER := 0;
    g_rejected_cnt      PLS_INTEGER := 0;
    g_scores_saved_cnt  PLS_INTEGER := 0;
    g_scores_rej_cnt    PLS_INTEGER := 0;
    g_gpa_updated_cnt   PLS_INTEGER := 0;
    g_session_start     TIMESTAMP   := NULL;
    g_current_semester  VARCHAR2(50) := NULL;

    -- Purpose : Write a single audit entry to REGISTRAR_LOG (no COMMIT/ROLLBACK).
   
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            SUBSTR(p_details, 1, 400)
        );
    END log_action;

    -- Purpose : Evaluate enrollment rules in strict priority order and return

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_seats_left  NUMBER;
        v_dup_cnt     NUMBER;
    BEGIN
        BEGIN
            SELECT status, NVL(gpa, 0)
              INTO v_status, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
          INTO v_dup_cnt
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id = p_course_id;

        IF v_dup_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats_left := reg_util_pkg.seats_left(p_course_id);
        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 500-level courses (e.g., CS501) require minimum GPA threshold
        IF REGEXP_LIKE(UPPER(v_course_code), '^[A-Z]+5[0-9]{2}$')
           AND v_gpa < reg_constants_pkg.c_gpa_500_min THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- Purpose : Enroll a student using course_id and log outcome.

    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(50);
        v_name        VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
        v_new_id      enrollments.enrollment_id%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check <> 'OK' THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_check;
            log_action(
                p_action     => reg_constants_pkg.c_act_enroll_rej,
                p_student_id => p_student_id,
                p_course_id  => p_course_id,
                p_details    => p_message
            );
            RETURN;
        END IF;

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_new_id
          FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            status,
            score,
            grade
        ) VALUES (
            v_new_id,
            p_student_id,
            p_course_id,
            reg_constants_pkg.c_status_active,
            NULL,
            NULL
        );

        v_name := reg_util_pkg.student_name(p_student_id);
        g_enrolled_cnt := g_enrolled_cnt + 1;
        p_message := 'Enrolled: ' || v_name || ' in ' || v_course_code ||
                     ' (' || NVL(g_current_semester, 'Current') || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message || ' [enrollment_id=' || v_new_id || ']'
        );
    END enroll_student;

    -- Purpose : Enroll a student using course_code by resolving course_id and
 
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
              INTO v_course_id
              FROM courses
             WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_rejected_cnt := g_rejected_cnt + 1;
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_act_enroll_rej,
                    p_student_id => p_student_id,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (code=' || p_course_code || ')'
                );
                RETURN;
        END;

        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
    END enroll_student;

    -- Purpose : Validate, round, and store a score and computed grade on an
  
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id
              INTO v_student_id, v_course_id
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rej_cnt := g_scores_rej_cnt + 1;
                p_message := 'Rejected: Enrollment not found';
                log_action(
                    p_action     => reg_constants_pkg.c_act_score_rej,
                    p_student_id => NULL,
                    p_course_id  => NULL,
                    p_details    => p_message || ' [enrollment_id=' || p_enrollment_id || ']'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: Score out of range';
            log_action(
                p_action     => reg_constants_pkg.c_act_score_rej,
                p_student_id => v_student_id,
                p_course_id  => v_course_id,
                p_details    => p_message || ' [enrollment_id=' || p_enrollment_id ||
                                ', score=' || NVL(TO_CHAR(p_score), 'NULL') || ']'
            );
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
           SET score = v_rounded,
               grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' ||
                     TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => p_message || ' [enrollment_id=' || p_enrollment_id || ']'
        );
    END record_score;

 
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score NUMBER;
        v_graded_cnt NUMBER;
        v_raw_gpa   NUMBER;
    BEGIN
        SELECT gpa
          INTO p_old_gpa
          FROM students
         WHERE student_id = p_student_id;

        SELECT COUNT(*), AVG(score)
          INTO v_graded_cnt, v_avg_score
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;

        IF v_graded_cnt = 0 OR v_avg_score IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_raw_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
        p_new_gpa := LEAST(v_raw_gpa, reg_constants_pkg.c_gpa_max);

        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        g_gpa_updated_cnt := g_gpa_updated_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_act_gpa_update,
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA updated from ' ||
                            TO_CHAR(NVL(p_old_gpa, 0), 'FM0.00') || ' to ' ||
                            TO_CHAR(p_new_gpa, 'FM0.00')
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;


    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS.FF2') ||
            ' | Enrolled ' || g_enrolled_cnt ||
            ', Rejected ' || g_rejected_cnt ||
            ', Scores saved ' || g_scores_saved_cnt ||
            ', Scores rejected ' || g_scores_rej_cnt ||
            ', GPA updates ' || g_gpa_updated_cnt
        );
    END print_session_summary;



    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updated_cnt  := 0;
    END reset_session;

BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
          INTO g_current_semester
          FROM (
              SELECT semester
                FROM courses
               WHERE semester IS NOT NULL
               ORDER BY course_id DESC
          )
         WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Current';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/

05_report_pkg.sql (Phase 4)
CREATE PACKAGE & PACKAGE BODY report_pkg: Calculates tuition via tuition_for_credits and tuition_for_student (filtering to Active enrollments), formats transcripts with a cursor FOR loop in student_transcript, and prints seat availability and grade counts using an explicit outer cursor and parameterized inner cursor in course_report.

Tuition comparison query (students 1001–1010): Calls report_pkg.tuition_for_student and reg_util_pkg.format_rwf across students 1001 to 1010 to verify exact agreement with the Phase 0 SQL tuition baseline.


CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    -- Purpose : Calculate tuition for a given credit count using the
    --           centralized tuition per credit constant.
    -- Params  : p_credits IN NUMBER
    -- Rules   : R10
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- Purpose : Calculate total tuition over a student's Active enrollments
    --           by summing credits and delegating to tuition_for_credits.
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R3, R10
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 0;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Purpose : Print a student's enrollments, GPA, total credits, and
    --           formatted tuition using a cursor FOR loop.
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6, R7, R10
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_grade_disp    VARCHAR2(10);
        v_score_disp    VARCHAR2(20);

        CURSOR c_enroll IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
              FROM enrollments e
              JOIN courses c
                ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT gpa
              INTO v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' ||
                             reg_util_pkg.student_name(p_student_id) ||
                             ' (ID ' || p_student_id || ') ===');

        FOR r_rec IN c_enroll LOOP
            IF r_rec.score IS NULL THEN
                v_score_disp := 'Not graded';
                v_grade_disp := '-';
            ELSE
                v_score_disp := TO_CHAR(r_rec.score, 'FM990.0');
                v_grade_disp := reg_util_pkg.letter_grade(r_rec.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                r_rec.course_code || ' | ' ||
                r_rec.course_name || ' | Credits: ' || r_rec.credits ||
                ' | Score: ' || v_score_disp ||
                ' | Grade: ' || v_grade_disp
            );

            IF r_rec.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(r_rec.credits, 0);
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || TO_CHAR(NVL(v_gpa, 0), 'FM0.00') ||
            ' | Active Credits: ' || v_total_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
    END student_transcript;

    -- Purpose : Print course enrollment availability and grade distribution
    --           using an explicit outer cursor and a parameterized inner cursor.
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules   : R3, R6
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(course_code) LIKE UPPER(p_department) || '%'
             ORDER BY course_code;

        CURSOR c_scores(cp_course_id NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course c_courses%ROWTYPE;
        v_score  enrollments.score%TYPE;
        v_grade  VARCHAR2(2);
        v_a_cnt  PLS_INTEGER;
        v_b_cnt  PLS_INTEGER;
        v_c_cnt  PLS_INTEGER;
        v_d_cnt  PLS_INTEGER;
        v_f_cnt  PLS_INTEGER;
        v_u_cnt  PLS_INTEGER;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a_cnt := 0;
            v_b_cnt := 0;
            v_c_cnt := 0;
            v_d_cnt := 0;
            v_f_cnt := 0;
            v_u_cnt := 0;

            OPEN c_scores(v_course.course_id);
            LOOP
                FETCH c_scores INTO v_score;
                EXIT WHEN c_scores%NOTFOUND;

                IF v_score IS NULL THEN
                    v_u_cnt := v_u_cnt + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);
                    CASE v_grade
                        WHEN 'A' THEN v_a_cnt := v_a_cnt + 1;
                        WHEN 'B' THEN v_b_cnt := v_b_cnt + 1;
                        WHEN 'C' THEN v_c_cnt := v_c_cnt + 1;
                        WHEN 'D' THEN v_d_cnt := v_d_cnt + 1;
                        ELSE v_f_cnt := v_f_cnt + 1;
                    END CASE;
                END IF;
            END LOOP;
            CLOSE c_scores;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code ||
                ' | Seats Left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'N/A') ||
                ' | A:' || v_a_cnt ||
                ' B:' || v_b_cnt ||
                ' C:' || v_c_cnt ||
                ' D:' || v_d_cnt ||
                ' F:' || v_f_cnt ||
                ' Ungraded:' || v_u_cnt
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;
END report_pkg;
/

-- Compare Phase 4 tuition_for_student against Phase 0 tuition baseline (1001..1010)
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS pkg_tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;

-- Verify Computer Science report output
BEGIN
    report_pkg.course_report('CS');
    report_pkg.student_transcript(1001);
END;
/

06_integration_test.sql (Phase 5.1)
Single-transaction test block (P1–P13): Sets test conditions (1049 as 'Suspended' and course 115 max_students to 3), exercises valid/invalid enrollments, score rounding and validation, GPA recalculation, tuition lookup, session summary printing, and session reset.

ROLLBACK and P15 verification queries: Rolls back all DML changes and queries COUNT(*) on ENROLLMENTS and REGISTRAR_LOG to confirm the database returns to its pre-test state (75 enrollments and no test log entries).

Post-ROLLBACK print_session_summary block: Calls print_session_summary after ROLLBACK (before reset_session) to demonstrate that private package session state resides in PGA session memory rather than transactional table storage.

P14 private helper call test: Tests calling registrar_pkg.can_enroll from outside the package to verify PLS-00302 encapsulation before commenting out the test block.

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_msg          VARCHAR2(400);
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;
    v_p1_enroll_id enrollments.enrollment_id%TYPE;
    v_seats_id     NUMBER;
    v_seats_code   NUMBER;
    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;
BEGIN
    -- Prepare test conditions
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;

    -- P1: enroll_student(1010, 103, ...) -> Enrolled
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

    SELECT enrollment_id
      INTO v_p1_enroll_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id = 103;

    -- P2: enroll_student(1001, 'CS101', ...) -> Rejected: ALREADY ENROLLED
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    -- P3: enroll_student(1016, 'CS501', ...) -> Rejected: GPA TOO LOW
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    -- P4: enroll_student(1049, 104, ...) -> Rejected: STUDENT NOT ACTIVE
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    -- P5: enroll_student(1020, 'ENG101', ...) -> Rejected: COURSE FULL
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    -- P6: enroll_student(1030, 'XX999', ...) -> Rejected: COURSE NOT FOUND
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

    -- P7: reg_util_pkg.seats_left(103) and seats_left('CS202')
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || v_seats_id ||
                         ', seats_left(CS202)=' || v_seats_code);

    -- P8: record_score(P1 enrollment, 87.3, ...) -> Score saved: 87.5 (B)
    registrar_pkg.record_score(v_p1_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

    -- P9: record_score(5, 105, ...) -> Rejected, score unchanged
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);

    -- P10: recalculate_gpa(1010, ...) -> 2.80 -> 3.05
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10: GPA ' || TO_CHAR(v_old_gpa, 'FM90.00') ||
                         ' -> ' || TO_CHAR(v_new_gpa, 'FM90.00'));

    -- P11: report_pkg.tuition_for_student(1001) and (1010)
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11: 1001=' || reg_util_pkg.format_rwf(v_tuition_1001) ||
                         ', 1010=' || reg_util_pkg.format_rwf(v_tuition_1010));

    -- P12: print_session_summary
    DBMS_OUTPUT.PUT_LINE('--- P12: Session Summary Before Reset ---');
    registrar_pkg.print_session_summary;

    -- P13: reset_session, then print_session_summary
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('--- P13: Session Summary After Reset ---');
    registrar_pkg.print_session_summary;
END;
/

-- P15: ROLLBACK and verify clean state
ROLLBACK;

SELECT COUNT(*) AS enrollment_count FROM enrollments;
SELECT COUNT(*) AS log_row_count FROM registrar_log;

-- README Question 3 check: summary after ROLLBACK before reset_session
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Post-ROLLBACK Summary ---');
    registrar_pkg.print_session_summary;
END;
/