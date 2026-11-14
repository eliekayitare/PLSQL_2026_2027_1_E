-- ============================================================================
-- R6: Convert Numeric Score to Letter Grade
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL 
    THEN RETURN NULL;
    ELSIF p_score >= 90.0 THEN RETURN 'A';
    ELSIF p_score >= 80.0 THEN RETURN 'B';
    ELSIF p_score >= 70.0 THEN RETURN 'C';
    ELSIF p_score >= 60.0 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END fn_letter_grade;
/

-- ============================================================================
-- Concatenate Student Name safely with Exception Handling
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN NUMBER
) RETURN VARCHAR2 IS
    v_full_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name 
    INTO v_full_name 
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_full_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'UNKNOWN STUDENT (' || p_student_id || ')';
END fn_student_name;
/

-- ============================================================================
-- R3: Calculate Seats Left in a Specific Course
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN VARCHAR2
) RETURN NUMBER IS
    v_max_capacity NUMBER;
    v_current_count NUMBER;
BEGIN
    SELECT max_students INTO v_max_capacity 
    FROM courses 
    WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_current_count 
    FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Enrolled';
    
    RETURN (v_max_capacity - v_current_count);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 0; -- Course does not exist or has zero capacity
END fn_seats_left;
/

-- ============================================================================
-- R7: Calculate a Student's Average Score Across Graded Courses
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
) RETURN NUMBER IS
    v_avg_score NUMBER;
BEGIN
    SELECT AVG(score) INTO v_avg_score 
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN NVL(v_avg_score, 0);
END fn_student_average;
/

-- ============================================================================
-- R1, R2, R4: Central Enrollment Eligibility Validation Gatekeeper
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN VARCHAR2
) RETURN VARCHAR2 IS
    v_status       VARCHAR2(20);
    v_gpa          NUMBER;
    v_count        NUMBER;
    v_course_level NUMBER;
BEGIN
    -- Gate 1: Check if Student Exists and Verify Status (R1)
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa 
        FROM students 
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'REJECTED: STUDENT NOT FOUND';
    END;

    IF v_status != 'Active' THEN
        RETURN 'REJECTED: STUDENT STATUS IS NOT ACTIVE';
    END IF;

    -- Gate 2: Verify if the Course Actually Exists
    BEGIN
        SELECT 1 INTO v_count FROM courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'REJECTED: COURSE NOT FOUND';
    END;

    -- Gate 3: Enforce Duplicate Prevention Check (R2)
    SELECT COUNT(*) INTO v_count 
    FROM enrollments 
    WHERE student_id = p_student_id AND course_id = p_course_id AND status = 'Enrolled';
    
    IF v_count > 0 THEN
        RETURN 'REJECTED: DUPLICATE ENROLLMENT';
    END IF;

    -- Gate 4: Evaluate Capacity Restrictions (R3)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'REJECTED: COURSE IS FULL';
    END IF;

    -- Gate 5: Grade-level Restrictions (R4: 500-level requirements)
    -- Extracts numeric sequence following department characters (e.g., 'CS501' -> 501)
    v_course_level := TO_NUMBER(REGEXP_SUBSTR(p_course_id, '\d+'));
    IF v_course_level >= 500 AND v_gpa < 3.0 THEN
        RETURN 'REJECTED: MINIMUM GPA OF 3.0 REQUIRED FOR 500-LEVEL COURSES';
    END IF;

    -- Passed all validation cascades smoothly
    RETURN 'OK';
END fn_can_enroll;
/



-- ============================================================================
-- INTEGRATION PROOF: MULTI-FUNCTION EVALUATION QUERY
-- ============================================================================

SELECT 
    -- 1. Evaluates fn_student_name safely with raw numeric IDs
    s.student_id,
    fn_student_name(s.student_id) AS validated_student_name,
    
    -- 2. Evaluates fn_student_average calculating math averages on existing scores
    fn_student_average(s.student_id) AS numeric_gpa_average,
    
    -- 3. Evaluates fn_letter_grade by converting the computed average to a static letter
    fn_letter_grade(fn_student_average(s.student_id)) AS equivalent_letter_grade,
    
    -- 4. Evaluates fn_seats_left tracking live room allocations
    c.course_id,
    fn_seats_left(c.course_id) AS remaining_classroom_seats,
    
    -- 5. Evaluates fn_can_enroll waterfall matrix using cross-referenced criteria
    fn_can_enroll(s.student_id, c.course_id) AS system_enrollment_clearance

FROM students s
CROSS JOIN courses c
WHERE ROWNUM <= 10  -- Limits rows to prevent excessively large matrices in high-density environments
ORDER BY s.student_id, c.course_id;
