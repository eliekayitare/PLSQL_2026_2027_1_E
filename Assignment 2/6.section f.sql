-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_emp  employees%ROWTYPE;
    v_years_service    NUMBER;
    v_service_status   VARCHAR2(20);
    v_pay_grade   NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed_salary  NUMBER;
    v_colleagues  NUMBER := 0;
    v_highest_salary   NUMBER := 0;
    v_earning_more  NUMBER := 0;

    CURSOR c_dept_emp IS
SELECT * FROM employees
WHERE department = (SELECT department FROM employees WHERE employee_id = 5);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN v_service_status := 'Confirmed';
    ELSE v_service_status := 'Senior Staff';
    END IF;

     CASE
        WHEN v_emp.salary < 50000 THEN v_pay_grade := 1;
        WHEN v_emp.salary < 70000 THEN v_pay_grade := 2;
        WHEN v_emp.salary < 90000 THEN v_pay_grade := 3;
        WHEN v_emp.salary < 110000 THEN v_pay_grade := 4;
        ELSE v_pay_grade := 5;
    END CASE;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    FOR v_col IN c_dept_emp LOOP
        IF v_col.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF v_col.salary > v_emp.salary THEN v_earning_more := v_earning_more + 1; END IF;
        END IF;
        IF v_col.salary > v_highest_salary THEN v_highest_salary := v_col.salary; END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || ROUND(v_years_service, 1));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/