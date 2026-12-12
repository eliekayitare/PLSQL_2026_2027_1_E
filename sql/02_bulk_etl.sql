WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON

CREATE OR REPLACE PROCEDURE sp_load_land_data(p_batch_id IN VARCHAR2) IS
  c_limit CONSTANT PLS_INTEGER := 500;

  CURSOR c_external IS
    SELECT parcel_id,province,district,sector,land_right_type,current_status,
           holder_name,evidence_type,occupation_years,transaction_date,
           application_status,dispute_status,officer_assigned_district,
           ROWNUM AS source_row_number
      FROM ext_raw_land_data;

  TYPE t_raw IS TABLE OF c_external%ROWTYPE;
  l_raw t_raw;
  l_loaded PLS_INTEGER := 0;
  l_rejected PLS_INTEGER := 0;
  l_province_id provinces.province_id%TYPE;
  l_district_id districts.district_id%TYPE;
  l_sector_id sectors.sector_id%TYPE;
  l_right_type_id land_right_types.land_right_type_id%TYPE;
  l_status land_parcels.current_status%TYPE;
  l_evidence land_rights.evidence_type%TYPE;
  l_occupation NUMBER;
  l_tx_date DATE;
  l_min_years NUMBER;
  l_error_code NUMBER;
  l_error_text VARCHAR2(400);

