-- R01 & R14: AQI must be between 0 and 500 (in air_quality_readings)
-- Note: We already have a check for >= 0, let's drop it and add the full range.
alter table air_quality_readings drop constraint chk_aqi_positive;
alter table air_quality_readings add constraint chk_aqi_range check (us_aqi >= 0 and us_aqi <= 500);

-- R14: Prediction values must be between 0 and 500
alter table predictions add constraint chk_pred_aqi_range check (predicted_aqi >= 0 and predicted_aqi <= 500);

-- R15: System Admin cannot delete audit log records (We use a trigger to block deletes)
create or replace trigger trg_prevent_audit_delete
before delete on audit_history
begin
    raise_application_error(-20010, 'Rule R15: System Admin cannot delete audit log records.');
end;
/