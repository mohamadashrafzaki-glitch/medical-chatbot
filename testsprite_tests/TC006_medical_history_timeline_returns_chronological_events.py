import requests
from datetime import datetime
import sys

BASE_URL = "http://localhost:3000"
PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"
TIMEOUT = 30

def test_medical_history_timeline_returns_chronological_events():
    session = requests.Session()
    try:
        # Authenticate as patient to get access token
        login_resp = session.post(
            f"{BASE_URL}/api/auth/login",
            json={"email": PATIENT_EMAIL, "password": PATIENT_PASSWORD},
            timeout=TIMEOUT,
        )
        assert login_resp.status_code == 200, f"Login failed: {login_resp.text}"
        tokens = login_resp.json()
        access_token = tokens.get("accessToken")
        assert access_token, "No accessToken in login response"

        headers = {
            "Authorization": f"Bearer {access_token}"
        }

        # Get medical history timeline
        mh_resp = session.get(f"{BASE_URL}/api/medical-history", headers=headers, timeout=TIMEOUT)
        assert mh_resp.status_code == 200, f"GET /api/medical-history failed: {mh_resp.text}"
        
        resp_json = mh_resp.json()
        if isinstance(resp_json, list):
            events = resp_json
        elif isinstance(resp_json, dict) and "data" in resp_json and isinstance(resp_json["data"], list):
            events = resp_json["data"]
        else:
            assert False, "Medical history response is not a list or does not contain 'data' list"

        # Verify each event has required keys and types
        allowed_event_types = {"appointment", "lab_result", "referral", "prescription", "followup"}
        timestamps = []
        for ev in events:
            # Check event type
            etype = ev.get("eventType") or ev.get("type") # possible naming variations
            assert etype in allowed_event_types, f"Unexpected event type: {etype}"
            # Check event has timestamp that can parse to datetime
            timestamp = ev.get("timestamp") or ev.get("date") or ev.get("eventDate")
            assert timestamp, "Event missing timestamp"
            try:
                # ISO 8601 format expected
                dt = datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
            except Exception as e:
                assert False, f"Invalid timestamp format {timestamp}: {e}"
            timestamps.append(dt)
            # Confirm event contains at least one identifying field to denote content
            assert any(key in ev for key in ["id", "appointmentId", "labResultId", "referralId", "prescriptionId", "followupId", "description", "notes"]), "Event missing identifying fields"

        # Verify timestamps are sorted ascending and immutable timeline (no future events)
        assert timestamps == sorted(timestamps), "Events are not in chronological order"
        now = datetime.utcnow()
        for ts in timestamps:
            assert ts <= now, f"Event timestamp {ts} is in the future"

    except requests.RequestException as e:
        assert False, f"HTTP request failed: {e}"
    except AssertionError as e:
        raise
    except Exception as e:
        raise AssertionError(f"Unexpected error: {e}")
    finally:
        session.close()

test_medical_history_timeline_returns_chronological_events()
