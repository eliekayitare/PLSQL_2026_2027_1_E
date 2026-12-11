-- ======================================================================
-- File: Search.sql
-- Final project 
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: BYIRINGIRO FRED | ID: 20251IMA024
-- ============================================================================

// This is searching optimization in bike sale data set
SELECT 
        brand,
 model, price_inr,
 manufacture_year, engine_capacity,
     fuel_type, mileage,
 owner_type, insurance_status, seller_type,
 resale_price,
        registration_year
FROM bike_sales_data
    WHERE :keyword IS NULL
     OR UPPER(brand) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(model) LIKE '%' || UPPER(:keyword) || '%'
 OR TO_CHAR(price_inr) LIKE '%' || :keyword || '%'
 OR TO_CHAR(manufacture_year) LIKE '%' || :keyword || '%'
OR TO_CHAR(engine_capacity) LIKE '%' || :keyword || '%'
 OR UPPER(fuel_type) LIKE '%' || UPPER(:keyword) || '%'
     OR TO_CHAR(mileage) LIKE '%' || :keyword || '%'
 OR UPPER(owner_type) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(insurance_status) LIKE '%' || UPPER(:keyword) || '%'
 OR UPPER(seller_type) LIKE '%' || UPPER(:keyword) || '%'
 OR TO_CHAR(resale_price) LIKE '%' || :keyword || '%'
 OR TO_CHAR(registration_year) LIKE '%' || :keyword || '%'
    FETCH FIRST 50 ROWS ONLY