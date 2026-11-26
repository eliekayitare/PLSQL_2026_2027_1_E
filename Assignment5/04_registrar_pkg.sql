-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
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

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- Private session state (one copy per database session)
  g_enrolled       NUMBER := 0;
  g_rejected       NUMBER := 0;
  g_scores_saved   NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates    NUMBER := 0;
  g_start_time     TIMESTAMP;
  g_semester       courses.semester%TYPE;

  -- -----------------------------------------
  -- log_action (private)
  -- Purpose : write one row to REGISTRAR_LOG
  -- Params  : p_action, p_student_id, p_course_id, p_details
  -- Rules   : R8, R9 (no COMMIT or ROLLBACK)
  -- -----------------------------------------
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER,
                       p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- -----------------------------------------
  -- can_enroll (private)
  -- Purpose : first failing enrollment rule, or 'OK'
  -- Params  : p_student_id, p_course_id
  -- Rules   : R1, R2, R3, R4 in the order: STUDENT NOT FOUND,
  --           STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  -- -----------------------------------------
  FUNCTION can_enroll(p_student_id IN NUMBER,
                      p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa
      INTO   v_status, v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code
      INTO   v_code
      FROM   courses
      WHERE  course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*)
    INTO   v_count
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

    IF TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) >= reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- -----------------------------------------
  -- enroll_student (by course ID)
  -- Purpose : enroll a student in a course, or reject
  -- Params  : p_student_id IN, p_course_id IN, p_message OUT
  -- Rules   : R1-R4, R8, R9
  -- -----------------------------------------
  PROCEDURE enroll_student(p_student_id IN NUMBER,
                           p_course_id  IN NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_check         VARCHAR2(30);
    v_code          courses.course_code%TYPE;
    v_enrollment_id enrollments.enrollment_id%TYPE;
  BEGIN
    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
      SELECT course_code
      INTO   v_code
      FROM   courses
      WHERE  course_id = p_course_id;

      SELECT NVL(MAX(enrollment_id), 0) + 1
      INTO   v_enrollment_id
      FROM   enrollments;

      INSERT INTO enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, status)
      VALUES (v_enrollment_id, p_student_id, p_course_id,
              SYSDATE, reg_constants_pkg.c_enroll_active);

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      g_enrolled := g_enrolled + 1;
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 p_message);
    ELSE
      p_message := 'Rejected: ' || v_check;
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                 p_course_id, p_message);
    END IF;
  END enroll_student;

  -- -----------------------------------------
  -- enroll_student (by course code)
  -- Purpose : find the course ID, then call the ID version
  -- Params  : p_student_id IN, p_course_code IN, p_message OUT
  -- Rules   : R1-R4, R8, R9 ('COURSE NOT FOUND' if no such code)
  -- -----------------------------------------
  PROCEDURE enroll_student(p_student_id  IN NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  course_code = p_course_code;

    enroll_student(p_student_id, v_course_id, p_message);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: COURSE NOT FOUND';
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                 p_message || ' (' || p_course_code || ')');
  END enroll_student;

  -- -----------------------------------------
  -- record_score
  -- Purpose : validate, round and store a score and its grade
  -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
  -- Rules   : R5, R6, R8, R9
  -- -----------------------------------------
  PROCEDURE record_score(p_enrollment_id IN NUMBER,
                         p_score         IN NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_score      NUMBER;
    v_grade      VARCHAR2(1);
  BEGIN
    BEGIN
      SELECT student_id, course_id
      INTO   v_student_id, v_course_id
      FROM   enrollments
      WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        g_scores_rejected := g_scores_rejected + 1;
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   p_message || ' (enrollment ' || p_enrollment_id || ')');
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: SCORE MUST BE BETWEEN '
                   || reg_constants_pkg.c_score_min || ' AND '
                   || reg_constants_pkg.c_score_max;
      g_scores_rejected := g_scores_rejected + 1;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                 v_course_id, p_message || ' (score ' || p_score || ')');
    ELSE
      v_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(v_score);

      UPDATE enrollments
      SET    score = v_score,
             grade = v_grade
      WHERE  enrollment_id = p_enrollment_id;

      p_message := 'Score saved: ' || TO_CHAR(v_score, 'FM990.0')
                   || ' (' || v_grade || ')';
      g_scores_saved := g_scores_saved + 1;
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 p_message || ' (entered ' || p_score || ')');
    END IF;
  END record_score;

  -- -----------------------------------------
  -- recalculate_gpa
  -- Purpose : recompute a student's GPA from the graded scores
  -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- Rules   : R7, R8, R9 (only when at least one course is graded)
  -- -----------------------------------------
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_avg    NUMBER;
    v_graded NUMBER;
  BEGIN
    BEGIN
      SELECT gpa
      INTO   p_old_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    SELECT AVG(score), COUNT(score)
    INTO   v_avg, v_graded
    FROM   enrollments
    WHERE  student_id = p_student_id;

    IF v_graded = 0 THEN
      p_new_gpa := p_old_gpa;
    ELSE
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);

      UPDATE students
      SET    gpa = p_new_gpa
      WHERE  student_id = p_student_id;

      g_gpa_updates := g_gpa_updates + 1;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    END IF;
  END recalculate_gpa;

  -- -----------------------------------------
  -- print_session_summary
  -- Purpose : print the session counters and the start time
  -- Params  : none
  -- Rules   : reads private state only, writes nothing to the database
  -- -----------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started   : '
                         || TO_CHAR(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Students enrolled : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved      : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected   : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates       : ' || g_gpa_updates);
  END print_session_summary;

  -- -----------------------------------------
  -- reset_session
  -- Purpose : set every session counter back to zero
  -- Params  : none
  -- Rules   : no database change
  -- -----------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- Initialization section: runs once per session, on the first call
BEGIN
  g_start_time := SYSTIMESTAMP;

  SELECT MAX(semester)
  INTO   g_semester
  FROM   courses;

  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/
