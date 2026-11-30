-- ============================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters,
--           session start time, current semester
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE PACKAGE registrar_pkg AS

  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2);

  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2);

  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2);

  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER);

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;

END registrar_pkg;
/

SHOW ERRORS






CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- ---------- private state (session counters) ----------
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates     NUMBER := 0;
  g_start_time      TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- ------------------------------------------------------------
  -- log_action (PRIVATE)
  -- Purpose : write one row to REGISTRAR_LOG
  -- Params  : p_action, p_student_id, p_course_id, p_details (all IN)
  -- Rules   : R8 (no COMMIT here, R9: the caller decides)
  -- ------------------------------------------------------------
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER,
                       p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log
           (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
  END log_action;

  -- ------------------------------------------------------------
  -- can_enroll (PRIVATE)
  -- Purpose : return 'OK' or the first failing rule
  -- Params  : p_student_id, p_course_id (IN NUMBER)
  -- Rules   : R1, R2, R3, R4 in this order: STUDENT NOT FOUND,
  --           STUDENT NOT ACTIVE, COURSE NOT FOUND, ALREADY ENROLLED,
  --           COURSE FULL, GPA TOO LOW
  -- Note    : 500-level means a course code ending in 5xx (e.g. CS501)
  -- ------------------------------------------------------------
  FUNCTION can_enroll(p_student_id IN NUMBER,
                      p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
    v_seats  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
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
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_count > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats := reg_util_pkg.seats_left(p_course_id);
    IF v_seats <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    IF REGEXP_LIKE(v_code, '^[A-Za-z]+5[0-9]{2}$')
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- ------------------------------------------------------------
  -- enroll_student (version 1, by course id)
  -- Purpose : enroll a student or reject with a reason
  -- Params  : p_student_id, p_course_id (IN), p_message (OUT)
  -- Rules   : R1-R4, R8, R9
  -- ------------------------------------------------------------
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_check  VARCHAR2(50);
    v_new_id enrollments.enrollment_id%TYPE;
    v_name   VARCHAR2(101);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check <> 'OK' THEN
      p_message := 'Rejected: ' || v_check;
      log_action(reg_constants_pkg.c_act_enroll_rejected,
                 p_student_id, p_course_id, p_message);
      g_rejected := g_rejected + 1;
      RETURN;
    END IF;

       v_new_id := enrollment_seq.NEXTVAL; 

    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date, status)
    VALUES (v_new_id, p_student_id, p_course_id, SYSDATE,
            reg_constants_pkg.c_enrollment_active);

    v_name := reg_util_pkg.student_name(p_student_id);
    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

    p_message := 'Enrolled: ' || v_name || ' in ' || v_code ||
                 ' (' || g_semester || ')';
    log_action(reg_constants_pkg.c_act_enroll,
               p_student_id, p_course_id, p_message);
    g_enrolled := g_enrolled + 1;
  END enroll_student;

  -- ------------------------------------------------------------
  -- enroll_student (version 2, by course code)
  -- Purpose : find the course id, then call version 1
  -- Params  : p_student_id, p_course_code (IN), p_message (OUT)
  -- Rules   : COURSE NOT FOUND if the code does not exist
  -- ------------------------------------------------------------
  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: COURSE NOT FOUND';
        log_action(reg_constants_pkg.c_act_enroll_rejected,
                   p_student_id, NULL,
                   p_message || ' (' || p_course_code || ')');
        g_rejected := g_rejected + 1;
        RETURN;
    END;

    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- ------------------------------------------------------------
  -- record_score
  -- Purpose : validate, round and store a score and its letter grade
  -- Params  : p_enrollment_id, p_score (IN), p_message (OUT)
  -- Rules   : R5, R6, R8, R9
  -- ------------------------------------------------------------
  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_rounded    NUMBER;
    v_grade      VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id INTO v_student_id, v_course_id
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND, score unchanged';
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   'Enrollment ' || p_enrollment_id || ': ' || p_message);
        g_scores_rejected := g_scores_rejected + 1;
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_min_score
       OR p_score > reg_constants_pkg.c_max_score THEN
      p_message := 'Rejected: score must be between ' ||
                   reg_constants_pkg.c_min_score || ' and ' ||
                   reg_constants_pkg.c_max_score || ', score unchanged';
      log_action(reg_constants_pkg.c_act_score_rejected,
                 v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': ' || p_message);
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END IF;

    v_rounded := reg_util_pkg.round_score(p_score);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);

    UPDATE enrollments
    SET    score = v_rounded, grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') ||
                 ' (' || v_grade || ')';
    log_action(reg_constants_pkg.c_act_score,
               v_student_id, v_course_id,
               'Enrollment ' || p_enrollment_id || ': ' || p_message);
    g_scores_saved := g_scores_saved + 1;
  END record_score;

  -- ------------------------------------------------------------
  -- recalculate_gpa
  -- Purpose : GPA = average of graded scores / divisor, 2 decimals, capped
  -- Params  : p_student_id (IN), p_old_gpa, p_new_gpa (OUT)
  -- Rules   : R7 (only when at least one course is graded), R8, R9
  -- ------------------------------------------------------------
  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_graded NUMBER;
    v_avg    NUMBER;
  BEGIN
    p_old_gpa := NULL;
    p_new_gpa := NULL;

    BEGIN
      SELECT gpa INTO p_old_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN;
    END;

    SELECT COUNT(score), AVG(score) INTO v_graded, v_avg
    FROM   enrollments WHERE student_id = p_student_id;

    IF v_graded = 0 THEN
      p_new_gpa := p_old_gpa;
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                       reg_constants_pkg.c_gpa_max);

    UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;

    log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
               'GPA changed from ' || NVL(TO_CHAR(p_old_gpa, 'FM990.00'), 'none') ||
               ' to ' || TO_CHAR(p_new_gpa, 'FM990.00'));
    g_gpa_updates := g_gpa_updates + 1;
  END recalculate_gpa;

  -- ------------------------------------------------------------
  -- print_session_summary
  -- Purpose : print the session counters and the session start time
  -- Params  : none
  -- Rules   : writes nothing to the database
  -- ------------------------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Session started : ' ||
                         TO_CHAR(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
  END print_session_summary;

  -- ------------------------------------------------------------
  -- reset_session
  -- Purpose : set all session counters back to zero
  -- Params  : none
  -- ------------------------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- ---------- initialization section ----------
BEGIN
  g_start_time := SYSTIMESTAMP;
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS








SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG')
ORDER BY object_name, object_type;






SET SERVEROUTPUT ON
DECLARE
  v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.print_session_summary;
END;
/
ROLLBACK;








SET SERVEROUTPUT ON
BEGIN
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/


SELECT sequence_name, last_number
FROM   user_sequences
ORDER BY sequence_name;