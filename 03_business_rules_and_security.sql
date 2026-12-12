SET DEFINE OFF;
SET SERVEROUTPUT ON;

-- 1. CREATE BUSINESS RULES TABLE, Drop table if exists,Ignore error if missing
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE business_rules PURGE'; 
EXCEPTION WHEN OTHERS THEN NULL;                         
END;
/
-- Table for system rules,Rule name, Rule number,Rule details,Last update date
CREATE TABLE business_rules (                            
    rule_key    VARCHAR2(50)  PRIMARY KEY,               
    rule_value  NUMBER(10, 2) NOT NULL,                 
    description VARCHAR2(200),                           
    updated_at  DATE DEFAULT SYSDATE NOT NULL            
);
-- Insert 4 starting rules
INSERT INTO business_rules (rule_key, rule_value, description) VALUES ('LOW_STOCK_THRESHOLD', 10, 'Trigger low-stock alert when stock_qty reaches or drops below this level');
INSERT INTO business_rules (rule_key, rule_value, description) VALUES ('MAX_DISCOUNT_PCT', 25, 'Maximum allowed promotional discount percentage');
INSERT INTO business_rules (rule_key, rule_value, description) VALUES ('CAMPUS_TAX_RATE', 0.18, 'Applicable campus sales tax rate (18%)');
INSERT INTO business_rules (rule_key, rule_value, description) VALUES ('MAX_ORDER_QTY', 20, 'Maximum copies per title in a single student order');

-- 2. SEED ROLES & PERMISSIONS (Simple MERGE)
MERGE INTO roles r USING (SELECT 'ADMIN' AS role_name FROM DUAL UNION ALL SELECT 'MANAGER' FROM DUAL UNION ALL SELECT 'CLIENT' FROM DUAL) s
ON (r.role_name = s.role_name) WHEN NOT MATCHED THEN INSERT (role_name) VALUES (s.role_name); -- Add roles if missing

MERGE INTO role_permissions rp USING (
    SELECT r.role_id, p.act FROM roles r JOIN (
        SELECT 'ADMIN' AS rl, 'MANAGE_RULES' AS act FROM DUAL UNION ALL SELECT 'ADMIN', 'UPDATE_PRICES' FROM DUAL UNION ALL
        SELECT 'ADMIN', 'RESTOCK_BOOKS' FROM DUAL UNION ALL SELECT 'ADMIN', 'PLACE_ORDER' FROM DUAL UNION ALL
        SELECT 'MANAGER', 'UPDATE_PRICES' FROM DUAL UNION ALL SELECT 'MANAGER', 'RESTOCK_BOOKS' FROM DUAL UNION ALL
        SELECT 'MANAGER', 'PLACE_ORDER' FROM DUAL UNION ALL SELECT 'CLIENT', 'PLACE_ORDER' FROM DUAL
    ) p ON r.role_name = p.rl
) s ON (rp.role_id = s.role_id AND rp.action_code = s.act) WHEN NOT MATCHED THEN INSERT (role_id, action_code) VALUES (s.role_id, s.act); -- Add permissions if missing

COMMIT;                                                  
--1.PACKAGE
CREATE OR REPLACE PACKAGE pkg_rules_sec AS
    FUNCTION get_rule(p_key VARCHAR2) RETURN NUMBER;                                   
    PROCEDURE check_permission(p_role VARCHAR2, p_action VARCHAR2);                    
    PROCEDURE set_rule(p_role VARCHAR2, p_key VARCHAR2, p_val NUMBER);                  
END pkg_rules_sec;
/
--1. PACKAGE Body(Contains Function, Procedures, Cursor, Exceptions)

CREATE OR REPLACE PACKAGE BODY pkg_rules_sec AS
--2.PROCEDURE Check if role is allowed
    PROCEDURE check_permission(p_role VARCHAR2, p_action VARCHAR2) IS
        v_count NUMBER;                                  
    BEGIN
        SELECT COUNT(*) INTO v_count FROM roles r JOIN role_permissions rp ON r.role_id = rp.role_id
        WHERE r.role_name = UPPER(TRIM(p_role)) AND rp.action_code = UPPER(TRIM(p_action)); 

        IF v_count = 0 THEN                           
