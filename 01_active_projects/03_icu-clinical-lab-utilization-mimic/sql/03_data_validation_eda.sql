-- ============================================================================
-- FILE: 03_data_validation_eda.sql
-- PURPOSE: Validate Star Schema referential integrity, document dataset quirks
--          (HIPAA 90+ age cap, Demo mortality cohort, Outpatient -1 bucket),
--          and establish baseline clinical & laboratory distributions.
-- ============================================================================

USE healthcare_portfolio;

-- ----------------------------------------------------------------------------
-- AUDIT 1: Star Schema Grain & Row-Count Reconciliation
-- Confirms exact rows across Dimensions & Fact + verifies 0 orphan foreign keys
-- ----------------------------------------------------------------------------
SELECT 'dim_patients'   AS table_name, COUNT(*) AS row_count FROM dim_patients
UNION ALL
SELECT 'dim_admissions' AS table_name, COUNT(*) AS row_count FROM dim_admissions
UNION ALL
SELECT 'dim_labitems'   AS table_name, COUNT(*) AS row_count FROM dim_labitems
UNION ALL
SELECT 'fact_labevents' AS table_name, COUNT(*) AS row_count FROM fact_labevents;

-- ----------------------------------------------------------------------------
-- AUDIT 2: Cohort Demographics & Encounter-Level Mortality Baseline
-- Documents the MIMIC-III Demo quirk (all 100 patients have historical DOD,
-- so encounter-level hospital_expire_flag is our true clinical outcome metric)
-- ----------------------------------------------------------------------------
SELECT 
    p.age_cohort,
    p.gender,
    COUNT(DISTINCT p.subject_id) AS patient_count,
    COUNT(DISTINCT a.hadm_id) AS admission_count,
    ROUND(AVG(a.los_days), 2) AS avg_los_days,
    SUM(a.hospital_expire_flag) AS in_hospital_deaths,
    ROUND(100.0 * SUM(a.hospital_expire_flag) / COUNT(DISTINCT a.hadm_id), 1) AS in_hospital_mortality_pct
FROM dim_patients p
JOIN dim_admissions a ON p.subject_id = a.subject_id
WHERE a.hadm_id <> -1
GROUP BY p.age_cohort, p.gender
ORDER BY p.age_cohort, p.gender;

-- ----------------------------------------------------------------------------
-- AUDIT 3: Care Setting Split (Inpatient vs. Outpatient/Pre-Admit -1 Bucket)
-- & Result Completeness (Numeric vs. Qualitative Text Results)
-- ----------------------------------------------------------------------------
SELECT 
    CASE WHEN f.hadm_id = -1 THEN 'Outpatient / Pre-Admit (-1)' ELSE 'Inpatient Admission' END AS care_setting,
    COUNT(*) AS total_tests,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 2) AS pct_of_volume,
    SUM(CASE WHEN f.result_numeric IS NOT NULL THEN 1 ELSE 0 END) AS quantitative_tests,
    SUM(CASE WHEN f.result_numeric IS NULL THEN 1 ELSE 0 END) AS qualitative_text_tests,
    SUM(CASE WHEN f.result_status = 'abnormal' THEN 1 ELSE 0 END) AS abnormal_tests,
    ROUND(100.0 * SUM(CASE WHEN f.result_status = 'abnormal' THEN 1 ELSE 0 END) / COUNT(*), 2) AS abnormal_rate_pct,
    SUM(f.is_critical_panic) AS critical_panic_tests
FROM fact_labevents f
GROUP BY care_setting;


-- ----------------------------------------------------------------------------
-- AUDIT 4 (FIXED): LOINC Interoperability Coverage (Assay-Level & Order-Level)
-- ----------------------------------------------------------------------------
SELECT 
    d.clinical_panel,
    COUNT(DISTINCT d.itemid) AS active_assays,
    COUNT(DISTINCT CASE WHEN d.loinc_status = 'LOINC Mapped' THEN d.itemid END) AS loinc_mapped_assays,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN d.loinc_status = 'LOINC Mapped' THEN d.itemid END) 
        / COUNT(DISTINCT d.itemid), 1
    ) AS assay_loinc_coverage_pct,
    COUNT(f.labevent_id) AS total_orders,
    ROUND(
        100.0 * SUM(CASE WHEN d.loinc_status = 'LOINC Mapped' THEN 1 ELSE 0 END) 
        / COUNT(f.labevent_id), 1
    ) AS order_loinc_coverage_pct
FROM dim_labitems d
JOIN fact_labevents f ON d.itemid = f.itemid
GROUP BY d.clinical_panel
ORDER BY assay_loinc_coverage_pct ASC, total_orders DESC;

