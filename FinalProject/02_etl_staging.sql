-- 1. Create Staging Table
CREATE TABLE stg_raw_data (
    segment_id NUMBER,
    province VARCHAR2(50),
    district VARCHAR2(50),
    plot_area_sqm NUMBER,
    fertilizer_used VARCHAR2(10),
    fertilizer_qty NUMBER,
    fertilizer_cost NUMBER,
    crop_type VARCHAR2(100),
    fertilizer_name VARCHAR2(50) 
);

-- 2. Create Rejected Table
CREATE TABLE rejected_data (
    reject_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    raw_data VARCHAR2(4000),
    rejection_reason VARCHAR2(200),
    reject_date DATE DEFAULT SYSDATE
);