-- =========================================================================
-- PACKAGE: registrar_pkg
-- Purpose: Core transactional engine for enrollments, scores, GPAs, and
--          session state tracking (Rules R1-R9)
-- Public : enroll_student (x2), record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- Author : Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

CREATE OR REPLACE PACKAGE registrar_pkg IS
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id   IN NUMBER,   p_message OUT VARCHAR2);
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
PROCEDURE record_score  (p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2);
PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
PROCEDURE print_session_summary;
PROCEDURE reset_session;
END registrar_pkg;
/
CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

-- Private Session State Variables
g_session_start TIMESTAMP;
g_current_semester   courses.semester%TYPE;
g_cnt_enrolled       NUMBER := 0;
g_cnt_enr_rejected   NUMBER := 0;
g_cnt_scores_saved   NUMBER := 0;
g_cnt_scr_rejected   NUMBER := 0;
g_cnt_gpa_updated    NUMBER := 0;

-- Private Helper: Writes audit record to REGISTRAR_LOG (Rule R8)
PROCEDURE log_action(p_action IN VARCHAR2,p_student_id IN NUMBER,p_course_id  IN NUMBER DEFAULT NULL,p_details    IN VARCHAR2 DEFAULT NULL) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details)VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END log_action;

-- Private Helper: Validates eligibility rules R1-R4 in strict order
FUNCTION can_enroll(p_student_id IN NUMBER,p_course_id  IN NUMBER) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_course_code courses.course_code%TYPE;
v_exists NUMBER;
v_seats  NUMBER;
BEGIN
-- 1. STUDENT NOT FOUND & R1: STUDENT NOT ACTIVE
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;
IF v_status <> reg_constants_pkg.c_status_active THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;

-- 2. COURSE NOT FOUND
BEGIN
SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'COURSE NOT FOUND';
END;

-- 3. R2: ALREADY ENROLLED
SELECT COUNT(*) INTO v_exists
FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
IF v_exists > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;
-- 4. R3: COURSE FULL
v_seats := reg_util_pkg.seats_left(p_course_id);
IF v_seats <= 0 THEN
RETURN 'COURSE FULL';
END IF;
-- 5. R4: GPA TOO LOW for 500-level courses
IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+5[0-9]{2}$') THEN
IF NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
RETURN 'GPA TOO LOW';
END IF;
END IF;
RETURN 'OK';
END can_enroll;
-- Purpose: Version 1 - Enrolls student by course_id (Rules R1-R4, R8, R9)
PROCEDURE enroll_student(p_student_id IN  NUMBER,p_course_id  IN  NUMBER,p_message    OUT VARCHAR2) IS
v_reason VARCHAR2(100);
v_course_code courses.course_code%TYPE;
v_semester courses.semester%TYPE;
BEGIN
v_reason := can_enroll(p_student_id, p_course_id);
IF v_reason = 'OK' THEN
SELECT course_code, semester INTO v_course_code, v_semester FROM courses WHERE course_id = p_course_id;
INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active);
log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, 'Enrolled in ' || v_course_code);
g_cnt_enrolled := g_cnt_enrolled + 1;
p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||' in ' || v_course_code || ' (' || NVL(v_semester, g_current_semester) || ')';
ELSE
log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_reason);
g_cnt_enr_rejected := g_cnt_enr_rejected + 1;
p_message := 'Rejected: ' || v_reason;
END IF;
END enroll_student;
-- Purpose: Version 2 - Resolves course_code and delegates to ID version
PROCEDURE enroll_student(p_student_id  IN NUMBER,p_course_code IN VARCHAR2,p_message OUT VARCHAR2) IS
v_course_id courses.course_id%TYPE;
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
enroll_student(p_student_id, v_course_id, p_message);
EXCEPTION
WHEN NO_DATA_FOUND THEN
log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL, 'COURSE NOT FOUND (' || p_course_code || ')');
g_cnt_enr_rejected := g_cnt_enr_rejected + 1;
p_message := 'Rejected: COURSE NOT FOUND';
END enroll_student;
-- Purpose: Validates, rounds, saves score and letter grade (Rules R5, R6, R8, R9)
PROCEDURE record_score(p_enrollment_id IN  NUMBER,p_score IN NUMBER,p_message OUT VARCHAR2 ) IS
v_student_id enrollments.student_id%TYPE;
v_course_id  enrollments.course_id%TYPE;
v_old_score  enrollments.score%TYPE;
v_new_score  NUMBER;
v_grade VARCHAR2(2);
BEGIN
-- Fetch existing enrollment info first
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL, 'Enrollment ID ' || p_enrollment_id || ' not found');
g_cnt_scr_rejected := g_cnt_scr_rejected + 1;
p_message := 'Rejected, enrollment not found';
RETURN;
END;