BEGIN
  DELETE FROM stg_raw_land_data WHERE batch_id=p_batch_id;

  OPEN c_external;
  LOOP
    FETCH c_external BULK COLLECT INTO l_raw LIMIT c_limit;
    EXIT WHEN l_raw.COUNT=0;

    FORALL i IN 1..l_raw.COUNT
      INSERT INTO stg_raw_land_data(
        batch_id,source_row_number,parcel_id,province,district,sector,
        land_right_type,current_status,holder_name,evidence_type,
        occupation_years,transaction_date,application_status,
        dispute_status,officer_assigned_district)
      VALUES(p_batch_id,l_raw(i).source_row_number,l_raw(i).parcel_id,
             l_raw(i).province,l_raw(i).district,l_raw(i).sector,
             l_raw(i).land_right_type,l_raw(i).current_status,l_raw(i).holder_name,
             l_raw(i).evidence_type,l_raw(i).occupation_years,
             l_raw(i).transaction_date,l_raw(i).application_status,
             l_raw(i).dispute_status,l_raw(i).officer_assigned_district);
  END LOOP;
  CLOSE c_external;

  SELECT TO_NUMBER(parameter_value) INTO l_min_years
  FROM system_parameters WHERE parameter_name='MIN_OCCUPATION_YEARS';

  FOR r IN (SELECT * FROM stg_raw_land_data
            WHERE batch_id=p_batch_id
            ORDER BY source_row_number) LOOP
    BEGIN
      IF r.parcel_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20101,'PARCEL_ID_MISSING');
      END IF;

      IF r.province IS NULL OR r.district IS NULL OR r.sector IS NULL THEN
        RAISE_APPLICATION_ERROR(-20102,'LOCATION_MISSING');
      END IF;

      IF r.land_right_type IS NULL OR
         r.land_right_type NOT IN ('Freehold','Customary','Leasehold') THEN
        RAISE_APPLICATION_ERROR(-20103,'INVALID_LAND_RIGHT_TYPE');
      END IF;

      l_status := UPPER(REPLACE(TRIM(r.current_status),' ','_'));
      CASE l_status
        WHEN 'UNREGISTERED' THEN NULL;
        WHEN 'PARTIALLY_REGISTERED' THEN NULL;
        WHEN 'REGISTERED' THEN NULL;
        WHEN 'PENDING_REG' THEN NULL;
        WHEN 'UNREGISTERD' THEN l_status := 'UNREGISTERED';
        WHEN 'REGISTRD' THEN l_status := 'REGISTERED';
        WHEN 'UNREGISTERED?' THEN l_status := 'UNREGISTERED';
        ELSE RAISE_APPLICATION_ERROR(-20104,'INVALID_PARCEL_STATUS');
      END CASE;

      l_evidence := LOWER(TRIM(r.evidence_type));
      IF l_evidence IS NOT NULL AND
         l_evidence NOT IN ('inheritance','family_gift','long_term_occupation') THEN
        RAISE_APPLICATION_ERROR(-20105,'INVALID_EVIDENCE_TYPE');
      END IF;

      l_occupation := NULL;
      IF r.occupation_years IS NOT NULL THEN
        l_occupation := TO_NUMBER(r.occupation_years);
        IF l_occupation < 0 OR l_occupation > 100 THEN
          RAISE_APPLICATION_ERROR(-20106,'INVALID_OCCUPATION_YEARS');
        END IF;
      END IF;

      l_tx_date := NULL;
      IF r.transaction_date IS NOT NULL THEN
        l_tx_date := TO_DATE(r.transaction_date,'YYYY-MM-DD');
      END IF;

      MERGE INTO provinces p
      USING (SELECT TRIM(r.province) province_name FROM dual) s
      ON (p.province_name=s.province_name)
      WHEN NOT MATCHED THEN INSERT(province_name,province_code)
        VALUES(s.province_name,
               UPPER(SUBSTR(REGEXP_REPLACE(s.province_name,'[^A-Z]',''),1,10)));
      SELECT province_id INTO l_province_id FROM provinces
      WHERE province_name=TRIM(r.province);

      MERGE INTO districts d
      USING (SELECT l_province_id province_id,TRIM(r.district) district_name FROM dual) s
      ON (d.province_id=s.province_id AND d.district_name=s.district_name)
      WHEN NOT MATCHED THEN INSERT(province_id,district_name,district_code)
        VALUES(s.province_id,s.district_name,
               s.province_id||'-'||
               UPPER(SUBSTR(REGEXP_REPLACE(s.district_name,'[^A-Z]',''),1,15)));
      SELECT district_id INTO l_district_id FROM districts
      WHERE province_id=l_province_id AND district_name=TRIM(r.district);

      MERGE INTO sectors x
      USING (SELECT l_district_id district_id,TRIM(r.sector) sector_name FROM dual) s
      ON (x.district_id=s.district_id AND x.sector_name=s.sector_name)
      WHEN NOT MATCHED THEN INSERT(district_id,sector_name,sector_code)
        VALUES(s.district_id,s.sector_name,
               s.district_id||'-'||
               UPPER(SUBSTR(REGEXP_REPLACE(s.sector_name,'[^A-Z]',''),1,26)));
      SELECT sector_id INTO l_sector_id FROM sectors
      WHERE district_id=l_district_id AND sector_name=TRIM(r.sector);

      SELECT land_right_type_id INTO l_right_type_id
      FROM land_right_types
      WHERE type_name=TRIM(r.land_right_type);

      MERGE INTO land_parcels p
      USING (SELECT r.parcel_id parcel_id,l_sector_id sector_id,
                    l_right_type_id right_type_id,l_status status,
                    l_tx_date tx_date,r.source_row_number rn FROM dual) s
      ON (p.parcel_id=s.parcel_id)
      WHEN MATCHED THEN UPDATE SET p.sector_id=s.sector_id,
             p.land_right_type_id=s.right_type_id,p.current_status=s.status,
             p.transaction_date=s.tx_date,p.updated_at=SYSDATE
      WHEN NOT MATCHED THEN INSERT(parcel_id,sector_id,land_right_type_id,
             current_status,transaction_date,source_row_number)
        VALUES(s.parcel_id,s.sector_id,s.right_type_id,s.status,s.tx_date,s.rn);

      MERGE INTO land_rights lr
      USING (SELECT r.parcel_id parcel_id,r.holder_name holder_name,
                    l_evidence evidence,l_occupation occupation FROM dual) s
      ON (lr.parcel_id=s.parcel_id AND lr.active_status='ACTIVE')
      WHEN MATCHED THEN UPDATE SET lr.holder_name=s.holder_name,
             lr.evidence_type=s.evidence,lr.occupation_years=s.occupation
      WHEN NOT MATCHED THEN INSERT(parcel_id,holder_name,evidence_type,
             occupation_years,is_primary,active_status)
        VALUES(s.parcel_id,s.holder_name,s.evidence,s.occupation,'Y','ACTIVE');

      IF r.transaction_date IS NOT NULL THEN
        INSERT INTO land_transactions(parcel_id,transaction_date,evidence_type,source_status)
        VALUES(r.parcel_id,l_tx_date,l_evidence,l_status);
      END IF;

      IF r.dispute_status IS NOT NULL AND r.dispute_status<>'NONE' THEN
        MERGE INTO disputes d
        USING (SELECT r.parcel_id parcel_id,UPPER(r.dispute_status) status FROM dual) s
        ON (d.parcel_id=s.parcel_id AND d.dispute_status=s.status)
        WHEN NOT MATCHED THEN INSERT(parcel_id,dispute_status)
          VALUES(s.parcel_id,s.status);
      END IF;

      UPDATE stg_raw_land_data SET validation_status='CLEAN'
      WHERE batch_id=p_batch_id AND source_row_number=r.source_row_number;
      l_loaded := l_loaded+1;
    EXCEPTION WHEN OTHERS THEN
      l_rejected := l_rejected+1;
      l_error_code := SQLCODE;
      l_error_text := SQLERRM;
      INSERT INTO etl_reject_log(batch_id,source_row_number,parcel_id,
        reason_code,reason_text,source_values)
      VALUES(p_batch_id,r.source_row_number,r.parcel_id,
             CASE WHEN l_error_code BETWEEN -20999 AND -20100
                  THEN 'VALIDATION_ERROR' ELSE 'ORACLE_LOAD_ERROR' END,
             l_error_text,
             r.parcel_id||'|'||r.province||'|'||r.district||'|'||r.sector||'|'||
             r.land_right_type||'|'||r.current_status);
      UPDATE stg_raw_land_data SET validation_status='REJECTED',
             rejection_reason=l_error_text
      WHERE batch_id=p_batch_id AND source_row_number=r.source_row_number;
    END;
  END LOOP;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Batch='||p_batch_id||
    ' clean='||l_loaded||' rejected='||l_rejected);
END;
/

SHOW ERRORS;
