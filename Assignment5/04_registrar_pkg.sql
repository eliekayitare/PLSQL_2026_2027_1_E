-- ==========================================
-- FILE: 04_registrar_pkg.sql
-- ==========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2);
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
  PROCEDURE print_session_summary;
  PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS
  -- Private session state
  g_session_start TIMESTAMP;
  g_current_sem courses.semester%TYPE;
  g_enrolled PLS_INTEGER := 0;
  g_rejected PLS_INTEGER := 0;
  g_scores_saved PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpa_updates PLS_INTEGER := 0;

  -- Private log routine
  PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER, p_details IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log(log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
  END log_action;

  -- Private eligibility check
  FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_dup NUMBER;
    v_seats NUMBER;
    v_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
  BEGIN
    BEGIN
      SELECT status, NVL(gpa,0) INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> reg_constants_pkg.c_status_active THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_dup FROM enrollments
     WHERE student_id = p_student_id AND course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
    IF v_dup > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    v_seats := reg_util_pkg.seats_left(p_course_id);
    IF v_seats IS NULL OR v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF v_code LIKE '5%' AND v_gpa < reg_constants_pkg.c_gpa_min_500 THEN RETURN 'GPA TOO LOW'; END IF;

    RETURN 'OK';
  END can_enroll;

  -- Public enroll by ID
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
    v_check VARCHAR2(50);
    v_name VARCHAR2(100);
    v_code courses.course_code%TYPE;
    v_sem courses.semester%TYPE;
  BEGIN
    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
      INSERT INTO enrollments(enrollment_id, student_id, course_id, enrollment_date, status)
      VALUES (enrollments_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active);

      v_name := reg_util_pkg.student_name(p_student_id);
      SELECT course_code, semester INTO v_code, v_sem FROM courses WHERE course_id = p_course_id;
      p_message := 'Enrolled: ' || v_name || ' in ' || v_code || ' (' || v_sem || ')';
      log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
      g_enrolled := g_enrolled + 1;
    ELSE
      p_message := 'Rejected: ' || v_check;
      log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, p_course_id, p_message);
      g_rejected := g_rejected + 1;
    END IF;
  END enroll_student;

  -- Public enroll by Code
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: COURSE NOT FOUND';
      log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, NULL, p_message);
      g_rejected := g_rejected + 1;
      RETURN;
    END;
    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- Public record score
  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
    v_student NUMBER;
    v_course NUMBER;
    v_rounded NUMBER;
    v_letter VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id INTO v_student, v_course FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: ENROLLMENT NOT FOUND';
      log_action(reg_constants_pkg.c_log_score_rej, NULL, NULL, p_message);
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END;

    IF p_score < reg_constants_pkg.c_score_min OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: INVALID SCORE';
      log_action(reg_constants_pkg.c_log_score_rej, v_student, v_course, p_message);
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END IF;

    v_rounded := reg_util_pkg.round_score(p_score);
    v_letter := reg_util_pkg.letter_grade(v_rounded);

    UPDATE enrollments SET score = v_rounded, grade = v_letter WHERE enrollment_id = p_enrollment_id;
    p_message := 'Score saved: ' || TO_CHAR(v_rounded) || ' (' || v_letter || ')';
    log_action(reg_constants_pkg.c_log_score, v_student, v_course, p_message);
    g_scores_saved := g_scores_saved + 1;
  END record_score;

  -- Public recalculate GPA
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
    v_avg NUMBER;
    v_cnt NUMBER;
  BEGIN
    SELECT NVL(gpa,0) INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    SELECT COUNT(*), AVG(score) INTO v_cnt, v_avg FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
    IF v_cnt = 0 THEN p_new_gpa := p_old_gpa; RETURN; END IF;
    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);
    UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
    log_action(reg_constants_pkg.c_log_gpa, p_student_id, NULL, 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    g_gpa_updates := g_gpa_updates + 1;
  END recalculate_gpa;

  -- Print Session Summary
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Started : ' || TO_CHAR(g_session_start,'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates : ' || g_gpa_updates);
  END print_session_summary;

  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0; g_rejected := 0; g_scores_saved := 0; g_scores_rejected := 0; g_gpa_updates := 0;
  END reset_session;

BEGIN
  -- Initialization Section
  g_session_start := SYSTIMESTAMP;
  BEGIN
    SELECT MAX(semester) INTO g_current_sem FROM courses;
  EXCEPTION WHEN OTHERS THEN g_current_sem := 'N/A';
  END;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_sem);
END registrar_pkg;
/
SHOW ERRORS