-- ============================================================================
-- FILE: 01_staging_raw_tables.sql
-- PURPOSE: Clean up obsolete staging tables, enforce strict clinical data types
--          (DATETIME, INT, DOUBLE), and apply Primary/Foreign Keys & Indexes.
-- ============================================================================

-- 2. OPTIMIZE PATIENTS 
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