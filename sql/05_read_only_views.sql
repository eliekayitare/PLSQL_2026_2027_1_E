WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

CREATE OR REPLACE VIEW vw_ai_registration_gap_by_district AS
SELECT d.district_name,
       COUNT(*) parcel_count,
       SUM(CASE WHEN p.current_status IN ('UNREGISTERED','PARTIALLY_REGISTERED','PENDING_REG')
                THEN 1 ELSE 0 END) gap_parcel_count,
       ROUND(100*SUM(CASE WHEN p.current_status IN ('UNREGISTERED','PARTIALLY_REGISTERED','PENDING_REG')
                          THEN 1 ELSE 0 END)/NULLIF(COUNT(*),0),2) gap_percent
FROM land_parcels p
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id
GROUP BY d.district_name;

CREATE OR REPLACE VIEW vw_ai_application_status AS
SELECT d.district_name,a.application_status,COUNT(*) application_count
FROM registration_applications a
JOIN land_parcels p ON p.parcel_id=a.parcel_id
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id
GROUP BY d.district_name,a.application_status;

CREATE OR REPLACE VIEW vw_ai_right_type_gap AS
SELECT lrt.type_name land_right_type,
       COUNT(*) parcel_count,
       SUM(CASE WHEN p.current_status='UNREGISTERED' THEN 1 ELSE 0 END) unregistered_count
FROM land_parcels p
JOIN land_right_types lrt ON lrt.land_right_type_id=p.land_right_type_id
GROUP BY lrt.type_name;

CREATE OR REPLACE VIEW vw_ai_dispute_pressure AS
SELECT d.district_name,
       SUM(CASE WHEN p.current_status='REGISTERED' THEN 1 ELSE 0 END) registered_parcels,
       COUNT(CASE WHEN ds.dispute_status='OPEN' THEN 1 END) open_disputes,
       COUNT(CASE WHEN ds.dispute_status='RESOLVED' THEN 1 END) resolved_disputes
FROM land_parcels p
JOIN sectors s ON s.sector_id=p.sector_id
JOIN districts d ON d.district_id=s.district_id
LEFT JOIN disputes ds ON ds.parcel_id=p.parcel_id
GROUP BY d.district_name;

CREATE OR REPLACE VIEW vw_ai_prediction AS
SELECT d.district_name,p.prediction_year,p.baseline_share,p.linear_share,
       p.baseline_rmse,p.model_rmse
FROM predictions p JOIN districts d ON d.district_id=p.district_id;
