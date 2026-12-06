-- Create the Table 
DROP TABLE IF EXISTS public.healthcare_fraud_detection;

CREATE TABLE public.healthcare_fraud_detection (
    provider_id VARCHAR(20),
    claim_id VARCHAR(20) PRIMARY KEY,
    patient_age INTEGER,
    patient_gender VARCHAR(20),
    diagnosis_code VARCHAR(20),
    procedure_code VARCHAR(20),
    claim_amount NUMERIC(12,2),
    approved_amount NUMERIC(12,2),
    insurance_type VARCHAR(30),
    claim_submission_date DATE,
    days_between_service_and_claim INTEGER,
    number_of_claims_per_provider_monthly INTEGER,
    provider_specialty VARCHAR(100),
    patient_state VARCHAR(10),
    claim_status VARCHAR(30),
    is_fraud INTEGER,
    length_of_stay INTEGER,
    visit_type VARCHAR(30),
    chronic_condition_flag INTEGER,
    prior_visits_12m NUMERIC(10,2),

    CONSTRAINT chk_is_fraud
        CHECK (is_fraud IN (0,1)),

    CONSTRAINT chk_chronic_flag
        CHECK (chronic_condition_flag IN (0,1)),

    CONSTRAINT chk_claim_amount
        CHECK (claim_amount >= 0),

    CONSTRAINT chk_approved_amount
        CHECK (approved_amount >= 0)
);

-- import the csv 
COPY public.healthcare_fraud_detection
FROM 'C:\Project_Dataset\MedicalHealthcare Industry\Healthcare Fraud Detection.csv'
WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ',',
    ENCODING 'UTF8'
); 
-- checking the dataset  
select * from public.healthcare_fraud_detection;

SELECT *
FROM public.healthcare_fraud_detection
LIMIT 10;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT claim_id) AS unique_claims,
    COUNT(DISTINCT provider_id) AS unique_providers
FROM public.healthcare_fraud_detection;

-- checking duplicate claim IDS 
SELECT
    claim_id,
    COUNT(*) AS occurrence_count
FROM public.healthcare_fraud_detection
GROUP BY claim_id
HAVING COUNT(*) > 1;

-- checking the missing values
SELECT
    COUNT(*) FILTER (WHERE provider_id IS NULL) AS missing_provider_id,
    COUNT(*) FILTER (WHERE claim_id IS NULL) AS missing_claim_id,
    COUNT(*) FILTER (WHERE insurance_type IS NULL) AS missing_insurance_type,
    COUNT(*) FILTER (WHERE provider_specialty IS NULL) AS missing_specialty,
    COUNT(*) FILTER (WHERE prior_visits_12m IS NULL) AS missing_prior_visits
FROM public.healthcare_fraud_detection;

-- Replace missing categorical values
UPDATE public.healthcare_fraud_detection
SET insurance_type = 'Unknown'
WHERE insurance_type IS NULL
   OR TRIM(insurance_type) = '';

UPDATE public.healthcare_fraud_detection
SET provider_specialty = 'Unknown'
WHERE provider_specialty IS NULL
   OR TRIM(provider_specialty) = '';
   
-- Updateing the values
UPDATE public.healthcare_fraud_detection
SET prior_visits_12m = (
    SELECT PERCENTILE_CONT(0.5)
           WITHIN GROUP (ORDER BY prior_visits_12m)
    FROM public.healthcare_fraud_detection
    WHERE prior_visits_12m IS NOT NULL
)
WHERE prior_visits_12m IS NULL;   

-- Analysis queries 
-- main fraud kpis 
SELECT
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    COUNT(*) - SUM(is_fraud) AS non_fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS total_claim_amount,
    ROUND(SUM(approved_amount), 2) AS total_approved_amount,
    ROUND(SUM(claim_amount - approved_amount), 2)
        AS total_unapproved_amount
FROM public.healthcare_fraud_detection;

-- fraud and non-fraud comparison 
SELECT
    CASE
        WHEN is_fraud = 1 THEN 'Fraud'
        ELSE 'Non-Fraud'
    END AS fraud_category,
    COUNT(*) AS total_claims,
    ROUND(AVG(claim_amount), 2) AS average_claim_amount,
    ROUND(AVG(approved_amount), 2) AS average_approved_amount,
    ROUND(AVG(days_between_service_and_claim), 2)
        AS average_submission_delay,
    ROUND(AVG(number_of_claims_per_provider_monthly), 2)
        AS average_monthly_provider_claims
FROM public.healthcare_fraud_detection
GROUP BY is_fraud
ORDER BY is_fraud DESC;

-- Fraud by provider
SELECT
    provider_id,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS total_claim_amount,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN claim_amount ELSE 0 END),
        2
    ) AS suspected_fraud_amount,
    ROUND(AVG(claim_amount), 2) AS average_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY provider_id
HAVING COUNT(*) >= 10
ORDER BY fraud_rate_percent DESC, fraud_claims DESC
LIMIT 15;

-- Fraud by specialty 
SELECT
    COALESCE(provider_specialty, 'Unknown') AS provider_specialty,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS claim_amount
FROM public.healthcare_fraud_detection
GROUP BY COALESCE(provider_specialty, 'Unknown')
ORDER BY fraud_rate_percent DESC;

-- Fraud by insurance type
SELECT
    COALESCE(insurance_type, 'Unknown') AS insurance_type,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS total_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY COALESCE(insurance_type, 'Unknown')
ORDER BY fraud_rate_percent DESC;

-- Fraud by state
SELECT
    patient_state,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN claim_amount ELSE 0 END),
        2
    ) AS suspected_fraud_amount
FROM public.healthcare_fraud_detection
GROUP BY patient_state
ORDER BY fraud_rate_percent DESC;

-- Fraud by claim status
SELECT
    claim_status,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(AVG(claim_amount), 2) AS average_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY claim_status
ORDER BY fraud_rate_percent DESC;

-- Fraud by visit type
SELECT
    visit_type,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS total_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY visit_type
ORDER BY fraud_rate_percent DESC;

-- Fraud by diagnosis and procedure
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(AVG(claim_amount), 2) AS average_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY diagnosis_code, procedure_code
HAVING COUNT(*) >= 10
ORDER BY fraud_rate_percent DESC, fraud_claims DESC;

-- Fraud by age group
SELECT
    CASE
        WHEN patient_age < 18 THEN '0-17'
        WHEN patient_age BETWEEN 18 AND 29 THEN '18-29'
        WHEN patient_age BETWEEN 30 AND 44 THEN '30-44'
        WHEN patient_age BETWEEN 45 AND 59 THEN '45-59'
        WHEN patient_age BETWEEN 60 AND 74 THEN '60-74'
        ELSE '75+'
    END AS age_group,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(AVG(claim_amount), 2) AS average_claim_amount
FROM public.healthcare_fraud_detection
GROUP BY age_group
ORDER BY age_group;

-- Fraud by submission-delay group 
SELECT
    CASE
        WHEN days_between_service_and_claim <= 7 THEN '0-7 Days'
        WHEN days_between_service_and_claim <= 14 THEN '8-14 Days'
        WHEN days_between_service_and_claim <= 30 THEN '15-30 Days'
        ELSE '31+ Days'
    END AS delay_group,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent
FROM public.healthcare_fraud_detection
GROUP BY delay_group
ORDER BY MIN(days_between_service_and_claim);

-- Monthly fraud trend
SELECT
    DATE_TRUNC('month', claim_submission_date)::DATE AS claim_month,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    ROUND(
        100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0),
        2
    ) AS fraud_rate_percent,
    ROUND(SUM(claim_amount), 2) AS claim_amount,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN claim_amount ELSE 0 END),
        2
    ) AS suspected_fraud_amount
FROM public.healthcare_fraud_detection
GROUP BY DATE_TRUNC('month', claim_submission_date)
ORDER BY claim_month;

-- Create a provider risk view
CREATE OR REPLACE VIEW public.provider_fraud_risk AS
SELECT
    provider_id,
    COUNT(*) AS total_claims,
    SUM(is_fraud) AS fraud_claims,
    100.0 * SUM(is_fraud) / NULLIF(COUNT(*), 0)
        AS fraud_rate_percent,
    AVG(claim_amount) AS average_claim_amount,
    SUM(CASE WHEN is_fraud = 1 THEN claim_amount ELSE 0 END)
        AS suspected_fraud_amount,
    AVG(days_between_service_and_claim)
        AS average_submission_delay,
    CASE
        WHEN COUNT(*) >= 10
             AND 100.0 * SUM(is_fraud) / COUNT(*) >= 20
            THEN 'High Risk'
        WHEN COUNT(*) >= 10
             AND 100.0 * SUM(is_fraud) / COUNT(*) >= 10
            THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS provider_risk_category
FROM public.healthcare_fraud_detection
GROUP BY provider_id;

