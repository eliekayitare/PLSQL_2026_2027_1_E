CREATE OR REPLACE PROCEDURE pr_etl_load_real_data IS
    CURSOR c_raw IS SELECT * FROM stg_raw_data;
    v_rec c_raw%ROWTYPE;
    v_district_id NUMBER;
    v_farmer_id NUMBER;
    v_parcel_id NUMBER;
    v_input_id NUMBER;
    v_hectares NUMBER;
    v_reason VARCHAR2(200);
    v_dist_name VARCHAR2(50);
    v_input_name VARCHAR2(50);
    v_safe_cost NUMBER;
BEGIN
    -- ==========================================
    -- SETUP: Ensure default Roles, District, Hub and Officer exist
    -- ==========================================
    BEGIN INSERT INTO roles (role_id, role_name) VALUES (1, 'FARMER'); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    BEGIN INSERT INTO roles (role_id, role_name) VALUES (2, 'OFFICER'); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    BEGIN INSERT INTO roles (role_id, role_name) VALUES (3, 'ADMIN'); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    BEGIN INSERT INTO districts (district_id, district_name) VALUES (1, 'Default District'); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    BEGIN INSERT INTO agro_dealer_hubs (hub_id, hub_name, district_id) VALUES (1, 'Default Main Hub', 1); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    BEGIN INSERT INTO officers (officer_id, first_name, last_name, hub_id, role_id) VALUES (1, 'System', 'Officer', 1, 2); EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;
    -- ==========================================

    OPEN c_raw;
    LOOP
        FETCH c_raw INTO v_rec;
        EXIT WHEN c_raw%NOTFOUND;
        
        v_reason := NULL;
        v_dist_name := NVL(v_rec.district, 'Unknown District');
        
        -- Check for bad data
        IF v_rec.plot_area_sqm IS NULL OR v_rec.plot_area_sqm <= 0 THEN
            v_reason := 'Invalid or missing plot area';
        ELSIF v_rec.segment_id IS NULL THEN
            v_reason := 'Missing Segment ID';
        END IF;

        IF v_reason IS NOT NULL THEN
            INSERT INTO rejected_data (raw_data, rejection_reason)
            VALUES ('Segment: ' || v_rec.segment_id || ' | Area: ' || v_rec.plot_area_sqm, v_reason);
        ELSE
            -- 1. Handle District
            BEGIN
                SELECT district_id INTO v_district_id FROM districts WHERE district_name = v_dist_name;
            EXCEPTION WHEN NO_DATA_FOUND THEN
                SELECT NVL(MAX(district_id), 0) + 1 INTO v_district_id FROM districts;
                INSERT INTO districts (district_id, district_name) VALUES (v_district_id, v_dist_name);
            END;

            -- 2. Handle Farmer
            BEGIN
                SELECT farmer_id INTO v_farmer_id FROM farmers WHERE national_id = TO_CHAR(v_rec.segment_id);
            EXCEPTION WHEN NO_DATA_FOUND THEN
                v_farmer_id := seq_farmer.NEXTVAL;
                INSERT INTO farmers (farmer_id, first_name, last_name, national_id, district_id, role_id)
                VALUES (v_farmer_id, 'Farmer', TO_CHAR(v_rec.segment_id), TO_CHAR(v_rec.segment_id), v_district_id, 1);
            END;

            -- 3. Insert Land Parcel (SQM to Hectares)
            v_hectares := ROUND(v_rec.plot_area_sqm / 10000, 2);
            IF v_hectares > 0 THEN
                v_parcel_id := seq_parcel.NEXTVAL;
                INSERT INTO land_parcels (parcel_id, farmer_id, land_size_hectares, crop_type)
                VALUES (v_parcel_id, v_farmer_id, v_hectares, NVL(v_rec.crop_type, 'Unknown'));
            END IF;

            -- 4. Handle Distribution & Input Type dynamically!
            IF v_rec.fertilizer_used = 'Yes' AND v_rec.fertilizer_qty > 0 THEN
                v_input_name := NVL(v_rec.fertilizer_name, 'Unknown Fertilizer');
                
                -- Fix: Ensure cost is > 0 to satisfy check constraint
                IF NVL(v_rec.fertilizer_cost, 0) <= 0 THEN
                    v_safe_cost := 1;
                ELSE
                    v_safe_cost := v_rec.fertilizer_cost;
                END IF;
                
                BEGIN
                    SELECT input_id INTO v_input_id FROM inputs WHERE input_name = v_input_name;
                EXCEPTION WHEN NO_DATA_FOUND THEN
                    SELECT NVL(MAX(input_id), 0) + 1 INTO v_input_id FROM inputs;
                    INSERT INTO inputs (input_id, input_name, input_type, unit_cost) 
                    VALUES (v_input_id, v_input_name, 'Fertilizer', v_safe_cost);
                END;

                INSERT INTO distributions (distribution_id, farmer_id, officer_id, input_id, quantity_given)
                VALUES (seq_distribution.NEXTVAL, v_farmer_id, 1, v_input_id, v_rec.fertilizer_qty);
            END IF;
        END IF;
    END LOOP;
    CLOSE c_raw;
    COMMIT;
END;
/
-- to run the procedure;
EXEC pr_etl_load_real_data;
-- to see what we finally have after cleaning ;
SELECT COUNT(*) FROM farmers;
SELECT COUNT(*) FROM land_parcels;
SELECT COUNT(*) FROM inputs;