-- ===========================================
-- PACKAGE : report_pkg   (re-created: Assignment 5 + audit_report)
-- Purpose : tuition (R10), student transcript, course report and the new
--           audit report of ENROLLMENT_AUDIT (R7)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report (NEW)
-- Uses    : reg_constants_pkg, reg_util_pkg, ENROLLMENT_AUDIT
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE report_pkg AS

  -- Tuition of a student: Active enrollments only (R10). Calls
  -- tuition_for_credits. Does not change data, usable in SELECT.
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  -- Tuition for a number of credits: credits * rate constant (R10)
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  -- One line per enrollment, then GPA, total credits and tuition
  PROCEDURE student_transcript (p_student_id IN NUMBER);

  -- Report per course (all departments when p_department is NULL)
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

  -- NEW (Phase 4): audit trail of every enrollment changed since p_since,
  -- one block per enrollment, one line per change, then I / U / D totals
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- ===========================================
  -- FUNCTION: tuition_for_credits
  -- Purpose : tuition for a number of credits
  -- Params  : p_credits IN NUMBER
  -- Returns : NUMBER = credits * reg_constants_pkg.c_tuition_per_credit
  -- Rules   : R10
  -- ===========================================
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- ===========================================
  -- FUNCTION: tuition_for_student
  -- Purpose : tuition of a student over his/her Active enrollments
  -- Params  : p_student_id IN NUMBER
  -- Returns : NUMBER (0 if no Active enrollment); calls tuition_for_credits
  -- Rules   : R10
  -- ===========================================
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
           JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- ===========================================
  -- PROCEDURE: student_transcript
  -- Purpose : prints one line per enrollment (code, name, credits, score or
  --           'Not graded', grade), then GPA, total credits and tuition
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R6 (reg_util_pkg.letter_grade), R10; total credits and
  --           tuition count the Active enrollments only
  -- ===========================================
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
    v_lines   PLS_INTEGER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id || ' not found');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id)
                         || ' (ID ' || p_student_id || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 10) || RPAD('Course', 34) || LPAD('Cr', 3)
                         || '  ' || RPAD('Score', 12) || 'Grade');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

    -- cursor FOR loop over the student's enrollments
    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
              FROM   enrollments e
                     JOIN courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER  BY c.course_code)
    LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 10)
                           || RPAD(SUBSTR(r.course_name, 1, 32), 34)
                           || LPAD(NVL(TO_CHAR(r.credits), '-'), 3) || '  '
                           || RPAD(CASE WHEN r.score IS NULL THEN 'Not graded'
                                        ELSE TO_CHAR(r.score, 'FM990.0') END, 12)
                           || NVL(reg_util_pkg.letter_grade(r.score), '-'));
      v_lines := v_lines + 1;

      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    IF v_lines = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no enrollments)');
    END IF;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
    DBMS_OUTPUT.PUT_LINE('GPA                     : '
                         || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits (Active)  : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition                 : '
                         || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
  END student_transcript;

  -- ===========================================
  -- PROCEDURE: course_report
  -- Purpose : per course: instructor, seats left, number graded, ungraded,
  --           average, passed and grade distribution; then a total line
  -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
  -- Rules   : R3 (reg_util_pkg.seats_left), R6 (reg_util_pkg.letter_grade)
  -- Note    : the inner cursor reads ALL enrollments of the course, so the
  --           grade counts agree with the Phase 0 grade-distribution query
  -- ===========================================
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    -- outer cursor: the courses of the department (or of all departments)
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, instructor, department
      FROM   courses
      WHERE  p_department IS NULL
      OR     UPPER(department) = UPPER(p_department)
      ORDER  BY department, course_code;

    -- inner cursor with a parameter: the enrollments of one course
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course   c_courses%ROWTYPE;
    v_grade    VARCHAR2(1);

    -- per-course counters
    v_graded   NUMBER;
    v_ungraded NUMBER;
    v_passed   NUMBER;
    v_sum      NUMBER;
    v_a        NUMBER;
    v_b        NUMBER;
    v_c        NUMBER;
    v_d        NUMBER;
    v_f        NUMBER;

    -- totals
    t_courses  NUMBER := 0;
    t_graded   NUMBER := 0;
    t_sum      NUMBER := 0;
    t_a        NUMBER := 0;
    t_b        NUMBER := 0;
    t_c        NUMBER := 0;
    t_d        NUMBER := 0;
    t_f        NUMBER := 0;

    v_title    VARCHAR2(60) := NVL(p_department, 'ALL DEPARTMENTS');
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || v_title);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));

    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_graded := 0;  v_ungraded := 0;  v_passed := 0;  v_sum := 0;
      v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

      FOR e IN c_enrollments(v_course.course_id) LOOP
        IF e.score IS NULL THEN
          v_ungraded := v_ungraded + 1;
        ELSE
          v_graded := v_graded + 1;
          v_sum    := v_sum + e.score;
          IF e.score >= reg_constants_pkg.c_pass_mark THEN
            v_passed := v_passed + 1;
          END IF;

          v_grade := reg_util_pkg.letter_grade(e.score);
          CASE v_grade
            WHEN 'A' THEN v_a := v_a + 1;
            WHEN 'B' THEN v_b := v_b + 1;
            WHEN 'C' THEN v_c := v_c + 1;
            WHEN 'D' THEN v_d := v_d + 1;
            ELSE          v_f := v_f + 1;
          END CASE;
        END IF;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
                           || '  [' || v_course.department || ']');
      DBMS_OUTPUT.PUT_LINE('   Instructor : ' || v_course.instructor);
      DBMS_OUTPUT.PUT_LINE('   Seats left : ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded || '   Ungraded: ' || v_ungraded
                           || '   Passed: ' || v_passed || '   Average score: '
                           || CASE WHEN v_graded = 0 THEN 'n/a'
                                   ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
      DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || '  B=' || v_b || '  C=' || v_c
                           || '  D=' || v_d || '  F=' || v_f);
      DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

      t_courses := t_courses + 1;
      t_graded  := t_graded + v_graded;
      t_sum     := t_sum + v_sum;
      t_a := t_a + v_a;  t_b := t_b + v_b;  t_c := t_c + v_c;
      t_d := t_d + v_d;  t_f := t_f + v_f;
    END LOOP;
    CLOSE c_courses;

    IF t_courses = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || v_title);
    ELSE
      DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_title || ': ' || t_courses || ' courses, '
                           || t_graded || ' graded, average '
                           || CASE WHEN t_graded = 0 THEN 'n/a'
                                   ELSE TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00') END
                           || ', A=' || t_a || ' B=' || t_b || ' C=' || t_c
                           || ' D=' || t_d || ' F=' || t_f);
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
  END course_report;

  -- ===========================================
  -- PROCEDURE: audit_report
  -- Purpose : prints the audit trail since p_since: for each enrollment the
  --           student name and course code, then one line per change
  --           (action, status, score and grade old -> new, user, time),
  --           and finally the number of inserts, updates and deletes
  -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP) (today 00:00)
  -- Rules   : R7
  -- ===========================================
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    -- outer cursor: the distinct enrollments that have audit rows since p_since
    CURSOR c_enrollments IS
      SELECT a.enrollment_id,
             MAX(a.student_id)  AS student_id,
             MAX(c.course_code) AS course_code
      FROM   enrollment_audit a
             LEFT JOIN courses c ON c.course_id = a.course_id
      WHERE  a.changed_at >= p_since
      GROUP  BY a.enrollment_id
      ORDER  BY a.enrollment_id;

    -- inner cursor with a parameter: the audit rows of one enrollment
    CURSOR c_changes (p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
      SELECT audit_id, action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at   >= p_since
      ORDER  BY changed_at, audit_id;

    v_enr       c_enrollments%ROWTYPE;
    v_inserts   PLS_INTEGER := 0;
    v_updates   PLS_INTEGER := 0;
    v_deletes   PLS_INTEGER := 0;
    v_enr_count PLS_INTEGER := 0;

    -- score as text, '-' for NULL (e.g. 78.5, 90, -)
    FUNCTION fmt_score (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
      RETURN NVL(TRIM(TO_CHAR(p_score, 'FM990.0')), '-');
    END fmt_score;
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    DBMS_OUTPUT.PUT_LINE('AUDIT REPORT - changes since '
                         || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

    OPEN c_enrollments;
    LOOP
      FETCH c_enrollments INTO v_enr;
      EXIT WHEN c_enrollments%NOTFOUND;

      v_enr_count := v_enr_count + 1;
      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                           || reg_util_pkg.student_name(v_enr.student_id) || ' | '
                           || NVL(v_enr.course_code, '?'));

      FOR r IN c_changes(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action
                             || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
                             || ' | score '  || fmt_score(r.old_score) || ' -> ' || fmt_score(r.new_score)
                             || ' | grade '  || NVL(r.old_grade, '-')  || ' -> ' || NVL(r.new_grade, '-')
                             || ' | by ' || r.changed_by
                             || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        -- count by action with a CASE inside the loop
        CASE r.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          WHEN 'D' THEN v_deletes := v_deletes + 1;
          ELSE NULL;
        END CASE;
      END LOOP;
    END LOOP;
    CLOSE c_enrollments;

    IF v_enr_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No audit rows since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
    END IF;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
    DBMS_OUTPUT.PUT_LINE('Enrollments reported: ' || v_enr_count
                         || ' | Inserts: ' || v_inserts
                         || ' | Updates: ' || v_updates
                         || ' | Deletes: ' || v_deletes);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
  END audit_report;

END report_pkg;
/

SHOW ERRORS

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

-- The package was re-created from Assignment 5, with the new audit_report procedure added. The following query tests the tuition_for_student function and shows the tuition in RWF for students 1001 to 1005.)
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)       AS student_name,
       report_pkg.tuition_for_student(s.student_id)  AS tuition_rwf
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1005
ORDER  BY s.student_id;

-- ---------------------------------------------------------------------
-- Test of audit_report: three changes, a report, then ROLLBACK
-- ---------------------------------------------------------------------
DECLARE
  v_id enrollments.enrollment_id%TYPE;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_id;

  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
  UPDATE enrollments SET score = score WHERE enrollment_id = 5;
  DELETE FROM enrollments WHERE enrollment_id = v_id;

  report_pkg.audit_report;                                  -- default: since today 00:00
  report_pkg.audit_report(SYSTIMESTAMP + INTERVAL '1' HOUR); -- nothing that late
  ROLLBACK;
END;
/
