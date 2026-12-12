-- ==========================================
-- STEP 9: Test the Audit Log History
-- ==========================================

-- 1. Insert a record (this fires the trigger)
INSERT INTO distributions (distribution_id, farmer_id, officer_id, input_id, quantity_given)
VALUES (seq_distribution.NEXTVAL, 1066, 1, 1, 2);

-- 2. Show the history (Take your screenshot here!)
SELECT log_id, 
       table_name, 
       action_performed, 
       record_id, 
       new_value, 
       changed_by, 
       TO_CHAR(change_date, 'YYYY-MM-DD HH24:MI:SS') AS change_time
FROM audit_log 
ORDER BY log_id DESC;

-- 3. Clean up so the database stays fresh for the next test
ROLLBACK;