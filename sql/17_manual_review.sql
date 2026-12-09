UPDATE medicines
   SET dispensing_type   = 'OTC',
       rw_category       = NULL,
       dispensing_reason = 'Manual review: ingredient is cannabis seed oil, not plant material or resin'
 WHERE brand_name = 'Tattoo numbing cream'
   AND dispensing_type = 'PROHIBITED';
COMMIT;

SELECT table_name, record_key, action, old_value, new_value, changed_at
FROM audit_history
WHERE table_name = 'MEDICINES';