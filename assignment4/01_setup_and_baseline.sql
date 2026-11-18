-- Student: GATETE jimmy | ID: 29658
-- 3. Determine if a student can enroll (Rules R1-R4)
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
) RETURN VARCHAR2
IS
    v_student_exists NUMBER;
    v_course_exists  NUMBER;
    v_status         STUDENTS.status%TYPE;
    v_max_cap        COURSES.max_students%TYPE;  -- <-- Updated to match your schema column name
    v_current_enroll NUMBER;
    v_already_enrolled NUMBER;
BEGIN
    -- Verify student existence and status
    BEGIN
        SELECT status INTO v_status
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Student does not exist.';
    END;

    IF UPPER(v_status) <> 'ACTIVE' THEN
        RETURN 'Student is not active.';
    END IF;

    -- Verify course existence and capacity
    BEGIN
        SELECT max_students INTO v_max_cap       -- <-- Updated here as well
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Course does not exist.';
    END;

    -- Check duplicate enrollment
    SELECT COUNT(*) INTO v_already_enrolled
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id = p_course_id
       AND UPPER(status) IN ('ACTIVE', 'COMPLETED');

    IF v_already_enrolled > 0 THEN
        RETURN 'Student is already enrolled or completed this course.';
    END IF;

    -- Check course capacity limit
    SELECT COUNT(*) INTO v_current_enroll
      FROM enrollments
     WHERE course_id = p_course_id
       AND UPPER(status) = 'ACTIVE';

    IF v_current_enroll >= v_max_cap THEN
        RETURN 'Course has reached maximum capacity.';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/