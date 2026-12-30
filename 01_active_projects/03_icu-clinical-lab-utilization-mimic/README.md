# ICU Clinical Lab Utilization (MIMIC)

# Clinical Laboratory Operations, Diagnostic Stewardship & Critical Biomarker Analytics (MIMIC-III)

![Tech Stack](https://shields.io)
![Python](https://shields.io)
![BI](https://shields.io)
![Domain](https://shields.io)

## 1. Executive Summary & Clinical Objective
Clinical laboratories drive up to 70% of inpatient medical decisions, yet ICU laboratory workflows frequently suffer from overnight phlebotomy bottlenecks, standing-order overutilization, and delayed recognition of multi-organ biomarker deterioration.

Leveraging **Medical Laboratory Technologist (MLT) & Laboratory Information System (LIS)** domain expertise, this end-to-end healthcare analytics project transforms raw **MIMIC-III Clinical Database** records into a BI-ready Star Schema to evaluate:
1. **Laboratory Workload & Shift Demand:** Hourly/shift phlebotomy surges and critical panic callout distribution.
2. **STAT Turnaround & Clinical Onset Timing:** ED pre-admission STAT draws vs. secondary ICU deterioration.
3. **Diagnostic Stewardship & Reagent Waste:** Specimen-level 24-hour repeat testing following normal baseline panels.
4. **Biomarker Escalation & Outcomes:** How recurrent, multi-system critical panic values predict Length of Stay (LOS) and inpatient mortality.

---

## 2. Dataset & Star Schema Data Engineering
* **Source Dataset:** MIMIC-III Clinical Database Demo (`100` ICU patients, `129` hospital admissions, `753` raw catalog items, `76,074` raw lab events).
* **Secure Python ETL (`import_mimic.py`):** Chunked (`50,000` rows/batch) SQLAlchemy/PyMySQL ingestion pipeline loading credentials via OS environment variables (`os.getenv`) with zero hardcoded secrets.
* **Relational Staging (`01_staging_raw_tables.sql`):** Enforced strict `DATETIME`, `INT`, and `DOUBLE` data types with Primary/Foreign Keys and composite performance indexes.
* **BI Star Schema Views (`02_star_schema_etl.sql`):**
  * `dim_patients` (`100` rows): Normalized HIPAA `>89` year shifted birthdates (`300+` years) to `90+` per PhysioNet guidelines.
  * `dim_admissions` (`130` rows): Engineered `los_days`, `ed_boarding_hours`, and a synthetic `-1` (`OUTPATIENT / PRE-ADMIT`) record to eliminate `(Blank)` slicers in Power BI.
  * `dim_labitems` (`426` active diagnostic assays): Filtered out `14` non-diagnostic LIS operational `itemids` (`2,437` rows of tube holds such as *Red Top Hold*, *EDTA Hold*, ventilator settings, and specimen comments) and mapped active assays into **15 clinical laboratory panels**.
  * `fact_labevents` (`73,637` verified diagnostic results): Classified hospital shifts (`Day`, `Evening`, `Night`), calculated `hours_since_admit`, standardized `result_status` (`normal` vs. `abnormal`), and engineered MLT critical panic flags (`is_critical_panic = 1`).

---

## 3. Key Analytical Findings (`04_clinical_lab_analysis.sql`)

### A. Overnight Pre-Rounds Surge & Critical Panic Burden
* **Night Shift Dominance:** The Night Shift (`23:00–06:59`) absorbs **52.62% (`38,750` tests)** of total laboratory volume and **575 critical panic callouts** (`41.37%` abnormal rate), driven by **03:00–06:30 AM ICU pre-rounds phlebotomy sweeps**.
* **Top Critical Panic Drivers (`666` total panic events):** Led by **Creatinine** (`175` panics), **WBC** (`151` panics), and **Blood Lactate** (`150` panics out of `578` draws — a **25.95% panic rate**).

### B. ED Pre-Admission STAT Testing vs. Secondary ICU Onset
* **Pre-Registration STAT Workups:** Expanding the time-to-first-abnormal window to `-6.0 hours` pre-admission proved that acute STAT panels are drawn in the Emergency Department *before* formal inpatient bed registration (median `-2.13 hrs` for Electrolytes, `-1.40 hrs` for Lactate, `-0.52 hrs` for Cardiac Biomarkers).
* **Secondary ICU Deterioration:** Late-onset abnormalities (`>6 hrs` post-admission, representing `22.2%–31.3%` of cases) reflect hospital-acquired complications and carry elevated mortality (**39.6%** in Blood Gas & Acid-Base).

### C. Specimen-Level Diagnostic Stewardship (`LAG()` Window Analysis)
Evaluating physical blood-draw events within `≤24 hours` (`hadm_id <> -1`) reveals distinct utilization patterns across core ICU panels:

| Clinical Panel | Total Repeat Draws | Repeats ≤24h | ≤24h Repeat Rate | ≤24h Repeats After All-Normal Panel | True Low-Value Repeat Share |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Electrolytes, Renal & Metabolic** | 2,732 | 2,139 | 78.3% | 266 | **12.4%** |
| **Hematology (CBC & Morphology)** | 2,211 | 1,509 | 68.3% | 35 | **2.3%** |
| **Blood Gas & Acid-Base** | 1,217 | 1,132 | 93.0% | 239 | **21.1%** |
| **Coagulation & Hemostasis** | 1,039 | 562 | 54.1% | 109 | **19.4%** |
| **Hepatic & Pancreatic** | 591 | 326 | 55.2% | 42 | **12.9%** |

* **Actionable Stewardship Opportunity:** While **97.7%** of rapid repeat CBC draws are clinically justified by a prior abnormal parameter, **21.1% (`239` syringes)** of rapid Blood Gas repeats and **19.4% (`109` draws)** of Coagulation repeats occur within 24 hours of a **100% normal panel**, highlighting opportunities for respiratory protocol optimization and reflex-testing rules.

### D. Critical Biomarker Escalation & Mortality Trajectory
Across all `129` inpatient admissions (`100%` had at least one abnormal lab result), patient mortality more than **triples** and average LOS **doubles** when critical panic values escalate across multiple organ systems:

| Clinical Severity Tier | Admissions | Cohort Share | Avg Labs / Stay | Avg Distinct Panic Assays | Avg LOS (Days) | Inpatient Deaths | Mortality Rate |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **2. Non-Critical Abnormal Only** | 68 | 52.7% | 286 | 0.0 | 7.8 | 12 | **17.6%** |
| **3. Acute Panic Alert (1–2 Panics)** | 35 | 27.1% | 357 | 1.2 | 7.5 | 13 | **37.1%** |
| **4. Severe Multi-Panic Crisis (3+ Panics)** | 26 | 20.2% | 1,059 | 2.7 | 15.9 | 15 | **57.7%** |

---

## 4. Clinical & Data Engineering Audits (Domain QA)
Applying MLT/LIS domain validation prevented four major analytical pitfalls common in raw EHR/MIMIC-III analyses:

1. **LIS Operational Tube-Hold Purging:** Raw `LABEVENTS` includes non-diagnostic phlebotomy holds (*Blue Top Hold*, *EDTA Hold*) and specimen comments (`2,437` rows). Purging these in `dim_labitems` prevented artificial inflation of turnaround times and false-normal test counts.
2. **Exact Assay Matching on Critical Panic Rules:** Used strict `LOWER(d.test_name) = 'lactate'` matching rather than wildcard `LIKE '%lactate%'` to prevent **Lactate Dehydrogenase (LDH)** enzymatic results from triggering false-positive septic shock/lactic acidosis panic alerts.
3. **Panel-Bundling Bias Correction in Repeat Testing:** Naive analyte-level `LAG()` partitioning inflated low-value repeat rates by up to **17x** (e.g., `41.1%` vs. `2.3%` for CBC; `61.0%` vs. `12.4%` for Electrolytes) because ordering a single BMP or CBC logs 7–10 normal parameters alongside 1 abnormal target. Deduplicating by specimen draw timestamp (`charttime`) isolated true tube/cartridge waste.
4. **LOINC Interoperability & Cohort Mortality Validation (`03_data_validation_eda.sql`):** Verified **100.0%** order-level LOINC coverage on Electrolytes & CBCs vs. **76.9%** assay coverage on Coagulation, and confirmed that `100%` of MIMIC-III Demo patients carry historical post-discharge `dod` values—requiring encounter-level `hospital_expire_flag` (`31.0%` baseline mortality) rather than patient-level `expire_flag`.

---

## 5. Repository Structure
```text
├── data/                       # Source MIMIC-III Demo CSV files (excluded via .gitignore)
├── sql/
│   ├── 01_staging_raw_tables.sql      # Schema DDL, type casting, PK/FK constraints & indexes
│   ├── 02_star_schema_etl.sql         # BI Star Schema Views & MLT clinical panel/panic logic
│   ├── 03_data_validation_eda.sql     # LOINC audit, care-setting split & mortality baseline
│   └── 04_clinical_lab_analysis.sql   # Shift workload, ED onset, LAG() stewardship & escalation
├── src/
│   └── import_mimic.py                # Secure chunked SQLAlchemy loader (env-var credentials)
├── powerbi/
│   └── MIMIC_Lab_Analytics.pbix       # 3-Page Star Schema Executive & Clinical Lab Dashboard
└── README.md
```

---

## 6. Power BI Dashboard Architecture (3-Page Executive Report)
* **Page 1 — Laboratory Operations & Shift Demand:** Total diagnostic volume (`73.6K`), critical panic KPI cards, 24-hour phlebotomy arrival heatmap, and shift-level workload distribution.
![Page 1](assets/screenshots/page1_operations.PNG)
* **Page 2 — Diagnostic Stewardship & STAT Turnaround:** ED pre-admission vs. ICU onset timeline, specimen-level `≤24h` low-value repeat matrix by clinical panel, and LOINC interoperability coverage.
![Page 2](assets/screenshots/page2_stewardship.png)
* **Page 3 — Critical Biomarker Escalation & Patient Outcomes:** Mortality & LOS escalation by clinical severity tier, top critical panic biomarkers (`Creatinine`, `WBC`, `Lactate`), and drill-through patient lab trajectories.
![Page 3](assets/screenshots/page3_outcomes.png)
