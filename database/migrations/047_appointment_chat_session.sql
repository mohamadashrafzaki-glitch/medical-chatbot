ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS chat_session_id UUID REFERENCES chat_sessions(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_appointments_chat_session ON appointments(chat_session_id) WHERE chat_session_id IS NOT NULL;
