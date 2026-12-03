-- =====================================================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9), with session counters
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- =====================================================================
CREATE OR REPLACE PACKAGE registrar_pkg AS

  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2);

  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2);

  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2);

  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER);

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpas_updated    NUMBER := 0;
  g_session_start   TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- --------------------------------------------------------------------
  -- can_enroll (private)
  -- Purpose : first failing enrollment rule, or 'OK'
  -- Params  : p_student_id, p_course_id (IN NUMBER)
  -- Rules   : R1, R2, R3, R4 in this order: STUDENT NOT FOUND,
  --           STUDENT NOT ACTIVE, COURSE NOT FOUND, ALREADY ENROLLED,
  --           COURSE FULL, GPA TOO LOW
  -- -------------------------------------------------------------------
  FUNCTION can_enroll (p_student_id IN NUMBER,
                       p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF NVL(v_status, ' ') <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id
    AND    status     = reg_constants_pkg.c_enroll_active;
    IF v_count > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    IF REGEXP_LIKE(v_code, '5[0-9]{2}$')
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- ---------------------------------------------------------------
  -- log_action (private)
  -- Purpose : write one row to REGISTRAR_LOG
  -- Params  : p_action, p_student_id, p_course_id, p_details (IN)
  -- Rules   : R8; no COMMIT (R9)
  -- ----------------------------------------------------------------
  PROCEDURE log_action (p_action     IN VARCHAR2,
                        p_student_id IN NUMBER,
                        p_course_id  IN NUMBER,
                        p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
            p_course_id, SUBSTR(p_details, 1, 400));
  END log_action;

  -- -------------------------------------------------------------------
  -- enroll_student (version 1, by course id)
  -- Purpose : enroll a student in a course if every rule passes
  -- Params  : p_student_id, p_course_id (IN), p_message (OUT)
  -- Rules   : R1-R4, R8, R9; this is the only place with the logic
  -- --------------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2) IS
    v_result VARCHAR2(30);
    v_code   courses.course_code%TYPE;
    v_enr_id NUMBER;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;

      SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

      INSERT INTO enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, status)
      VALUES (v_enr_id, p_student_id, p_course_id, SYSDATE,
              reg_constants_pkg.c_enroll_active);

      log_action(reg_constants_pkg.c_act_enroll, p_student_id,
                 p_course_id, 'Enrolled in ' || v_code);
      g_enrolled := g_enrolled + 1;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
    ELSE
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                 p_course_id, v_result);
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ' || v_result;
    END IF;
  END enroll_student;

  -- ---------------------------------------------------------------------
  -- enroll_student (version 2, by course code)
  -- Purpose : find the course id from the code, then call version 1
  -- Params  : p_student_id (IN), p_course_code (IN), p_message (OUT)
  -- Rules   : unknown code gives 'Rejected: COURSE NOT FOUND' because
  --           a NULL id reaches version 1 (logic stays in one place)
  -- ---------------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;   
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_course_id := NULL;
    END;

    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- ------------------------------------------------------------------
  -- record_score
  -- Purpose : validate, round and save a score with its letter grade
  -- Params  : p_enrollment_id, p_score (IN), p_message (OUT)
  -- Rules   : R5 (0-100, nearest 0.5), R6 (grade), R8, R9
  -- -----------------------------------------------------------------
  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;
    v_grade      VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id, score
      INTO   v_student_id, v_course_id, v_old_score
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   'ENROLLMENT NOT FOUND: ' || p_enrollment_id);
        g_scores_rejected := g_scores_rejected + 1;
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                 v_course_id, 'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL'));
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: SCORE MUST BE BETWEEN '
                   || reg_constants_pkg.c_score_min || ' AND '
                   || reg_constants_pkg.c_score_max;
      RETURN;
    END IF;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score, grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
               'Score ' || NVL(TO_CHAR(v_old_score), 'none') || ' -> '
               || v_score || ' (' || v_grade || ')');
    g_scores_saved := g_scores_saved + 1;

    
    p_message := 'Score saved: '
                 || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.')
                 || ' (' || v_grade || ')';
  END record_score;

  -- ------------------------------------------------------------------
  -- recalculate_gpa
  -- Purpose : GPA = average graded score / 25, 2 decimals, max 4.00
  -- Params  : p_student_id (IN), p_old_gpa, p_new_gpa (OUT)
  -- Rules   : R7 (only if at least one graded course), R8, R9
  -- -----------------------------------------------------------------
  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER) IS
    v_graded NUMBER;
    v_avg    NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    SELECT COUNT(score), AVG(score) INTO v_graded, v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    status     = reg_constants_pkg.c_enroll_active;

    IF v_graded = 0 THEN           
      p_new_gpa := p_old_gpa;
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                       reg_constants_pkg.c_gpa_max);

    UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;

    log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
               'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
               || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
    g_gpas_updated := g_gpas_updated + 1;
  END recalculate_gpa;

  -- -------------------------------------------------------------------
  -- session_summary
  -- Purpose : print the session counters and the start time
  -- Params  : none
  -- Rules   : reads package variables only, writes nothing to tables
  -- ------------------------------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started    : '
                         || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Students enrolled  : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved       : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected    : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPAs updated       : ' || g_gpas_updated);
  END print_session_summary;

  -- -------------------------------------------------------
  -- reset_session
  -- Purpose : set all five counters back to zero
  -- Params  : none
  -- Rules   : the session start time is kept
  -- -----------------------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpas_updated    := 0;
  END reset_session;


BEGIN
  g_session_start := SYSTIMESTAMP;
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for '
                       || NVL(g_semester, 'unknown semester'));
END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg
SHOW ERRORS PACKAGE BODY registrar_pkg

SET SERVEROUTPUT ON
DECLARE
  v_msg VARCHAR2(200);
  v_enr NUMBER;
  v_old NUMBER;
  v_new NUMBER;
BEGIN
  registrar_pkg.enroll_student(1001, 'MATH201', v_msg);  DBMS_OUTPUT.PUT_LINE('1: ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS202',   v_msg);  DBMS_OUTPUT.PUT_LINE('2: ' || v_msg);
  registrar_pkg.enroll_student(999999, 'CS101', v_msg);  DBMS_OUTPUT.PUT_LINE('3: ' || v_msg);
  registrar_pkg.enroll_student(1001, 'XX000',   v_msg);  DBMS_OUTPUT.PUT_LINE('4: ' || v_msg);

  SELECT e.enrollment_id INTO v_enr
  FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
  WHERE  e.student_id = 1001 AND c.course_code = 'CS202';

  registrar_pkg.record_score(v_enr, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('5: ' || v_msg);
  registrar_pkg.record_score(v_enr, 120,  v_msg);  DBMS_OUTPUT.PUT_LINE('6: ' || v_msg);
  registrar_pkg.recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('7: GPA ' || v_old || ' -> ' || v_new);

  registrar_pkg.print_session_summary;
  ROLLBACK;
END;
/