import requests

BASE_URL = "http://localhost:3000"
TIMEOUT = 30

# Credentials for patient user as provided
PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"

def role_based_access_control_enforces_permissions():
    # 1) Access protected route without token -> 401 Unauthorized
    admin_users_url = f"{BASE_URL}/api/admin/users"
    resp_no_token = requests.get(admin_users_url, timeout=TIMEOUT)
    assert resp_no_token.status_code == 401, f"Expected 401 without token, got {resp_no_token.status_code}"

    # 2) Login as patient to get token
    login_url = f"{BASE_URL}/api/auth/login"
    # Per instructions, patient logins must NOT send Origin or Referer headers
    login_payload = {
        "email": PATIENT_EMAIL,
        "password": PATIENT_PASSWORD
    }
    resp_login = requests.post(login_url, json=login_payload, timeout=TIMEOUT)
    assert resp_login.status_code == 200, f"Login failed for patient with status {resp_login.status_code}"
    login_data = resp_login.json()
    access_token = login_data.get("accessToken")
    user = login_data.get("user", {})
    user_role = user.get("role")
    assert access_token is not None, "No accessToken in login response"
    assert user_role == "patient", f"Expected role 'patient', got {user_role}"

    headers_auth = {
        "Authorization": f"Bearer {access_token}"
    }

    # 3) Access admin route with patient token -> 403 Forbidden
    resp_admin_with_patient = requests.get(admin_users_url, headers=headers_auth, timeout=TIMEOUT)
    assert resp_admin_with_patient.status_code == 403, f"Expected 403 for patient accessing admin route, got {resp_admin_with_patient.status_code}"

role_based_access_control_enforces_permissions()