-- 3. EXCEPTION Stop and show Access Denied
            RAISE_APPLICATION_ERROR(-20010, 'ACCESS DENIED: Role [' || UPPER(TRIM(p_role)) || '] is not authorized for action [' || UPPER(TRIM(p_action)) || '].');
        END IF;
    END check_permission;
--4. FUNCTION&5. EXPLICIT CURSOR Get rule value
    FUNCTION get_rule(p_key VARCHAR2) RETURN NUMBER IS
        CURSOR c_rule IS SELECT rule_value FROM business_rules WHERE rule_key = UPPER(TRIM(p_key)); 
        v_val NUMBER;                                
    BEGIN
        OPEN c_rule;                                     
        FETCH c_rule INTO v_val;                         
        IF c_rule%NOTFOUND THEN                        
            CLOSE c_rule;                               
            RAISE_APPLICATION_ERROR(-20001, 'Unknown business rule key: ' || p_key); 
        END IF;
        CLOSE c_rule;                                 
        RETURN v_val;                                    
    END get_rule;

--2. PROCEDURE Update a rule (Admin only)
    PROCEDURE set_rule(p_role VARCHAR2, p_key VARCHAR2, p_val NUMBER) IS
    BEGIN
        check_permission(p_role, 'MANAGE_RULES');       

        UPDATE business_rules SET rule_value = p_val, updated_at = SYSDATE
        WHERE rule_key = UPPER(TRIM(p_key));             
-- 5. IMPLICIT CURSOR Check if 0 rows updated
        IF SQL%ROWCOUNT = 0 THEN                         
            RAISE_APPLICATION_ERROR(-20001, 'Unknown business rule key: ' || p_key); -- [3. EXCEPTION]
        END IF;

        COMMIT;                                       
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Rule [' || UPPER(TRIM(p_key)) || '] updated to ' || p_val || ' by ' || UPPER(TRIM(p_role)));
    END set_rule;

END pkg_rules_sec;
/
-- 6. TRIGGER Auto-Alert when stock drops low
CREATE OR REPLACE TRIGGER trg_books_stock_alert
AFTER UPDATE OF stock_qty ON books                       
FOR EACH ROW                                           
DECLARE
    v_limit NUMBER;                                      
BEGIN
    v_limit := pkg_rules_sec.get_rule('LOW_STOCK_THRESHOLD');

    IF :NEW.stock_qty <= v_limit AND :OLD.stock_qty > v_limit THEN 
        INSERT INTO stock_alerts (book_id, current_stock, alert_message, created_at, is_resolved)
        VALUES (:NEW.book_id, :NEW.stock_qty, 'Low stock alert for "' || SUBSTR(:NEW.title, 1, 120) || '" (Remaining: ' || :NEW.stock_qty || ', Threshold: ' || v_limit || ')', SYSDATE, 'N'); -- Insert alert
    END IF;
END;
/

--3. VERIFY & TEST
SELECT * FROM business_rules ORDER BY rule_key;        

SELECT r.role_name, rp.action_code FROM roles r JOIN role_permissions rp ON r.role_id = rp.role_id ORDER BY r.role_id, rp.action_code; 
-- Test 1: Client fails
BEGIN
    BEGIN
        pkg_rules_sec.set_rule('CLIENT', 'LOW_STOCK_THRESHOLD', 15); 
    EXCEPTION WHEN OTHERS THEN                          
        DBMS_OUTPUT.PUT_LINE('Expected RBAC Block -> ' || SQLERRM); 
    END;
--Test 2: Admin updates to 12, Test 3: Admin resets to 10
    pkg_rules_sec.set_rule('ADMIN', 'LOW_STOCK_THRESHOLD', 12);     
    pkg_rules_sec.set_rule('ADMIN', 'LOW_STOCK_THRESHOLD', 10);      
END;
/