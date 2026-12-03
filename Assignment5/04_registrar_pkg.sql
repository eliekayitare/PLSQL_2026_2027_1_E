-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS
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

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

  -- ---------- private session state (3.4) ----------
  g_enrolled        PLS_INTEGER := 0;
  g_rejected        PLS_INTEGER := 0;
  g_scores_saved    PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpa_updates     PLS_INTEGER := 0;
  g_started         TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- -------------------------------------------
  -- PRIVATE log_action
  -- Purpose: writes one row to REGISTRAR_LOG
  -- Params : p_action, p_student_id, p_course_id, p_details (all IN)
  -- Rules  : R8, R9 (no COMMIT)
  -- -------------------------------------------
  PROCEDURE log_action(p_action     IN registrar_log.action%TYPE,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER   DEFAULT NULL,
                       p_details    IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- -------------------------------------------
  -- PRIVATE student_average
  -- Purpose: average of graded scores (NULL if none graded)
  -- Params : p_student_id IN
  -- Rules  : R7 input
  -- -------------------------------------------
  FUNCTION student_average(p_student_id IN NUMBER) RETURN NUMBER IS
    v_avg NUMBER;
  BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
    RETURN v_avg;
  END student_average;

  -- -------------------------------------------
  -- PRIVATE can_enroll
  -- Purpose: 'OK' or the first failing rule
  -- Params : p_student_id, p_course_id (IN)
  -- Rules  : R1, R2, R3, R4
  -- -------------------------------------------
  FUNCTION can_enroll(p_student_id IN NUMBER,
                      p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status   students.status%TYPE;
    v_gpa      students.gpa%TYPE;
    v_code     courses.course_code%TYPE;
    v_existing NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
        FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF NVL(v_status, 'x') <> reg_constants_pkg.c_status_active THEN
      RETURN 'STUDENT NOT ACTIVE';                         -- R1
    END IF;

    BEGIN
      SELECT course_code INTO v_code
        FROM courses WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_existing
      FROM enrollments
     WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_existing > 0 THEN
      RETURN 'ALREADY ENROLLED';                           -- R2
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';                                -- R3
    END IF;

    IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1))
         >= reg_constants_pkg.c_restricted_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';                                -- R4
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- -------------------------------------------
  -- PUBLIC enroll_student (by course ID)
  -- Purpose: enrolls if can_enroll = 'OK', otherwise rejects
  -- Params : p_student_id IN, p_course_id IN, p_message OUT
  -- Rules  : R1-R4 (via can_enroll), R8, R9
  -- -------------------------------------------
  PROCEDURE enroll_student(p_student_id IN NUMBER,
                           p_course_id  IN NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_reply VARCHAR2(40);
    v_code  courses.course_code%TYPE;
  BEGIN
    v_reply := can_enroll(p_student_id, p_course_id);

    IF v_reply = 'OK' THEN
      INSERT INTO enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, grade, score, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
              SYSDATE, NULL, NULL, reg_constants_pkg.c_status_active);

      SELECT course_code INTO v_code
        FROM courses WHERE course_id = p_course_id;

      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code);
      g_enrolled := g_enrolled + 1;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
    ELSE
      log_action(reg_constants_pkg.c_act_enroll_rejected,
                 p_student_id, p_course_id, v_reply);
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ' || v_reply;
    END IF;
  END enroll_student;

  -- -------------------------------------------
  -- PUBLIC enroll_student (by course code)
  -- Purpose: finds the course_id, then calls the ID version
  -- Params : p_student_id IN, p_course_code IN, p_message OUT
  -- Rules  : same as the ID version (logic exists only once)
  -- -------------------------------------------
  PROCEDURE enroll_student(p_student_id  IN NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
        FROM courses WHERE course_code = p_course_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                   'COURSE NOT FOUND: ' || p_course_code);
        g_rejected := g_rejected + 1;
        p_message := 'Rejected: COURSE NOT FOUND';
        RETURN;
    END;

    enroll_student(p_student_id, v_course_id, p_message);  -- ID version
  END enroll_student;

  -- -------------------------------------------
  -- PUBLIC record_score
  -- Purpose: validates, rounds and stores a score + letter grade
  -- Params : p_enrollment_id IN, p_score IN, p_message OUT
  -- Rules  : R5, R6, R8, R9
  -- -------------------------------------------
  PROCEDURE record_score(p_enrollment_id IN NUMBER,
                         p_score         IN NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_score      NUMBER;
    v_grade      enrollments.grade%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
  BEGIN
    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                 'Enrollment ' || p_enrollment_id || ': score '
                 || NVL(TO_CHAR(p_score), 'NULL') || ' out of range');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: score must be between '
                   || reg_constants_pkg.c_score_min || ' and '
                   || reg_constants_pkg.c_score_max;
      RETURN;
    END IF;

    SELECT MAX(score), MAX(student_id), MAX(course_id)
      INTO v_old_score, v_student_id, v_course_id
      FROM enrollments WHERE enrollment_id = p_enrollment_id;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);

    UPDATE enrollments
       SET score = v_score, grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
      log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                 'Enrollment ' || p_enrollment_id || ' not found');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    ELSE
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': old '
                 || NVL(TO_CHAR(v_old_score), 'none') || ', new ' || v_score);
      g_scores_saved := g_scores_saved + 1;
      p_message := 'Score saved: '
                   || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.')
                   || ' (' || v_grade || ')';
    END IF;
  END record_score;

  -- -------------------------------------------
  -- PUBLIC recalculate_gpa
  -- Purpose: GPA = average / 25, max 4.00, only if something is graded
  -- Params : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- Rules  : R7, R8, R9
  -- -------------------------------------------
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_avg  NUMBER;
    v_calc NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    v_avg := student_average(p_student_id);
    IF v_avg IS NULL THEN
      p_new_gpa := p_old_gpa;                 -- nothing graded: no change
      RETURN;
    END IF;

    v_calc := LEAST(reg_constants_pkg.c_gpa_max,
                    ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2));
    p_new_gpa := v_calc;

    IF p_old_gpa IS NULL OR p_old_gpa <> v_calc THEN
      UPDATE students SET gpa = v_calc WHERE student_id = p_student_id;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
                 || ' -> ' || TO_CHAR(v_calc, 'FM0.00'));
      g_gpa_updates := g_gpa_updates + 1;
    END IF;
  END recalculate_gpa;

  -- -------------------------------------------
  -- PUBLIC print_session_summary
  -- Purpose: prints the session counters and start time
  -- -------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started : '
                         || TO_CHAR(g_started, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
  END print_session_summary;

  -- -------------------------------------------
  -- PUBLIC reset_session
  -- Purpose: sets all counters back to zero
  -- -------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0; g_rejected := 0;
    g_scores_saved := 0; g_scores_rejected := 0; g_gpa_updates := 0;
  END reset_session;

-- ---------- initialization section: runs once per session ----------
BEGIN
  g_started := SYSTIMESTAMP;
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

-- ---------- quick check (undone with ROLLBACK) ----------
SET SERVEROUTPUT ON
DECLARE
  v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.print_session_summary;
END;
/
ROLLBACK;