import requests
import json

BASE_URL = "http://localhost:3000"
LOGIN_ENDPOINT = f"{BASE_URL}/api/auth/login"
GDPR_EXPORT_ENDPOINT = f"{BASE_URL}/api/gdpr/export"
GDPR_DELETE_ENDPOINT = f"{BASE_URL}/api/gdpr"

PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"
TIMEOUT = 30

def test_gdpr_compliance_supports_data_export_and_deletion():
    # Step 1: Login as patient to get access token
    login_payload = {
        "email": PATIENT_EMAIL,
        "password": PATIENT_PASSWORD
    }
    login_headers = {
        "Content-Type": "application/json"
    }
    login_resp = requests.post(LOGIN_ENDPOINT, json=login_payload, headers=login_headers, timeout=TIMEOUT)
    assert login_resp.status_code == 200, f"Login failed with status code {login_resp.status_code}"
    login_data = login_resp.json()
    assert "accessToken" in login_data, "accessToken missing in login response"
    access_token = login_data["accessToken"]

    auth_headers = {
        "Authorization": f"Bearer {access_token}"
    }

    # Step 2: Test GET /api/gdpr/export returns complete user data bundle
    export_resp = requests.get(GDPR_EXPORT_ENDPOINT, headers=auth_headers, timeout=TIMEOUT)
    assert export_resp.status_code == 200, f"GDPR export failed with status code {export_resp.status_code}"
    # The data bundle should be JSON object (dict)
    try:
        data_bundle = export_resp.json()
    except json.JSONDecodeError:
        assert False, "GDPR export response is not valid JSON"
    assert isinstance(data_bundle, dict), "GDPR export response is not a JSON object"
    # Check at least user id or email exists in data bundle as a minimal completeness check
    user_info = data_bundle.get("user") or data_bundle.get("profile") or data_bundle.get("account")
    if user_info is None:
        # fallback: check 'id' or 'email' at top level
        assert "id" in data_bundle or "email" in data_bundle, "GDPR export missing user identification info"
    else:
        assert isinstance(user_info, dict), "User profile in GDPR export is not an object"
        assert "email" in user_info or "id" in user_info, "User profile missing email or id"

    # Step 3: Test DELETE /api/gdpr schedules account deletion and returns confirmation
    delete_resp = requests.delete(GDPR_DELETE_ENDPOINT, headers=auth_headers, timeout=TIMEOUT)
    assert delete_resp.status_code in (200, 202, 204), f"GDPR delete request returned unexpected status {delete_resp.status_code}"

    # If body present check confirmation message
    if delete_resp.status_code != 204:
        try:
            delete_data = delete_resp.json()
            # Expect some confirmation message or scheduled flag
            assert isinstance(delete_data, dict), "GDPR delete response is not a JSON object"
            confirm_keys = ["message", "status", "scheduled", "detail"]
            assert any(k in delete_data for k in confirm_keys), "GDPR delete response missing confirmation keys"
        except json.JSONDecodeError:
            # No content or invalid JSON is acceptable if 204
            assert False, "GDPR delete response is not valid JSON"

test_gdpr_compliance_supports_data_export_and_deletion()