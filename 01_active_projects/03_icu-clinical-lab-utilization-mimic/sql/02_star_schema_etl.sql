-- ============================================================================
-- FILE: 02_star_schema_etl.sql
-- DATASET: MIMIC-III Clinical Database Demo (100 Patients, 129 Admissions)
-- PURPOSE: Build a BI-ready Star Schema using SQL Views enriched with HIPAA
--          age normalization, unknown member handling, LOINC mapping status,
--          MLT lab department taxonomy, shift buckets, and critical panic flags.
-- ============================================================================

USE healthcare_portfolio;

-- ============================================================================
-- VIEW 1: dim_patients
-- PURPOSE: Clean patient demographics and normalize HIPAA 300+ age shifts
-- ============================================================================
CREATE OR REPLACE VIEW dim_patients AS
WITH first_admissions AS (
    SELECT 
        subject_id,
        MIN(admittime) AS first_admit_time,
        COUNT(hadm_id) AS total_admissions
    FROM admissions
    GROUP BY subject_id
),
age_calc AS (
    SELECT 
        p.subject_id,
        p.gender,
        p.dob,
        p.dod,
        fa.first_admit_time,
        fa.total_admissions,
        TIMESTAMPDIFF(YEAR, p.dob, fa.first_admit_time) AS raw_age
    FROM patients p
    LEFT JOIN first_admissions fa ON p.subject_id = fa.subject_id
)
SELECT 
    subject_id,
    gender,
    total_admissions,
    CASE WHEN dod IS NOT NULL THEN 1 ELSE 0 END AS is_deceased_overall,
    CASE 
        WHEN raw_age >= 300 THEN 90 
        ELSE raw_age 
    END AS age_at_first_admit,
    CASE 
        WHEN raw_age IS NULL THEN 'Unknown'
        WHEN raw_age < 40 THEN '18-39 (Young Adult)'
        WHEN raw_age BETWEEN 40 AND 64 THEN '40-64 (Middle-Aged)'
        WHEN raw_age BETWEEN 65 AND 79 THEN '65-79 (Older Adult)'
        WHEN raw_age BETWEEN 80 AND 89 THEN '80-89 (Octogenarian)'
        ELSE '90+ (HIPAA Capped)'
    END AS age_cohort
FROM age_calc;

-- ============================================================================
-- VIEW 2: dim_admissions
-- PURPOSE: Encounter details, LOS, ED dwell time, and synthetic -1 row for NULLs
-- ============================================================================
CREATE OR REPLACE VIEW dim_admissions AS
SELECT 
    hadm_id,
    subject_id,
    admittime,
    dischtime,
    admission_type,
    admission_location,
    discharge_location,
    insurance,
    ethnicity,
    diagnosis AS primary_diagnosis,
    hospital_expire_flag,
    CASE WHEN hospital_expire_flag = 1 THEN 'In-Hospital Mortality' ELSE 'Discharged Alive' END AS outcome_status,
    ROUND(TIMESTAMPDIFF(MINUTE, admittime, dischtime) / 1440.0, 2) AS los_days,
    ROUND(TIMESTAMPDIFF(MINUTE, edregtime, edouttime) / 60.0, 2) AS ed_boarding_hours
FROM admissions

UNION ALL

SELECT 
    -1 AS hadm_id,
    -1 AS subject_id,
    NULL AS admittime,
    NULL AS dischtime,
    'OUTPATIENT / PRE-ADMIT' AS admission_type,
    'OUTPATIENT CLINIC / ED' AS admission_location,
    'N/A' AS discharge_location,
    'Unknown' AS insurance,
    'Unknown' AS ethnicity,
    'Outpatient / Pre-Admission Workup' AS primary_diagnosis,
    0 AS hospital_expire_flag,
    'Outpatient / Non-Admitted' AS outcome_status,
    NULL AS los_days,
    NULL AS ed_boarding_hours;

-- ============================================================================
-- VIEW 3: dim_labitems
-- PURPOSE: True clinical lab assay catalog (excludes LIS tube holds, ventilator
--          parameters, and specimen comments) mapped into MLT lab departments.
-- ============================================================================
USE healthcare_portfolio;