-- Validate score range [0, 100]
IF p_score IS NULL OR p_score < reg_constants_pkg.c_score_min OR p_score > reg_constants_pkg.c_score_max THEN
log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id, 'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL'));
g_cnt_scr_rejected := g_cnt_scr_rejected + 1;
p_message := 'Rejected, score unchanged';
RETURN;
END IF;
v_new_score:= reg_util_pkg.round_score(p_score);
v_grade:= reg_util_pkg.letter_grade(v_new_score);
UPDATE enrollments SET score = v_new_score,grade = v_grade WHERE enrollment_id = p_enrollment_id;
log_action(reg_constants_pkg.c_act_score,v_student_id,v_course_id,'Score changed from ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' to ' || v_new_score || ' (' || v_grade || ')');
g_cnt_scores_saved := g_cnt_scores_saved + 1;
p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
END record_score;

-- Purpose: Recalculates student GPA from graded enrollments (Rules R7, R8, R9)
PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,p_old_gpa OUT NUMBER,p_new_gpa OUT NUMBER) IS
v_old_gpa students.gpa%TYPE;
v_new_gpa students.gpa%TYPE;
v_avg_score NUMBER;
v_graded_cnt NUMBER;
BEGIN
SELECT gpa INTO v_old_gpa FROM students WHERE student_id = p_student_id;
SELECT COUNT(score), AVG(score) INTO v_graded_cnt, v_avg_score FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
IF v_graded_cnt = 0 THEN
p_old_gpa:= v_old_gpa;
p_new_gpa := v_old_gpa;
RETURN;
END IF;
v_new_gpa := ROUND(LEAST(v_avg_score / reg_constants_pkg.c_gpa_divisor, reg_constants_pkg.c_gpa_max), 2);
IF NVL(v_old_gpa, -1) <> v_new_gpa THEN
UPDATE students SET gpa = v_new_gpa WHERE student_id = p_student_id;
log_action(reg_constants_pkg.c_act_gpa_update,p_student_id,NULL,'GPA updated from ' || TO_CHAR(v_old_gpa, '0.00') || ' to ' || TO_CHAR(v_new_gpa, '0.00'));
g_cnt_gpa_updated := g_cnt_gpa_updated + 1;
END IF;
p_old_gpa := v_old_gpa;
p_new_gpa := v_new_gpa;
END recalculate_gpa;
-- Purpose: Displays current session activity counters and start timestamp
PROCEDURE print_session_summary IS
BEGIN
DBMS_OUTPUT.PUT_LINE('--- Session Summary (Started: ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS') || ') ---');
DBMS_OUTPUT.PUT_LINE('Enrolled : ' || g_cnt_enrolled);
DBMS_OUTPUT.PUT_LINE('Rejected : ' || g_cnt_enr_rejected);
DBMS_OUTPUT.PUT_LINE('Scores saved: ' || g_cnt_scores_saved);
DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || g_cnt_scr_rejected);
DBMS_OUTPUT.PUT_LINE('GPA updates: ' || g_cnt_gpa_updated);
END print_session_summary;
-- Purpose: Resets all session counters back to zero
PROCEDURE reset_session IS
BEGIN
g_cnt_enrolled:= 0;
g_cnt_enr_rejected:= 0;
g_cnt_scores_saved:= 0;
g_cnt_scr_rejected:= 0;
g_cnt_gpa_updated:= 0;
END reset_session;

BEGIN
    -- Initialization section: executes once per database session when package is first referenced
g_session_start := SYSTIMESTAMP;
SELECT MAX(semester) INTO g_current_semester FROM courses;
DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(g_current_semester, 'Unknown Semester'));
END registrar_pkg;
/