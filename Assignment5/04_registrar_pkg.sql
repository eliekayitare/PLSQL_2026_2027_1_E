-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED;
CREATE OR REPLACE PACKAGE registrar_pkg AS
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER,
                           p_message OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2,
                           p_message OUT VARCHAR2);
  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER,
                         p_message OUT VARCHAR2);
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER,
                            p_new_gpa OUT NUMBER);
  PROCEDURE print_session_summary;
  PROCEDURE reset_session;
END registrar_pkg;
/
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
  g_enrolled NUMBER := 0;
  g_rejected NUMBER := 0;
  g_scores_saved NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpas_updated NUMBER := 0;
  g_started_at TIMESTAMP WITH TIME ZONE;
  g_semester courses.semester%TYPE;

  -- Private: writes an action, student, course and details; R8, R9.
  PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER,
                       p_course_id IN NUMBER DEFAULT NULL,
                       p_details IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO registrar_log(log_id, action, student_id, course_id, details)
    VALUES(registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
           SUBSTR(p_details, 1, 400));
  END log_action;

  -- Private: student/course IDs IN; returns the first failing rule; R1-R4.
  FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER)
    RETURN VARCHAR2 IS
    l_status students.status%TYPE;
    l_gpa students.gpa%TYPE;
    l_code courses.course_code%TYPE;
    l_count NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO l_status, l_gpa
      FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;
    IF l_status IS NULL OR l_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;
    BEGIN
      SELECT course_code INTO l_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;
    SELECT COUNT(*) INTO l_count FROM enrollments
    WHERE student_id = p_student_id AND course_id = p_course_id;
    IF l_count > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;
    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;
    IF SUBSTR(REGEXP_SUBSTR(l_code, '[0-9]+'), 1, 1) =
        reg_constants_pkg.c_restricted_level
       AND (l_gpa IS NULL OR l_gpa < reg_constants_pkg.c_level_500_min_gpa) THEN
      RETURN 'GPA TOO LOW';
    END IF;
    RETURN 'OK';
  END can_enroll;

  -- Student/course IDs IN, message OUT; checks and enrolls once; R1-R4, R8-R9.
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER,
                           p_message OUT VARCHAR2) IS
    l_reason VARCHAR2(40);
    l_code courses.course_code%TYPE;
  BEGIN
    l_reason := can_enroll(p_student_id, p_course_id);
    IF l_reason <> 'OK' THEN
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id,
                 p_course_id, l_reason);
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ' || l_reason;
      RETURN;
    END IF;
    SELECT course_code INTO l_code FROM courses WHERE course_id = p_course_id;
    BEGIN
      INSERT INTO enrollments(enrollment_id, student_id, course_id,
                              enrollment_date, grade, score, status)
      VALUES(enrollment_seq.NEXTVAL, p_student_id, p_course_id,
             SYSDATE, NULL, NULL, reg_constants_pkg.c_enrollment_active);
    EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id,
                 p_course_id, 'ALREADY ENROLLED');
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ALREADY ENROLLED';
      RETURN;
    END;
    log_action(reg_constants_pkg.c_log_enroll, p_student_id,
               p_course_id, 'Student enrolled successfully');
    g_enrolled := g_enrolled + 1;
    p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                 ' in ' || l_code || ' (' || g_semester || ')';
  END enroll_student;

  -- Student ID/course code IN, message OUT; delegates to ID version; R1-R4, R8-R9.
  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2,
                           p_message OUT VARCHAR2) IS
    l_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO l_id FROM courses WHERE course_code = p_course_code;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id,
                 NULL, 'COURSE NOT FOUND: ' || p_course_code);
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: COURSE NOT FOUND';
      RETURN;
    END;
    enroll_student(p_student_id, l_id, p_message);
  END enroll_student;

  -- Enrollment/score IN, message OUT; validates before saving; R5-R6, R8-R9.
  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER,
                         p_message OUT VARCHAR2) IS
    l_student_id NUMBER;
    l_course_id NUMBER;
    l_old_score NUMBER;
    l_score NUMBER;
    l_grade enrollments.grade%TYPE;
    l_reason VARCHAR2(100);
  BEGIN
    SELECT MAX(student_id), MAX(course_id), MAX(score)
    INTO l_student_id, l_course_id, l_old_score
    FROM enrollments WHERE enrollment_id = p_enrollment_id;
    IF p_score IS NULL OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      l_reason := 'score must be between ' || reg_constants_pkg.c_score_min ||
                  ' and ' || reg_constants_pkg.c_score_max;
    ELSIF l_student_id IS NULL THEN
      l_reason := 'enrollment not found';
    END IF;
    IF l_reason IS NOT NULL THEN
      log_action(reg_constants_pkg.c_log_score_rejected, l_student_id,
                 l_course_id, 'Enrollment ' || p_enrollment_id || ': ' || l_reason);
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: ' || l_reason;
      RETURN;
    END IF;
    l_score := reg_util_pkg.round_score(p_score);
    l_grade := reg_util_pkg.letter_grade(l_score);
    UPDATE enrollments SET score = l_score, grade = l_grade
    WHERE enrollment_id = p_enrollment_id;
    log_action(reg_constants_pkg.c_log_score, l_student_id, l_course_id,
               'Enrollment ' || p_enrollment_id || ': ' ||
               NVL(TO_CHAR(l_old_score), 'NULL') || ' -> ' || l_score);
    g_scores_saved := g_scores_saved + 1;
    p_message := 'Score saved: ' || l_score || ' (' || l_grade || ')';
  END record_score;

  -- Student ID IN, old/new GPA OUT; skips ungraded students; R7-R9.
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER,
                            p_new_gpa OUT NUMBER) IS
    l_average NUMBER;
  BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    SELECT AVG(score) INTO l_average FROM enrollments
    WHERE student_id = p_student_id;
    p_new_gpa := p_old_gpa;
    IF l_average IS NULL THEN RETURN; END IF;
    p_new_gpa := LEAST(reg_constants_pkg.c_gpa_max,
                      ROUND(l_average / reg_constants_pkg.c_gpa_divisor, 2));
    IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      log_action(reg_constants_pkg.c_log_gpa_update, p_student_id,
                 p_details => 'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                              ' -> ' || p_new_gpa);
      g_gpas_updated := g_gpas_updated + 1;
    END IF;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    p_old_gpa := NULL;
    p_new_gpa := NULL;
    DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
  END recalculate_gpa;

  -- No parameters; prints private session counters; R9.
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Session started: ' ||
                        TO_CHAR(g_started_at, 'YYYY-MM-DD HH24:MI:SS TZH:TZM'));
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || g_enrolled || ' | Rejected: ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved: ' || g_scores_saved ||
                        ' | Scores rejected: ' || g_scores_rejected ||
                        ' | GPA updates: ' || g_gpas_updated);
  END print_session_summary;

  -- No parameters; clears counters, keeping the original start time; R9.
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0;
    g_rejected := 0;
    g_scores_saved := 0;
    g_scores_rejected := 0;
    g_gpas_updated := 0;
  END reset_session;
BEGIN
  g_started_at := SYSTIMESTAMP;
  -- The lab uses one semester. MAX gives a deterministic result if more exist.
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(g_semester, 'Unknown semester'));
END registrar_pkg;
/
SHOW ERRORS PACKAGE registrar_pkg
SHOW ERRORS PACKAGE BODY registrar_pkg

-- Initialization runs on the first call in this session, not on the second.
BEGIN
  registrar_pkg.print_session_summary;
  registrar_pkg.print_session_summary;
END;
/
