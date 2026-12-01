-- AUCA INSY 8311 | Assignment 5 | Phase 0
-- Mugabe Alexis | 20251SEN154 | XEPDB1
SET SERVEROUTPUT ON
SET DEFINE OFF

DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM user_tables WHERE table_name='REGISTRAR_LOG';
  IF n=0 THEN
    EXECUTE IMMEDIATE q'[CREATE TABLE registrar_log (
      log_id NUMBER PRIMARY KEY,
      action VARCHAR2(30) NOT NULL,
      student_id NUMBER, course_id NUMBER, details VARCHAR2(400),
      logged_by VARCHAR2(30) DEFAULT USER,
      logged_at DATE DEFAULT SYSDATE,
      CONSTRAINT registrar_log_action_ck CHECK
      (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')))]';
  END IF;
  SELECT COUNT(*) INTO n FROM user_sequences WHERE sequence_name='REGISTRAR_LOG_SEQ';
  IF n=0 THEN EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE'; END IF;
END;
/

PROMPT === TUITION BASELINE: STUDENTS 1001-1010 ===
SELECT s.student_id, s.first_name||' '||s.last_name full_name,
       COUNT(e.enrollment_id) active_enrollments,
       NVL(SUM(c.credits),0) total_credits,
       NVL(SUM(c.credits),0)*150000 tuition_rwf
FROM students s
LEFT JOIN enrollments e ON e.student_id=s.student_id AND e.status='Active'
LEFT JOIN courses c ON c.course_id=e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id,s.first_name,s.last_name ORDER BY s.student_id;

PROMPT === COMPUTER SCIENCE GRADE DISTRIBUTION ===
SELECT c.course_code,
 SUM(CASE WHEN e.score>=90 THEN 1 ELSE 0 END) A_count,
 SUM(CASE WHEN e.score>=80 AND e.score<90 THEN 1 ELSE 0 END) B_count,
 SUM(CASE WHEN e.score>=70 AND e.score<80 THEN 1 ELSE 0 END) C_count,
 SUM(CASE WHEN e.score>=60 AND e.score<70 THEN 1 ELSE 0 END) D_count,
 SUM(CASE WHEN e.score<60 THEN 1 ELSE 0 END) F_count,
 SUM(CASE WHEN e.score IS NULL THEN 1 ELSE 0 END) ungraded
FROM courses c LEFT JOIN enrollments e ON e.course_id=c.course_id AND e.status='Active'
WHERE UPPER(c.department)='COMPUTER SCIENCE'
GROUP BY c.course_id,c.course_code ORDER BY c.course_code;

PROMPT === CURRENT STANDALONE FUNCTIONS AND PROCEDURES ===
SELECT object_name,object_type,status FROM user_objects
WHERE object_type IN ('FUNCTION','PROCEDURE') ORDER BY object_type,object_name;
