
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 09: ASK YOUR SYSTEM
-- FILE 02: AI NATIONAL PARK VISITS VIEW
-- ============================================================

CREATE OR REPLACE VIEW AI_PARK_VISITS_V AS
SELECT
    VISIT_YEAR,
    VOLCANOES_VISITORS,
    AKAGERA_VISITORS,
    NYUNGWE_VISITORS,
    TOTAL_VISITORS
FROM PARK_VISITS;
