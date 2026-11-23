# 🏥 Healthcare Clinical & Financial Analytics: End-to-End Portfolio Project

An end-to-end healthcare data analytics project combining **MySQL** (data auditing, schema mapping, and exploratory data analysis) with **Power BI** (interactive executive storytelling and DAX metric reconciliation) across **55,500+ patient admissions**.

---

## 📊 Executive Dashboard Preview

### 1. Executive Overview — Payer Parity & Facility Financial Intensity
![Executive Overview](03_powerbi_dashboard/dashboards/01_executive_overview.PNG)

### 2. Clinical Operations — Risk Stratification & Formulary Velocity
![Clinical Operations](03_powerbi_dashboard/dashboards/02_clinical_operations.PNG)

### 3. Financial Root-Cause Analysis — The Asthma vs. Alzheimer's Paradox
![Financial Root-Cause](03_powerbi_dashboard/dashboards/03_financial_root_cause.PNG)

---

## 🔍 Core Analytical Discoveries & Business Recommendations

### 1. The Asthma vs. Alzheimer's Paradox (Acuity vs. Occupancy)
* **Finding:** **Cancer** ranks #1 across both total revenue and daily financial intensity. However, **Alzheimer's** ranks #3 in total billing solely due to a **54.6-day average Length of Stay (LOS)**—dropping to #7 in real daily intensity. Conversely, **Asthma** ranks #2 in daily financial intensity despite a rapid **3.5-day average LOS**, driven by high upfront emergency respiratory interventions.
* **Recommendation:** Transition long-stay Alzheimer's patients into lower-cost geriatric step-down units to free up acute inpatient beds, while auditing upfront ER diagnostic workflows for short-stay respiratory admissions.

### 2. Clinical Risk Stratification
* **Finding:** Using a custom patient-profiling matrix (`test_results` × `length_of_stay`), **Acute / Severe cases** drive **~50%** of all admissions for **Cancer (50.46%)**, **Alzheimer's (50.44%)**, and **Heart Disease (50.36%)**, whereas **Flu** leads **Symptomatic / Acute Preventative Care** at **37.58%**.
* **Recommendation:** Separate long-term chronic/geriatric bed capacity from acute emergency pathways to prevent inpatient bottlenecks.

### 3. Medication Formulary Standardization (Zero-Risk Cost Savings)
* **Finding:** Across all medical conditions, prescribed medications demonstrate virtually identical clinical recovery velocity (**0.0 to 0.8 days** variance in average LOS).
* **Recommendation:** Cross-reference therapeutically equivalent medications against unit procurement pricing to standardize hospital formularies around the lowest-cost drugs without impacting patient recovery times.

### 4. Payer Parity & Facility Benchmarking
* **Finding:** Revenue is evenly distributed across insurers (~20% share each, led by **Cigna at ~\$244M**). At the facility level, **UChicago Medicine** ranks #1 in daily financial intensity (**\$1,599.38/day**) despite lower total admission volume, reflecting a high-acuity specialty profile.

---

## 🛠️ Tech Stack & Engineering Highlights

* **Database & SQL (`MySQL`):** Data quality auditing, schema normalization, CTEs, window functions (`OVER(PARTITION BY ...)`), and modularized EDA scripts (`03_clinical_analytics_eda.sql`, `04_financial_analytics_eda.sql`).
* **Business Intelligence (`Power BI & DAX`):** Hybrid row-level modeling (`clean_data` grain) paired with dynamic DAX measures (`AVERAGEX`, `DIVIDE`, `SWITCH`).
* **Cross-Platform Metric Reconciliation:** Reconciled aggregate ratio math (`SUM(billing) / SUM(LOS)`) against SQL row-level averages (`AVG(billing / LOS)`) using DAX `AVERAGEX()` to maintain 100% numerical parity between MySQL and Power BI.

---

## 📂 Repository Structure

```text
02_patients_data/
├── README.md
├── 01_workbench_exploration/
│   └── screenshots/
│       ├── data_cleaning.sql
│       ├── data_quality_check.sql
│       └── screenshots/
│           ├── age_boundaries_validation.PNG
│           ├── blood_type_distribution_metrics.PNG
│           ├── check_billing_amount.PNG
│           ├── check_data_type.PNG
│           ├── checking_LOS.PNG
│           ├── clean_data_table.PNG
│           ├── medical_condition.PNG
│           ├── medical_condition_typos_detected.PNG
│           ├── multi_check_for_empty_null_values.PNG
│           ├── overview.PNG
│           ├── type_integrity_fixed.PNG
│           └── typos_fixed.PNG
├── 02_vscode_analytics/
│   ├── scripts/
│   │   ├── clinical_analytics_eda.sql
│   │   └── Financial_analytics_eda.sql
│   └── screenshots/
│       ├── Clinical_risk_trend.PNG
│       ├── Cost_drivers.PNG
│       ├── Hospital_cost_comparaison.PNG
│       ├── Insurance_benchmarking.PNG
│       ├── Most_expensive_medical_condition.PNG
│       ├── Most_expensive_medical_condition_cost_per_day.PNG
│       ├── Treatment_efficiency.PNG
│       └── clinical_trafic_and_capacity.PNG
├── 03_powerbi_dashboard/
│   ├── clean_data.csv
│   ├── my_dashboard.pbix
│   ├── my_dashboard.pdf
│   └── dashboards/
│       ├── 01_executive_overview.PNG
│       ├── 02_clinical_operations.PNG
│       └── 03_financial_root_cause.PNG
└── docs/
    ├── Executive_insights_summary.md
    └── Methodology_and_AI_collaboration.md
```
