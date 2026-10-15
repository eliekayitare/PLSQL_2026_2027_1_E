Section A: Recap of Previous Chapters 




A1: 

-- ===========================================
-- TASK A1: Student Performance Ranking
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

WITH student_performance AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS full_name,
        COUNT(e.score) AS graded_courses,
        ROUND(AVG(e.score), 1) AS average_score,
        MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name
)
SELECT
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM student_performance
WHERE average_score >= 85
ORDER BY student_rank;



A2:

-- ===========================================
-- TASK A2: Course Demand Analysis
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course_id       COURSES.course_id%TYPE;
    v_course_code     COURSES.course_code%TYPE;
    v_credits         COURSES.credits%TYPE;
    v_max_students    COURSES.max_students%TYPE;
    v_enrolled_count  NUMBER;
    v_fill_rate       NUMBER(5,1);
    v_demand_label    VARCHAR2(20);

    v_low_count       NUMBER := 0;
    v_moderate_count  NUMBER := 0;
    v_high_count      NUMBER := 0;

BEGIN
    FOR v_course_id IN 101..115 LOOP

        SELECT
            c.course_code,
            c.credits,
            c.max_students,
            (SELECT COUNT(*)
             FROM enrollments e
             WHERE e.course_id = c.course_id)
        INTO
            v_course_code,
            v_credits,
            v_max_students,
            v_enrolled_count
        FROM courses c
        WHERE c.course_id = v_course_id;

        v_fill_rate := ROUND(
            (v_enrolled_count / v_max_students) * 100,
            1
        );

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand_label := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand_label := 'Moderate Demand';
            ELSE
                v_demand_label := 'High Demand';
        END CASE;

        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled_count ||
            ' | Fill Rate: ' ||
            TO_CHAR(v_fill_rate, '990.0') || '%' ||
            ' | Demand: ' || v_demand_label
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== COURSE DEMAND SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
    DBMS_OUTPUT.PUT_LINE(
        'Total Courses: ' ||
        (v_low_count + v_moderate_count + v_high_count)
    );

END;
/



Section B: Implicit Cursors




B1:

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/



B2:

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_student_id ENROLLMENTS.student_id%TYPE;
    v_course_id  ENROLLMENTS.course_id%TYPE;
BEGIN
    -- Test 1: Student 1050, Course 999
    v_student_id := 1050;
    v_course_id  := 999;

    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;

    
    v_student_id := 1050;
    v_course_id  := 105;

    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' || v_student_id ||
            ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/







