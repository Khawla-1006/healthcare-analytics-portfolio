-- ============================================================================
-- FILE: 01_staging_raw_tables.sql
-- PURPOSE: Clean up obsolete staging tables, enforce strict clinical data types
--          (DATETIME, INT, DOUBLE), and apply Primary/Foreign Keys & Indexes.
-- ============================================================================

-- 1. DIMENSION: PATIENTS 
ALTER TABLE patients
    MODIFY COLUMN row_id INT NOT NULL,
    MODIFY COLUMN subject_id INT NOT NULL,
    MODIFY COLUMN gender VARCHAR(10),
    MODIFY COLUMN dob DATETIME NULL,
    MODIFY COLUMN dod DATETIME NULL,
    MODIFY COLUMN dod_hosp DATETIME NULL,
    MODIFY COLUMN dod_ssn DATETIME NULL,
    MODIFY COLUMN expire_flag TINYINT NULL,
    ADD PRIMARY KEY (subject_id),
    ADD UNIQUE INDEX idx_pat_rowid (row_id);

-- 2. DIMENSION: ADMISSIONS 
ALTER TABLE admissions
    MODIFY COLUMN row_id INT NOT NULL,
    MODIFY COLUMN subject_id INT NOT NULL,
    MODIFY COLUMN hadm_id INT NOT NULL,
    MODIFY COLUMN admittime DATETIME NULL,
    MODIFY COLUMN dischtime DATETIME NULL,
    MODIFY COLUMN deathtime DATETIME NULL,
    MODIFY COLUMN admission_type VARCHAR(50),
    MODIFY COLUMN admission_location VARCHAR(100),
    MODIFY COLUMN discharge_location VARCHAR(100),
    MODIFY COLUMN insurance VARCHAR(50),
    MODIFY COLUMN language VARCHAR(50),
    MODIFY COLUMN religion VARCHAR(50),
    MODIFY COLUMN marital_status VARCHAR(50),
    MODIFY COLUMN ethnicity VARCHAR(100),
    MODIFY COLUMN edregtime DATETIME NULL,
    MODIFY COLUMN edouttime DATETIME NULL,
    MODIFY COLUMN diagnosis VARCHAR(255),
    MODIFY COLUMN hospital_expire_flag TINYINT,
    MODIFY COLUMN has_chartevents_data TINYINT,
    ADD PRIMARY KEY (hadm_id),
    ADD UNIQUE INDEX idx_adm_rowid (row_id),
    ADD INDEX idx_adm_subject (subject_id),
    ADD INDEX idx_adm_times (admittime, dischtime),
    ADD CONSTRAINT fk_adm_patient FOREIGN KEY (subject_id) REFERENCES patients(subject_id);

-- 3. DIMENSION: D_LABITEMS: 
ALTER TABLE d_labitems
    MODIFY COLUMN row_id INT NOT NULL,
    MODIFY COLUMN itemid INT NOT NULL,
    MODIFY COLUMN label VARCHAR(255),
    MODIFY COLUMN fluid VARCHAR(100),
    MODIFY COLUMN category VARCHAR(100),
    MODIFY COLUMN loinc_code VARCHAR(50),
    ADD PRIMARY KEY (itemid),
    ADD UNIQUE INDEX idx_labitems_rowid (row_id),
    ADD INDEX idx_labitems_cat (category, fluid),
    ADD INDEX idx_labitems_loinc (loinc_code);

-- 4. DIMENSION : LABEVENTS

ALTER TABLE labevents
    MODIFY COLUMN row_id INT NOT NULL,
    MODIFY COLUMN subject_id INT NOT NULL,
    MODIFY COLUMN hadm_id INT NULL, -- Kept nullable for outpatient/pre-admission draws
    MODIFY COLUMN itemid INT NOT NULL,
    MODIFY COLUMN charttime DATETIME NULL,
    MODIFY COLUMN value VARCHAR(255),
    MODIFY COLUMN valuenum DOUBLE NULL,
    MODIFY COLUMN valueuom VARCHAR(50),
    MODIFY COLUMN flag VARCHAR(50),
    ADD PRIMARY KEY (row_id),
    ADD INDEX idx_lab_subject (subject_id),
    ADD INDEX idx_lab_hadm (hadm_id),
    ADD INDEX idx_lab_item (itemid),
    ADD INDEX idx_lab_charttime (charttime),
    ADD CONSTRAINT fk_lab_patient FOREIGN KEY (subject_id) REFERENCES patients(subject_id),
    ADD CONSTRAINT fk_lab_item FOREIGN KEY (itemid) REFERENCES d_labitems(itemid);