-- Assignment 5 
--Phase 3: registrar_pkg
-- ====================================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- =====================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE PACKAGE registrar_pkg AS
  PROCEDURE enroll_student(p_student_id IN NUMBER,
                           p_course_id  IN NUMBER,
                           p_message    OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id  IN NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message     OUT VARCHAR2);
  PROCEDURE record_score(p_enrollment_id IN NUMBER,
                         p_score         IN NUMBER,
                         p_message       OUT VARCHAR2);
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER);
  PROCEDURE print_session_summary;
  PROCEDURE reset_session;
END registrar_pkg;
/

-- Private session state: counters, start time, semester
-- 3.2 Private routines (body only): log_action and can_enroll
-- log_action (private) | action, student, course, details | R8
set serveroutput on;
 CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
  g_enrolled        PLS_INTEGER := 0;
  g_rejected        PLS_INTEGER := 0;
  g_scores_saved    PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpas_updated    PLS_INTEGER := 0;
  g_started         TIMESTAMP;
  g_semester        courses.semester%TYPE;
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER,
                       p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;
  
  FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_level  PLS_INTEGER;
    v_cnt    PLS_INTEGER;
  BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_cnt > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) / 100) * 100;
    IF v_level = reg_constants_pkg.c_advanced_level
       AND v_gpa < reg_constants_pkg.c_min_gpa_advanced THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;
  /


  -- 3.3 Public procedures (same behaviour as Assignment 4)
  -- enroll_student (by id) | student, course, OUT message | R1-R4, R8
  set serveroutput on;
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
  PROCEDURE enroll_student(p_student_id IN NUMBER,
                           p_course_id  IN NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_result VARCHAR2(40);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);
    IF v_result = 'OK' THEN
      INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
      VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
              p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_enrollment_active);
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
      g_enrolled := g_enrolled + 1;
    ELSE
      p_message := 'Rejected: ' || v_result;
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, p_message);
      g_rejected := g_rejected + 1;
    END IF;
  END enroll_student;

  PROCEDURE enroll_student(p_student_id  IN NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_course_id
    FROM   courses WHERE course_code = UPPER(TRIM(p_course_code));
    enroll_student(p_student_id, v_course_id, p_message);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: COURSE NOT FOUND';
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
                 p_message || ' (' || p_course_code || ')');
      g_rejected := g_rejected + 1;
  END enroll_student;

  PROCEDURE record_score(p_enrollment_id IN NUMBER,
                         p_score         IN NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_score      NUMBER;
    v_grade      VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id INTO v_student_id, v_course_id
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: ENROLLMENT NOT FOUND';
      log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                 p_message || ' (' || p_enrollment_id || ')');
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: SCORE MUST BE BETWEEN ' || reg_constants_pkg.c_score_min
                   || ' AND ' || reg_constants_pkg.c_score_max;
      log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
                 p_message || ' (' || p_score || ')');
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END IF;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);
    UPDATE enrollments SET score = v_score, grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id, p_message);
    g_scores_saved := g_scores_saved + 1;
  END record_score;

  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_graded PLS_INTEGER;
    v_avg    NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
      RETURN;
    END;

    SELECT COUNT(score), AVG(score) INTO v_graded, v_avg
    FROM   enrollments WHERE student_id = p_student_id;

    IF v_graded = 0 THEN
      p_new_gpa := p_old_gpa;
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                             reg_constants_pkg.c_gpa_decimals),
                       reg_constants_pkg.c_gpa_max);
    UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
    log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
               'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    g_gpas_updated := g_gpas_updated + 1;
  END recalculate_gpa;
/
  
  -- 3.4  Session procedures and intialization
  -- print_session_summary | prints the counters and the session start time
  set serveroutput on;
 CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
  g_enrolled        PLS_INTEGER := 0;
  g_rejected        PLS_INTEGER := 0;
  g_scores_saved    PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpas_updated    PLS_INTEGER := 0;
  g_started         TIMESTAMP;
  g_semester        courses.semester%TYPE;
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_started, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpas_updated);
  END print_session_summary;

  -- reset_session | sets all counters back to zero
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpas_updated    := 0;
  END reset_session;


-- 3.4 (part 3) Initialization section: runs once per session, at the
-- first call to the package
BEGIN
  g_started := SYSTIMESTAMP;
  BEGIN
    SELECT MAX(INITCAP(semester)) INTO g_semester FROM courses;
  EXCEPTION WHEN OTHERS THEN g_semester := NULL;
  END;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS