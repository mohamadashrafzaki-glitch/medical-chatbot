-- 034_doctor_reviews.sql
ALTER TABLE doctors ADD COLUMN IF NOT EXISTS review_count INT NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS doctor_reviews (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    appointment_id UUID        UNIQUE NOT NULL REFERENCES appointments(id),
    patient_id     UUID        NOT NULL REFERENCES users(id),
    doctor_id      UUID        NOT NULL REFERENCES doctors(id),
    rating         SMALLINT    NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment        TEXT        CHECK (length(comment) <= 500),
    is_visible     BOOLEAN     NOT NULL DEFAULT true,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_doctor_reviews_doctor_visible
    ON doctor_reviews (doctor_id, created_at DESC)
    WHERE is_visible = true;
