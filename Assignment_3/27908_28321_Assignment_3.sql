-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing
-- Names: SINGIZWA Benitha 27908 & SEBATWARE Bonny 28321

-- Section A: Recap of Previous Chapters
-- ==================================================================================
-- TASK A1: SQL - Graded Student Performance
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- ===================================================================================
-- Aggregate only graded enrollments, then filter averages with HAVING.
-- RANK assigns equal ranks to students with equal average scores.

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS average_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank, full_name;

-- ===================================================================================
-- TASK A2: PL/SQL Fundamentals - Course Fill Rates (no cursors)
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- ===================================================================================
-- This deliberately uses SELECT INTO once per course as required.
DECLARE
  v_course_code courses.course_code%TYPE;
  v_credits courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_fill_rate NUMBER;
  v_label VARCHAR2(30);
  v_low NUMBER := 0;
  v_moderate NUMBER := 0;
  v_high NUMBER := 0;
BEGIN
  FOR i IN 101..115 LOOP
    SELECT course_code, credits, max_students
      INTO v_course_code, v_credits, v_max_students
      FROM courses WHERE course_id = i;

    SELECT COUNT(*) INTO v_enrolled
      FROM enrollments WHERE course_id = i;

    v_fill_rate := CASE WHEN NVL(v_max_students,0) = 0 THEN 0
                        ELSE ROUND(v_enrolled / v_max_students * 100, 1) END;
    v_label := CASE WHEN v_fill_rate < 20 THEN 'Low Demand'
                    WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                    ELSE 'High Demand' END;
    IF v_label = 'Low Demand' THEN v_low := v_low + 1;
    ELSIF v_label = 'Moderate Demand' THEN v_moderate := v_moderate + 1;
    ELSE v_high := v_high + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
      ' | Enrolled: ' || v_enrolled || ' | Fill rate: ' ||
      TO_CHAR(v_fill_rate, 'FM990.0') || '% | ' || v_label);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high);
END;
/

