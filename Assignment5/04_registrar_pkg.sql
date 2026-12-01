-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, scores, GPA and per-session counters (R1-R9).
-- Public: enroll_student (ID/code overloads), record_score, recalculate_gpa,
--         print_session_summary, reset_session.
-- Author: Mugabe Alexis | ID: 20251SEN154
CREATE OR REPLACE PACKAGE registrar_pkg IS
  PROCEDURE enroll_student(p_student_id IN NUMBER,p_course_id IN NUMBER,p_message OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id IN NUMBER,p_course_code IN VARCHAR2,p_message OUT VARCHAR2);
  PROCEDURE record_score(p_enrollment_id IN NUMBER,p_score IN NUMBER,p_message OUT VARCHAR2);
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,p_old_gpa OUT NUMBER,p_new_gpa OUT NUMBER);
  PROCEDURE print_session_summary;
  PROCEDURE reset_session;
END registrar_pkg;
/
CREATE OR REPLACE PACKAGE BODY registrar_pkg IS
  g_enrolled PLS_INTEGER:=0; g_rejected PLS_INTEGER:=0;
  g_scores_saved PLS_INTEGER:=0; g_scores_rejected PLS_INTEGER:=0; g_gpas_updated PLS_INTEGER:=0;
  g_started TIMESTAMP WITH TIME ZONE;
  g_semester VARCHAR2(100);

  -- Private: eligibility check in mandated first-failure order (R1-R4).
  FUNCTION can_enroll(p_student_id NUMBER,p_course_id NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE; v_gpa students.gpa%TYPE; v_code courses.course_code%TYPE;
    v_count NUMBER;
  BEGIN
    BEGIN SELECT status,gpa INTO v_status,v_gpa FROM students WHERE student_id=p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND'; END;
    IF v_status<>reg_constants_pkg.c_student_active THEN RETURN 'STUDENT NOT ACTIVE'; END IF;
    BEGIN SELECT course_code INTO v_code FROM courses WHERE course_id=p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND'; END;
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id=p_student_id AND course_id=p_course_id;
    IF v_count>0 THEN RETURN 'ALREADY ENROLLED'; END IF;
    IF reg_util_pkg.seats_left(p_course_id)<=0 THEN RETURN 'COURSE FULL'; END IF;
    IF REGEXP_LIKE(v_code,'.*5[0-9]{2}$') AND NVL(v_gpa,0)<reg_constants_pkg.c_500_level_min_gpa THEN RETURN 'GPA TOO LOW'; END IF;
    RETURN 'OK';
  END;

  -- Private: writes audit row; transaction remains caller-controlled (R8-R9).
  PROCEDURE log_action(p_action VARCHAR2,p_student_id NUMBER,p_course_id NUMBER,p_details VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log(log_id,action,student_id,course_id,details,logged_by,logged_at)
    VALUES(registrar_log_seq.NEXTVAL,p_action,p_student_id,p_course_id,SUBSTR(p_details,1,400),USER,SYSDATE);
  END;

  -- Public: course-ID enrollment; applies all eligibility rules and updates session counters.
  PROCEDURE enroll_student(p_student_id IN NUMBER,p_course_id IN NUMBER,p_message OUT VARCHAR2) IS
    v_reason VARCHAR2(100); v_code courses.course_code%TYPE; v_semester VARCHAR2(100);
  BEGIN
    v_reason:=can_enroll(p_student_id,p_course_id);
    IF v_reason='OK' THEN
      SELECT course_code INTO v_code FROM courses WHERE course_id=p_course_id;
      INSERT INTO enrollments(enrollment_id,student_id,course_id,enrollment_date,status,score,grade)
      VALUES(enrollment_seq.NEXTVAL,p_student_id,p_course_id,SYSDATE,reg_constants_pkg.c_enrollment_active,NULL,NULL);
      log_action(reg_constants_pkg.c_log_enroll,p_student_id,p_course_id,'Enrollment created');
      g_enrolled:=g_enrolled+1;
      p_message:='Enrolled: '||reg_util_pkg.student_name(p_student_id)||' in '||v_code||' ('||g_semester||')';
    ELSE
      log_action(reg_constants_pkg.c_log_enroll_rejected,p_student_id,p_course_id,v_reason);
      g_rejected:=g_rejected+1; p_message:='Rejected: '||v_reason;
    END IF;
  EXCEPTION WHEN OTHERS THEN p_message:='Rejected: '||SQLERRM; RAISE;
  END;

  -- Public: resolves course code, then delegates all enrollment logic to ID overload.
  PROCEDURE enroll_student(p_student_id IN NUMBER,p_course_code IN VARCHAR2,p_message OUT VARCHAR2) IS v_id NUMBER;
  BEGIN
    BEGIN SELECT course_id INTO v_id FROM courses WHERE UPPER(course_code)=UPPER(TRIM(p_course_code));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      log_action(reg_constants_pkg.c_log_enroll_rejected,p_student_id,NULL,'COURSE NOT FOUND: '||p_course_code);
      g_rejected:=g_rejected+1; p_message:='Rejected: COURSE NOT FOUND'; RETURN;
    END;
    enroll_student(p_student_id,v_id,p_message);
  END;

  -- Public: validates, rounds, grades and saves score (R5-R6, R8-R9).
  PROCEDURE record_score(p_enrollment_id IN NUMBER,p_score IN NUMBER,p_message OUT VARCHAR2) IS
    v_student NUMBER; v_course NUMBER; v_rounded NUMBER; v_grade VARCHAR2(1); v_old NUMBER;
  BEGIN
    BEGIN SELECT student_id,course_id,score INTO v_student,v_course,v_old FROM enrollments WHERE enrollment_id=p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      log_action(reg_constants_pkg.c_log_score_rejected,NULL,NULL,'Enrollment not found: '||p_enrollment_id);
      g_scores_rejected:=g_scores_rejected+1; p_message:='Rejected: enrollment not found'; RETURN;
    END;
    IF p_score<reg_constants_pkg.c_score_min OR p_score>reg_constants_pkg.c_score_max OR p_score IS NULL THEN
      log_action(reg_constants_pkg.c_log_score_rejected,v_student,v_course,'Invalid score: '||p_score);
      g_scores_rejected:=g_scores_rejected+1; p_message:='Rejected: score must be between 0 and 100'; RETURN;
    END IF;
    v_rounded:=reg_util_pkg.round_score(p_score); v_grade:=reg_util_pkg.letter_grade(v_rounded);
    UPDATE enrollments SET score=v_rounded,grade=v_grade WHERE enrollment_id=p_enrollment_id;
    log_action(reg_constants_pkg.c_log_score,v_student,v_course,'Old score: '||NVL(TO_CHAR(v_old),'NULL')||'; New score: '||v_rounded);
    g_scores_saved:=g_scores_saved+1; p_message:='Score saved: '||TO_CHAR(v_rounded)||' ('||v_grade||')';
  END;

  -- Public: updates GPA only when at least one graded enrollment exists (R7-R9).
  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,p_old_gpa OUT NUMBER,p_new_gpa OUT NUMBER) IS v_avg NUMBER;
  BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id=p_student_id;
    p_new_gpa:=p_old_gpa;
    SELECT AVG(score) INTO v_avg FROM enrollments WHERE student_id=p_student_id AND score IS NOT NULL;
    IF v_avg IS NOT NULL THEN
      p_new_gpa:=ROUND(LEAST(reg_constants_pkg.c_gpa_max,v_avg/reg_constants_pkg.c_gpa_divisor),2);
      IF NVL(p_new_gpa,-1)<>NVL(p_old_gpa,-1) THEN
        UPDATE students SET gpa=p_new_gpa WHERE student_id=p_student_id;
        log_action(reg_constants_pkg.c_log_gpa_update,p_student_id,NULL,'Old GPA: '||p_old_gpa||'; New GPA: '||p_new_gpa);
        g_gpas_updated:=g_gpas_updated+1;
      END IF;
    END IF;
  EXCEPTION WHEN NO_DATA_FOUND THEN p_old_gpa:=NULL; p_new_gpa:=NULL;
  END;

  -- Public: prints session-only counters; no database writes.
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Session started: '||TO_CHAR(g_started,'YYYY-MM-DD HH24:MI:SS TZH:TZM'));
    DBMS_OUTPUT.PUT_LINE('Enrolled: '||g_enrolled||', Rejected: '||g_rejected||', Scores saved: '||g_scores_saved||
      ', Scores rejected: '||g_scores_rejected||', GPAs updated: '||g_gpas_updated);
  END;
  -- Public: resets only in-memory package counters.
  PROCEDURE reset_session IS
  BEGIN g_enrolled:=0; g_rejected:=0; g_scores_saved:=0; g_scores_rejected:=0; g_gpas_updated:=0; END;

BEGIN
  g_started:=SYSTIMESTAMP;
  -- Assumption to verify against the lab schema: COURSES has a SEMESTER column.
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for '||NVL(g_semester,'current semester'));
END registrar_pkg;
/
