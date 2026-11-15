-- ============================================================================
-- SCRIPT  : 02_functions.sql
-- Purpose : PHASE 1 - Helper functions
-- Author  : Hirwa Joshua | ID: 28324
-- Depends : 01_setup_and_baseline.sql
-- Contains: fn_letter_grade, fn_student_name, fn_seats_left, fn_gpa, fn_can_enroll
-- ============================================================================

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numeric score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name given their student_id
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (Full Name or 'Unknown student')
-- Rules   : R1
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
      FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Returns the number of remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (available seats, or NULL if course not found)
-- Rules   : R4
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER IS
    v_max NUMBER;
    v_cnt NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_cnt FROM enrollments
     WHERE course_id = p_course_id AND status = 'Active';
    RETURN v_max - v_cnt;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_gpa
-- Purpose : Computes a student's GPA based on their scores
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER (GPA, or NULL if no enrollments found)
-- Rules   : R5
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE FUNCTION fn_gpa (p_student_id IN NUMBER) RETURN NUMBER IS
    v_gpa NUMBER;
BEGIN
    SELECT ROUND(SUM((CASE 
    WHEN e.score >= 90 THEN 4.0
    WHEN e.score >= 80 THEN 3.0
    WHEN e.score >= 70 THEN 2.0
    WHEN e.score >= 60 THEN 1.0
    ELSE 0.0 END) * c.credits)
    / NULLIF(SUM(c.credits),0), 2)
    INTO v_gpa
    FROM enrollments e JOIN courses c ON c.course_id = e.course_id
    WHERE e.student_id = p_student_id AND e.score IS NOT NULL;
    RETURN v_gpa;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Validates if a student meets all eligibility rules to enroll
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 ('OK' or specific rejection reason)
-- Rules   : R1, R2, R3, R4, R5
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER, p_course_id IN NUMBER
) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_cnt    NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
          FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;
    BEGIN
        SELECT 1 INTO v_cnt FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    IF v_status <> 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM enrollments
     WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    IF fn_seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF NVL(v_gpa,0) < 2.0 THEN RETURN 'GPA TOO LOW'; END IF;

    RETURN 'OK';
END;
/

-- Proof: functions inside SQL--

SELECT c.course_code,
       fn_seats_left(c.course_id)                AS seats_left,
       s.student_id,
       fn_student_name(s.student_id)             AS student_name,
       fn_gpa(s.student_id)                      AS gpa,
       fn_can_enroll(s.student_id, c.course_id)  AS can_enroll,
       fn_letter_grade(87.3)                     AS sample_grade
FROM   courses c, students s
WHERE  ROWNUM <= 10;
