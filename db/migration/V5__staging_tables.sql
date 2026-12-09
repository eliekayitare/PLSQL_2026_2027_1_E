-- ==========================================================
-- V5__staging_tables.sql
-- Staging Tables for the 2024 NSCH Dataset
-- ==========================================================

-- 1. Create the Staging Table (Only the columns we need)
CREATE TABLE stg_nsch_2024 (
    raw_row_id SERIAL PRIMARY KEY,
    hhid VARCHAR(50),
    k2q35a VARCHAR(10), -- Autism ASD (Ever Told)
    k2q35b VARCHAR(10), -- Autism ASD Currently
    k2q35c VARCHAR(10), -- Autism ASD Severity
    sc_age_years VARCHAR(10),
    sc_sex VARCHAR(10),
    fipsst VARCHAR(10),
    import_batch_id UUID,
    validation_status VARCHAR(20) DEFAULT 'PENDING'
);

-- 2. Create the Rejected Rows Table (To hold bad data)
CREATE TABLE etl_rejected_row (
    rejection_id SERIAL PRIMARY KEY,
    import_batch_id UUID NOT NULL,
    raw_row_id INTEGER NOT NULL,
    rejection_reason TEXT NOT NULL,
    rejected_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);