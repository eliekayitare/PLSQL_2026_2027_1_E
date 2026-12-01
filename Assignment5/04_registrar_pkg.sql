-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Private : can_enroll, log_action, session counters, g_start, g_semester
-- Author  : Marwan Essameldin | ID: 28860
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

  -- Private session state (lives per session, NOT rolled back)
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates     NUMBER := 0;
  g_start           TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- log_action (PRIVATE): writes one row to REGISTRAR_LOG (R8). No COMMIT (R9).
  PROCEDURE log_action(p_action VARCHAR2, p_student_id NUMBER,
                       p_course_id NUMBER, p_details VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- can_enroll (PRIVATE): returns 'OK' or the first failing rule (R1-R4).
  -- Order: STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --        ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  FUNCTION can_enroll(p_student_id NUMBER, p_course_id NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_cnt    NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> reg_constants_pkg.c_stu_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_cnt > 0 THEN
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

  -- enroll_student (by ID): the ONLY place where enrollment logic exists.
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER,
                           p_message OUT VARCHAR2) IS
    v_reason VARCHAR2(50);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_reason := can_enroll(p_student_id, p_course_id);
    IF v_reason = 'OK' THEN
      INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
              reg_constants_pkg.c_enr_active);
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                   ' in ' || v_code || ' (' || g_semester || ')';
      g_enrolled := g_enrolled + 1;
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, p_message);
    ELSE
      p_message := 'Rejected: ' || v_reason;
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, p_message);
    END IF;
  END enroll_student;

  -- enroll_student (by code): finds the ID then calls the ID version.
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2,
                           p_message OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: COURSE NOT FOUND';
        g_rejected := g_rejected + 1;
        log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                   p_message || ' (' || p_course_code || ')');
        RETURN;
    END;
    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- record_score: R5, R6, R8. Rejects scores outside 0-100 (score unchanged).
  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER,
                         p_message OUT VARCHAR2) IS
    v_student  enrollments.student_id%TYPE;
    v_course   enrollments.course_id%TYPE;
    v_rounded  NUMBER;
    v_grade    VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id INTO v_student, v_course
      FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        g_scores_rejected := g_scores_rejected + 1;
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   p_message || ' (' || p_enrollment_id || ')');
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min ||
                   ' and ' || reg_constants_pkg.c_score_max;
      g_scores_rejected := g_scores_rejected + 1;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student, v_course,
                 p_message || ' (' || p_score || ')');
    ELSE
      v_rounded := reg_util_pkg.round_score(p_score);
      v_grade   := reg_util_pkg.letter_grade(v_rounded);
      UPDATE enrollments SET score = v_rounded, grade = v_grade
      WHERE  enrollment_id = p_enrollment_id;
      p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_rounded, 'FM990.9'), '.') ||
                   ' (' || v_grade || ')';
      g_scores_saved := g_scores_saved + 1;
      log_action(reg_constants_pkg.c_act_score, v_student, v_course, p_message);
    END IF;
  END record_score;

  -- recalculate_gpa: R7. GPA = avg(graded scores)/25, 2 decimals, max 4.00.
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER,
                            p_new_gpa OUT NUMBER) IS
    v_avg NUMBER;
    v_cnt NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL; p_new_gpa := NULL; RETURN;
    END;

    SELECT AVG(score), COUNT(score) INTO v_avg, v_cnt
    FROM   enrollments WHERE student_id = p_student_id AND score IS NOT NULL;

    IF v_cnt > 0 THEN
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      g_gpa_updates := g_gpa_updates + 1;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    ELSE
      p_new_gpa := p_old_gpa;   -- nothing graded: GPA unchanged
    END IF;
  END recalculate_gpa;

  -- print_session_summary: prints counters + start time. Writes nothing.
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Session summary (started '
                         || TO_CHAR(g_start, 'YYYY-MM-DD HH24:MI:SS') || ') ---');
    DBMS_OUTPUT.PUT_LINE('Enrolled: '        || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected: '        || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved: '    || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates: '     || g_gpa_updates);
  END print_session_summary;

  -- reset_session: counters back to zero.
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0; g_rejected := 0; g_scores_saved := 0;
    g_scores_rejected := 0; g_gpa_updates := 0;
  END reset_session;

-- Initialization section: runs ONCE per session, at the first reference
BEGIN
  g_start := SYSTIMESTAMP;
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/
SHOW ERRORS
