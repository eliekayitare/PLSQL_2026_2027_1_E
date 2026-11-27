-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters, session start,
--           current semester
-- Author  : Keza Edwina | ID: 28073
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
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- ---------- private session state (lives for one database session) ----------
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates     NUMBER := 0;
  g_session_start   TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- ===========================================
  -- log_action (PRIVATE)
  -- Purpose : write one row to REGISTRAR_LOG (R8). No COMMIT (R9).
  -- Params  : p_action, p_student_id, p_course_id, p_details (all IN)
  -- ===========================================
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER,
                       p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- ===========================================
  -- can_enroll (PRIVATE)
  -- Purpose : 'OK' or the FIRST failing rule
  -- Params  : p_student_id, p_course_id (IN)
  -- Rules   : R1, R2, R3, R4
  -- ===========================================
  FUNCTION can_enroll(p_student_id IN NUMBER,
                      p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_cnt    NUMBER;
    v_level  NUMBER;
  BEGIN
    -- student must exist
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    -- R1
    IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- course must exist
    BEGIN
      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    -- R2
    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;   -- UNIQUE(student_id, course_id): any row counts
    IF v_cnt > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3
    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    -- R4
    v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
    IF TRUNC(v_level / 100) * 100 = reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- ===========================================
  -- enroll_student (by course ID)  - the ONLY place with enrollment logic
  -- Params  : p_student_id, p_course_id (IN), p_message (OUT)
  -- Rules   : R1-R4, R8, R9
  -- ===========================================
  PROCEDURE enroll_student(p_student_id IN NUMBER,
                           p_course_id  IN NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_rule   VARCHAR2(30);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_rule := can_enroll(p_student_id, p_course_id);

    IF v_rule = 'OK' THEN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
      INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, reg_constants_pkg.c_enroll_active);

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, p_message);
      g_enrolled := g_enrolled + 1;
    ELSE
      p_message := 'Rejected: ' || v_rule;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, p_message);
      g_rejected := g_rejected + 1;
    END IF;
  END enroll_student;

  -- ===========================================
  -- enroll_student (by course code)
  -- Purpose : find course_id, then call the ID version
  -- Params  : p_student_id, p_course_code (IN), p_message (OUT)
  -- ===========================================
  PROCEDURE enroll_student(p_student_id  IN NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_id    courses.course_id%TYPE;
    v_found BOOLEAN := TRUE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_found := FALSE;
    END;

    IF v_found THEN
      enroll_student(p_student_id, v_id, p_message);
    ELSE
      p_message := 'Rejected: COURSE NOT FOUND';
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                 p_message || ' (' || p_course_code || ')');
      g_rejected := g_rejected + 1;
    END IF;
  END enroll_student;

  -- ===========================================
  -- record_score
  -- Purpose : validate, round and store a score and its grade
  -- Params  : p_enrollment_id, p_score (IN), p_message (OUT)
  -- Rules   : R5, R6, R8, R9
  -- ===========================================
  PROCEDURE record_score(p_enrollment_id IN NUMBER,
                         p_score         IN NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;
    v_grade      VARCHAR2(1);
  BEGIN
    BEGIN
      SELECT student_id, course_id, score
      INTO   v_student_id, v_course_id, v_old_score
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   p_message || ' (' || p_enrollment_id || ')');
        g_scores_rejected := g_scores_rejected + 1;
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: score must be between '
                   || reg_constants_pkg.c_score_min || ' and '
                   || reg_constants_pkg.c_score_max;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 p_message || ' (enrollment ' || p_enrollment_id || ', value '
                 || NVL(TO_CHAR(p_score), 'NULL') || ')');
      g_scores_rejected := g_scores_rejected + 1;
    ELSE
      v_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(v_score);

      UPDATE enrollments
      SET    score = v_score, grade = v_grade
      WHERE  enrollment_id = p_enrollment_id;

      p_message := 'Score saved: ' || TO_CHAR(v_score, 'FM990.0') || ' (' || v_grade || ')';
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': '
                 || NVL(TO_CHAR(v_old_score), 'none') || ' -> ' || v_score);
      g_scores_saved := g_scores_saved + 1;
    END IF;
  END record_score;

  -- ===========================================
  -- recalculate_gpa
  -- Purpose : GPA = avg(graded scores) / divisor, 2 decimals, capped
  -- Params  : p_student_id (IN), p_old_gpa, p_new_gpa (OUT)
  -- Rules   : R7, R8, R9 (only when at least one course is graded)
  -- ===========================================
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_avg    NUMBER;
    v_graded NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    SELECT AVG(score), COUNT(score) INTO v_avg, v_graded
    FROM   enrollments
    WHERE  student_id = p_student_id;

    IF v_graded = 0 THEN
      p_new_gpa := p_old_gpa;          -- nothing graded: no change
    ELSE
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
      g_gpa_updates := g_gpa_updates + 1;
    END IF;
  END recalculate_gpa;

  -- ===========================================
  -- print_session_summary
  -- Purpose : print the session counters and start time (no DB writes)
  -- ===========================================
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Registrar session summary ===');
    DBMS_OUTPUT.PUT_LINE('Session started   : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled          : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected          : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved      : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected   : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates       : ' || g_gpa_updates);
  END print_session_summary;

  -- ===========================================
  -- reset_session
  -- Purpose : set all session counters back to zero
  -- ===========================================
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- ---------- initialization section: runs once per session, on first use ----------
BEGIN
  g_session_start := SYSTIMESTAMP;
  BEGIN
    SELECT MAX(semester) INTO g_semester FROM courses;
  EXCEPTION
    WHEN OTHERS THEN g_semester := 'unknown semester';
  END;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/
SHOW ERRORS
