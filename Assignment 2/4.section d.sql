-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_score  enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM enrollments WHERE enrollment_id = 5;

    CASE
    WHEN v_score IS NULL THEN v_computed_grade := 'Not yet graded';
    WHEN v_score >= 90 THEN v_computed_grade := 'A';
    WHEN v_score >= 80 THEN v_computed_grade := 'B';
    WHEN v_score >= 70 THEN v_computed_grade := 'C';
    WHEN v_score >= 60 THEN v_computed_grade := 'D';
    ELSE v_computed_grade := 'F';
    END CASE;

    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_dept  departments%ROWTYPE;
    v_building_code  VARCHAR2(50);
    v_budget_status  VARCHAR2(30);
BEGIN
    SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

    CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics' THEN v_building_code := 'BLD-MT | Science Wing';
    WHEN 'Business'  THEN v_building_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'  THEN v_building_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology' THEN v_building_code := 'BLD-PS | Humanities Wing';
    ELSE v_building_code := 'BLD-GN | General Wing';
    END CASE;

    v_budget_status := CASE
    WHEN v_dept.budget > 600000 THEN 'Well Funded'
    WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
    ELSE 'Underfunded'
     END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: ' || v_dept.budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_emp  employees%ROWTYPE;
    v_rank_num    NUMBER;
    v_rank_title  VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

    CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
    v_rank_num := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
    v_rank_num := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
    v_rank_num := 3; v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
    v_rank_num := 4; v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
    v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
    v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/