CREATE OR REPLACE VIEW dim_labitems AS
SELECT 
    itemid,
    label AS test_name,
    fluid AS specimen_fluid,
    category AS lab_department,
    loinc_code,
    CASE 
        WHEN loinc_code IS NOT NULL AND TRIM(loinc_code) <> '' THEN 'LOINC Mapped' 
        ELSE 'Unmapped (Local/Send-Out)' 
    END AS loinc_status,
    CASE 
        -- 1. Sepsis & Cardiac Stat Panels
        WHEN LOWER(label) LIKE '%lactate%' THEN 'Sepsis & Perfusion'
        WHEN LOWER(label) LIKE '%troponin%' OR LOWER(label) LIKE '%creatine kinase%' OR LOWER(label) LIKE '%bnp%' OR LOWER(label) LIKE '%myoglobin%' OR LOWER(label) LIKE '%ck-mb%' THEN 'Cardiac Biomarkers'
        
        -- 2. Body Fluids & Urinalysis (Check fluid before general chemistry)
        WHEN LOWER(fluid) IN ('urine', 'joint fluid', 'ascites', 'pleural', 'csf', 'other body fluid', 'stool') THEN 'Urinalysis & Body Fluids'
        
        -- 3. Flow Cytometry & Cellular Immunology
        WHEN LOWER(label) LIKE '%immunophenotyping%' OR LOWER(label) LIKE '%cd3%' OR LOWER(label) LIKE '%cd4%' OR LOWER(label) LIKE '%cd8%' 
             OR LOWER(label) LIKE '%cd56%' OR LOWER(label) LIKE '%cd71%' OR LOWER(label) LIKE '%cd20%' OR LOWER(label) LIKE '%fmc-7%' 
             OR LOWER(label) LIKE '%tdt%' OR LOWER(fluid) = 'bone marrow' THEN 'Flow Cytometry & Bone Marrow'
        
        -- 4. Hematology (CBC, Differential & Morphology)
        WHEN LOWER(label) LIKE '%hemoglobin%' OR LOWER(label) LIKE '%hematocrit%' OR LOWER(label) LIKE '%white blood%' 
             OR LOWER(label) LIKE '%platelet%' OR LOWER(label) LIKE '%red blood%' OR LOWER(label) IN ('mcv', 'mch', 'mchc', 'rdw')
             OR LOWER(label) LIKE '%neutrophil%' OR LOWER(label) LIKE '%lymphocyte%' OR LOWER(label) LIKE '%monocyte%' 
             OR LOWER(label) LIKE '%eosinophil%' OR LOWER(label) LIKE '%basophil%' OR LOWER(label) LIKE '%reticulocyte%'
             OR LOWER(label) LIKE '%acanthocyte%' OR LOWER(label) LIKE '%schistocyte%' OR LOWER(label) LIKE '%band%' THEN 'Hematology (CBC & Morphology)'
        
        -- 5. Coagulation & Hemostasis
        WHEN LOWER(label) IN ('inr(pt)', 'pt', 'ptt') OR LOWER(label) LIKE '%fibrinogen%' OR LOWER(label) LIKE '%d-dimer%' 
             OR LOWER(label) LIKE '%antithrombin%' OR LOWER(label) LIKE '%lupus anticoagulant%' OR LOWER(label) LIKE '%inhibitor screen%'
             OR LOWER(label) LIKE '%factor %' THEN 'Coagulation & Hemostasis'
        
        -- 6. Electrolytes, Renal & Acid-Base Metabolic
        WHEN LOWER(label) LIKE '%potassium%' OR LOWER(label) LIKE '%sodium%' OR LOWER(label) LIKE '%chloride%' 
             OR LOWER(label) LIKE '%bicarbonate%' OR LOWER(label) LIKE '%creatinine%' OR LOWER(label) LIKE '%urea nitrogen%' 
             OR LOWER(label) LIKE '%glucose%' OR LOWER(label) LIKE '%calcium%' OR LOWER(label) LIKE '%magnesium%' 
             OR LOWER(label) LIKE '%phosphate%' OR LOWER(label) LIKE '%anion gap%' OR LOWER(label) LIKE '%osmolality%'
             OR LOWER(label) LIKE '%acetone%' OR LOWER(label) LIKE '%ketone%' THEN 'Electrolytes, Renal & Metabolic'
        
        -- 7. Hepatic & Pancreatic
        WHEN LOWER(label) LIKE '%bilirubin%' OR LOWER(label) LIKE '%aminotransferase%' OR LOWER(label) LIKE '%alkaline phosphatase%' 
             OR LOWER(label) = 'albumin' OR LOWER(label) LIKE '%amylase%' OR LOWER(label) LIKE '%lipase%' OR LOWER(label) LIKE '%ammonia%' THEN 'Hepatic & Pancreatic'
        
        -- 8. Immunology, Serology & Protein Electrophoresis
        WHEN LOWER(label) LIKE '%immunoglobulin%' OR LOWER(label) LIKE '%complement%' OR LOWER(label) LIKE '%hepatitis%' 
             OR LOWER(label) LIKE '%hiv%' OR LOWER(label) LIKE '%antibody%' OR LOWER(label) LIKE '%antigen%' 
             OR LOWER(label) LIKE '%c-reactive protein%' OR LOWER(label) LIKE '%rheumatoid%' OR LOWER(label) LIKE '%ana%' 
             OR LOWER(label) IN ('kappa', 'lambda') OR LOWER(label) LIKE '%anti-%' OR LOWER(label) LIKE '%protein electrophoresis%' THEN 'Immunology & Serology'
        
        -- 9. Endocrinology, Diabetes & Vitamins
        WHEN LOWER(label) LIKE '%thyroid%' OR LOWER(label) LIKE '%tsh%' OR LOWER(label) LIKE '%cortisol%' 
             OR LOWER(label) LIKE '%parathyroid%' OR LOWER(label) LIKE '%insulin%' OR LOWER(label) LIKE '%a1c%' 
             OR LOWER(label) LIKE '%vitamin%' OR LOWER(label) LIKE '%folate%' OR LOWER(label) LIKE '%ferritin%' 
             OR LOWER(label) LIKE '%iron%' OR LOWER(label) LIKE '%transferrin%' THEN 'Endocrinology, Diabetes & Nutrition'
        
        -- 10. Toxicology & Therapeutic Drug Monitoring (TDM)
        WHEN LOWER(label) LIKE '%vancomycin%' OR LOWER(label) LIKE '%gentamicin%' OR LOWER(label) LIKE '%amikacin%' 
             OR LOWER(label) LIKE '%digoxin%' OR LOWER(label) LIKE '%phenytoin%' OR LOWER(label) LIKE '%lithium%' 
             OR LOWER(label) LIKE '%ethanol%' OR LOWER(label) LIKE '%acetaminophen%' OR LOWER(label) LIKE '%salicylate%' 
             OR LOWER(label) LIKE '%toxicology%' OR LOWER(label) LIKE '%drug%' THEN 'Toxicology & Drug Monitoring (TDM)'
        
        -- 11. Lipids
        WHEN LOWER(label) LIKE '%cholesterol%' OR LOWER(label) LIKE '%triglycerides%' OR LOWER(label) LIKE '%hdl%' OR LOWER(label) LIKE '%ldl%' THEN 'Lipid Panel'
        
        -- 12. Blood Gas
        WHEN category = 'Blood Gas' THEN 'Blood Gas & Acid-Base'
        
        -- 13. Clean Departmental Fallback (Zero vague "Other" bucket!)
        WHEN category = 'Hematology' THEN 'Specialty Hematology'
        ELSE 'Specialty Chemistry'
    END AS clinical_panel
