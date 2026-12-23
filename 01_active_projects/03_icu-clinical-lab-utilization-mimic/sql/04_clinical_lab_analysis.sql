-- ============================================================================
-- FILE: 04_clinical_lab_analysis.sql
-- QUERY 1: Hospital Lab Shift Workload, Abnormal Rates & Critical Panic Density
-- PURPOSE: Compare specimen volume vs. clinical acuity across Day, Evening,
--          and Night shifts to evaluate off-hours laboratory staffing needs.
-- ============================================================================

USE healthcare_portfolio;

SELECT 
    f.lab_shift,
    COUNT(f.labevent_id) AS total_tests,
    ROUND(100.0 * COUNT(f.labevent_id) / SUM(COUNT(f.labevent_id)) OVER(), 2) AS volume_share_pct,
    SUM(CASE WHEN f.result_status = 'abnormal' THEN 1 ELSE 0 END) AS abnormal_tests,
    ROUND(100.0 * SUM(CASE WHEN f.result_status = 'abnormal' THEN 1 ELSE 0 END) / COUNT(f.labevent_id), 2) AS abnormal_rate_pct,
    SUM(f.is_critical_panic) AS critical_panic_tests,
    ROUND(1000.0 * SUM(f.is_critical_panic) / COUNT(f.labevent_id), 2) AS panic_per_1000_tests
FROM fact_labevents f
WHERE f.charttime IS NOT NULL
GROUP BY f.lab_shift
ORDER BY total_tests DESC;


-- QUERY 1B: Critical / Panic Value Breakdown by Specific Analyte
SELECT 
    d.clinical_panel,
    d.test_name,
    COUNT(f.labevent_id) AS total_tests_run,
    SUM(f.is_critical_panic) AS critical_panic_count,
    ROUND(100.0 * SUM(f.is_critical_panic) / COUNT(f.labevent_id), 2) AS panic_rate_pct
FROM fact_labevents f
JOIN dim_labitems d ON f.itemid = d.itemid
WHERE f.is_critical_panic = 1
   OR LOWER(d.test_name) IN (
       'potassium', 'sodium', 'glucose', 'hemoglobin', 'platelet count', 
       'white blood cells', 'lactate', 'creatinine', 'inr(pt)'
   )
GROUP BY d.clinical_panel, d.test_name
HAVING critical_panic_count > 0
ORDER BY critical_panic_count DESC;




