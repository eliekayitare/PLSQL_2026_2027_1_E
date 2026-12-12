WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

CREATE OR REPLACE TRIGGER trg_validate_application
BEFORE INSERT ON registration_applications
FOR EACH ROW
DECLARE
  l_status land_parcels.current_status%TYPE;
BEGIN
  SELECT current_status INTO l_status
  FROM land_parcels WHERE parcel_id=:NEW.parcel_id;
  IF l_status='REGISTERED' THEN
    RAISE_APPLICATION_ERROR(-20002,'Parcel is already registered');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_single_active_holder
BEFORE INSERT OR UPDATE ON land_rights
FOR EACH ROW
BEGIN
  IF :NEW.is_primary='Y' AND :NEW.active_status='ACTIVE' THEN
    :NEW.active_primary_key := :NEW.parcel_id;
  ELSE
    :NEW.active_primary_key := NULL;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_apply_approval
AFTER UPDATE OF application_status ON registration_applications
FOR EACH ROW
WHEN (NEW.application_status='APPROVED')
BEGIN
  UPDATE land_parcels
     SET current_status='REGISTERED',updated_at=SYSDATE
   WHERE parcel_id=:NEW.parcel_id;
  UPDATE land_rights
     SET active_status='ACTIVE',
         registration_date=SYSDATE
   WHERE parcel_id=:NEW.parcel_id;
  INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value,new_value)
  VALUES(:NEW.reviewed_by,'APPROVE','REGISTRATION_APPLICATIONS',
         TO_CHAR(:NEW.application_id),'PENDING','APPROVED');
END;
/

CREATE OR REPLACE TRIGGER trg_audit_applications
AFTER INSERT OR UPDATE OR DELETE ON registration_applications
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,new_value)
    VALUES(:NEW.applicant_user_id,'INSERT','REGISTRATION_APPLICATIONS',
           TO_CHAR(:NEW.application_id),'Application submitted');
  ELSIF UPDATING THEN
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value,new_value)
    VALUES(:NEW.reviewed_by,'UPDATE','REGISTRATION_APPLICATIONS',
           TO_CHAR(:NEW.application_id),:OLD.application_status,:NEW.application_status);
  ELSE
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value)
    VALUES(NULL,'DELETE','REGISTRATION_APPLICATIONS',
           TO_CHAR(:OLD.application_id),'Application deleted');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_block_audit_change
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  RAISE_APPLICATION_ERROR(-20006,'Audit records are immutable');
END;
/

CREATE OR REPLACE TRIGGER trg_audit_disputes
AFTER INSERT OR UPDATE ON disputes
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,new_value)
    VALUES(NULL,'INSERT','DISPUTES',TO_CHAR(:NEW.dispute_id),:NEW.dispute_status);
  ELSE
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value,new_value)
    VALUES(:NEW.resolved_by,'UPDATE','DISPUTES',TO_CHAR(:NEW.dispute_id),
           :OLD.dispute_status,:NEW.dispute_status);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_parameters
AFTER INSERT OR UPDATE ON system_parameters
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,new_value)
    VALUES(:NEW.updated_by,'INSERT','SYSTEM_PARAMETERS',:NEW.parameter_name,:NEW.parameter_value);
  ELSE
    INSERT INTO audit_log(actor_user_id,action_type,table_name,record_key,old_value,new_value)
    VALUES(:NEW.updated_by,'UPDATE','SYSTEM_PARAMETERS',:NEW.parameter_name,
           :OLD.parameter_value,:NEW.parameter_value);
  END IF;
END;
/
