-- =========================================================
-- NTAIMS - Register CIC-IDS2017 Dataset
-- Purpose: Store the dataset information before importing.
-- =========================================================

MERGE INTO DATASETS d
USING (
    SELECT
        'CIC-IDS2017' AS dataset_name,
        'Canadian Institute for Cybersecurity' AS source_name,
        'https://www.unb.ca/cic/datasets/ids-2017.html' AS source_url,
        'Network traffic dataset containing benign and malicious
         traffic used for intrusion detection research.' AS description
    FROM dual
) s
ON (d.dataset_name = s.dataset_name)

WHEN NOT MATCHED THEN
    INSERT (
        dataset_name,
        source_name,
        source_url,
        description,
        created_at
    )
    VALUES (
        s.dataset_name,
        s.source_name,
        s.source_url,
        s.description,
        SYSDATE
    );

COMMIT;

-- Verify dataset registration
SELECT
    dataset_id,
    dataset_name,
    source_name,
    source_url,
    created_at
FROM DATASETS
WHERE dataset_name = 'CIC-IDS2017';