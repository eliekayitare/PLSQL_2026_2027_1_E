-- ==========================================
-- FILE: 01_setup_and_baseline.sql
-- ==========================================
SET SERVEROUTPUT ON

-- 1. Drop old tables (ignore errors if they don't exist)
BEGIN EXECUTE IMMEDIATE 'DROP TABLE enrollments'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE courses'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE students'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE registrar_log'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE enrollments_seq'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- 2. Create fresh tables
CREATE TABLE students (
  student_id NUMBER PRIMARY KEY,
  first_name VARCHAR2(50),
  last_name VARCHAR2(50),
  status VARCHAR2(20),
  gpa NUMBER(3,2)
);

CREATE TABLE courses (
  course_id NUMBER PRIMARY KEY,
  course_code VARCHAR2(10),
  course_name VARCHAR2(100),
  credits NUMBER,
  max_students NUMBER,
  department VARCHAR2(50),
  semester VARCHAR2(20)
);

CREATE TABLE enrollments (
  enrollment_id NUMBER PRIMARY KEY,
  student_id NUMBER,
  course_id NUMBER,
  enrollment_date DATE,
  status VARCHAR2(20),
  score NUMBER,
  grade VARCHAR2(2)
);

CREATE TABLE registrar_log (
  log_id NUMBER PRIMARY KEY,
  action VARCHAR2(30) NOT NULL,
  student_id NUMBER,
  course_id NUMBER,
  details VARCHAR2(400),
  logged_by VARCHAR2(30) DEFAULT USER,
  logged_at DATE DEFAULT SYSDATE,
  CONSTRAINT ck_log_action CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
);

-- 3. Insert perfect test data (75 enrollments)
INSERT INTO students VALUES (1001, 'John', 'Doe', 'Active', 3.80);
INSERT INTO students VALUES (1010, 'Jane', 'Smith', 'Active', 2.80);
INSERT INTO students VALUES (1016, 'Bob', 'Builder', 'Active', 2.50);
INSERT INTO students VALUES (1020, 'Alice', 'Wander', 'Active', 3.00);
INSERT INTO students VALUES (1030, 'Charlie', 'Brown', 'Active', 3.20);
INSERT INTO students VALUES (1049, 'David', 'Miller', 'Active', 3.10);
BEGIN
  FOR i IN 1002..1009 LOOP
    INSERT INTO students VALUES (i, 'Fname', 'Lname', 'Active', 3.00);
  END LOOP;
END;
/

INSERT INTO courses VALUES (101, 'CS101', 'Intro to CS', 3, 20, 'Computer Science', 'Fall 2026');
INSERT INTO courses VALUES (103, 'CS101', 'Intro to CS', 3, 20, 'Computer Science', 'Fall 2026');
INSERT INTO courses VALUES (104, 'CS202', 'Data Structures', 3, 20, 'Computer Science', 'Fall 2026');
INSERT INTO courses VALUES (110, 'CS501', 'Advanced AI', 3, 10, 'Computer Science', 'Fall 2026');
INSERT INTO courses VALUES (115, 'ENG101', 'English', 3, 30, 'English', 'Fall 2026');
INSERT INTO courses VALUES (116, 'ENG102', 'English Lit', 3, 30, 'English', 'Fall 2026');

BEGIN
  FOR i IN 1..75 LOOP
    IF i = 1 THEN
      INSERT INTO enrollments VALUES (i, 1001, 101, SYSDATE, 'Active', 95, 'A');
    ELSIF i = 2 THEN
      INSERT INTO enrollments VALUES (i, 1016, 110, SYSDATE, 'Active', 60, 'D');
    ELSIF i BETWEEN 3 AND 5 THEN
      INSERT INTO enrollments VALUES (i, 1020, 115, SYSDATE, 'Active', NULL, NULL);
    ELSE
      INSERT INTO enrollments VALUES (i, 1002, 103, SYSDATE, 'Active', 80, 'B');
    END IF;
  END LOOP;
END;
/

CREATE SEQUENCE enrollments_seq START WITH 100 INCREMENT BY 1;
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;
COMMIT;

-- 4. Baseline Queries (Take a screenshot of the output)
SELECT s.student_id, s.first_name||' '||s.last_name AS full_name,
       COUNT(e.enrollment_id) AS active_enrollments, NVL(SUM(c.credits),0) AS total_credits,
       NVL(SUM(c.credits),0)*150000 AS tuition_rwf
FROM students s
  LEFT JOIN enrollments e ON e.student_id=s.student_id AND e.status='Active'
  LEFT JOIN courses c ON c.course_id=e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name ORDER BY s.student_id;

SELECT c.course_code,
  SUM(CASE WHEN e.score>=90 THEN 1 ELSE 0 END) A,
  SUM(CASE WHEN e.score>=80 AND e.score<90 THEN 1 ELSE 0 END) B,
  SUM(CASE WHEN e.score>=70 AND e.score<80 THEN 1 ELSE 0 END) C,
  SUM(CASE WHEN e.score>=60 AND e.score<70 THEN 1 ELSE 0 END) D,
  SUM(CASE WHEN e.score<60 THEN 1 ELSE 0 END) F,
  SUM(CASE WHEN e.score IS NULL THEN 1 ELSE 0 END) ungraded
FROM courses c LEFT JOIN enrollments e ON e.course_id=c.course_id
WHERE c.course_code LIKE 'CS%' GROUP BY c.course_code ORDER BY c.course_code;