FROM d_labitems
-- Keep ONLY active prescribed diagnostic assays & exclude non-test LIS operational entries
WHERE itemid IN (SELECT DISTINCT itemid FROM labevents)
  AND itemid NOT IN (
      50800, 50807, 50812, 50827, 50828, 
      50887, 50919, 50932, 50933, 50955, 
      50979, 51103, 51236, 51523
  )
  AND LOWER(label) NOT LIKE '%hold%'
  AND LOWER(label) NOT LIKE '%comment%';


-- ============================================================================
-- VIEW 4: fact_labevents
-- PURPOSE: Verified diagnostic lab results only (excludes non-assay LIS metadata)
-- ============================================================================
CREATE OR REPLACE VIEW fact_labevents AS
SELECT 
    l.row_id AS labevent_id,
    l.subject_id,
    COALESCE(l.hadm_id, -1) AS hadm_id,
    l.itemid,
    l.charttime,
    DATE(l.charttime) AS chart_date,
    HOUR(l.charttime) AS chart_hour,
    CASE 
        WHEN HOUR(l.charttime) BETWEEN 7 AND 14 THEN 'Day Shift (07:00-14:59)'
        WHEN HOUR(l.charttime) BETWEEN 15 AND 22 THEN 'Evening Shift (15:00-22:59)'
        ELSE 'Night Shift (23:00-06:59)'
    END AS lab_shift,
    ROUND(TIMESTAMPDIFF(MINUTE, a.admittime, l.charttime) / 60.0, 2) AS hours_since_admit,
    l.value AS result_text,
    l.valuenum AS result_numeric,
    l.valueuom AS unit,
    COALESCE(NULLIF(TRIM(l.flag), ''), 'normal') AS result_status,
    CASE 
        WHEN LOWER(d.test_name) = 'potassium' AND (l.valuenum < 2.8 OR l.valuenum > 6.2) THEN 1
        WHEN LOWER(d.test_name) = 'sodium' AND (l.valuenum < 120 OR l.valuenum > 160) THEN 1
        WHEN LOWER(d.test_name) = 'glucose' AND (l.valuenum < 45 OR l.valuenum > 450) THEN 1
        WHEN LOWER(d.test_name) = 'hemoglobin' AND l.valuenum < 7.0 THEN 1
        WHEN LOWER(d.test_name) = 'platelet count' AND (l.valuenum < 20 OR l.valuenum > 1000) THEN 1
        WHEN LOWER(d.test_name) = 'white blood cells' AND (l.valuenum < 2.0 OR l.valuenum > 30.0) THEN 1
        WHEN LOWER(d.test_name) LIKE '%lactate%' AND l.valuenum > 4.0 THEN 1
        WHEN LOWER(d.test_name) = 'creatinine' AND l.valuenum > 4.0 THEN 1
        WHEN LOWER(d.test_name) = 'inr(pt)' AND l.valuenum > 5.0 THEN 1
        ELSE 0
    END AS is_critical_panic
FROM labevents l
INNER JOIN dim_labitems d ON l.itemid = d.itemid
LEFT JOIN admissions a ON l.hadm_id = a.hadm_id;
