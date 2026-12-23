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


-- ============================================================================
-- QUERY 2 (REFINED): Admission-to-First-Lab Latency (ED Arrival vs. Late ICU)
-- PURPOSE: Include pre-admission ED draws (-6h window) and compare Median vs.
--          Mean latency to separate acute ED arrivals from hospital-acquired sepsis/events.
-- ============================================================================

WITH first_panel_draws AS (
    SELECT 
        f.hadm_id,
        d.clinical_panel,
        f.hours_since_admit,
        a.los_days,
        a.hospital_expire_flag,
        ROW_NUMBER() OVER (
            PARTITION BY f.hadm_id, d.clinical_panel 
            ORDER BY f.charttime ASC
        ) AS draw_order
    FROM fact_labevents f
    JOIN dim_labitems d ON f.itemid = d.itemid
    JOIN dim_admissions a ON f.hadm_id = a.hadm_id
    WHERE f.hadm_id <> -1
      AND f.hours_since_admit >= -6.0 -- Captures ED STAT blood draws taken up to 6h before inpatient bed registration
      AND d.clinical_panel IN (
          'Electrolytes, Renal & Metabolic',
          'Hematology (CBC & Morphology)',
          'Blood Gas & Acid-Base',
          'Coagulation & Hemostasis',
          'Sepsis & Perfusion',
          'Cardiac Biomarkers',
          'Hepatic & Pancreatic'
      )
),
ranked_draws AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (PARTITION BY clinical_panel ORDER BY hours_since_admit) AS rn,
        COUNT(*) OVER (PARTITION BY clinical_panel) AS total_n
    FROM first_panel_draws
    WHERE draw_order = 1
)
SELECT 
    clinical_panel,
    COUNT(*) AS admissions_tested,
    -- True Median (immune to Day-7 ICU outliers!)
    ROUND(AVG(CASE WHEN rn IN (FLOOR((total_n + 1) / 2), CEIL((total_n + 1) / 2)) THEN hours_since_admit END), 2) AS median_hours_to_first_draw,
    ROUND(AVG(hours_since_admit), 2) AS mean_hours_to_first_draw,
    ROUND(100.0 * SUM(CASE WHEN hours_since_admit <= 3.0 THEN 1 ELSE 0 END) / COUNT(*), 1) AS early_ed_admit_within_3h_pct,
    ROUND(100.0 * SUM(CASE WHEN hours_since_admit > 6.0 THEN 1 ELSE 0 END) / COUNT(*), 1) AS late_icu_onset_over_6h_pct,
    ROUND(100.0 * AVG(hospital_expire_flag), 1) AS overall_mortality_pct
FROM ranked_draws
GROUP BY clinical_panel
ORDER BY median_hours_to_first_draw ASC;

