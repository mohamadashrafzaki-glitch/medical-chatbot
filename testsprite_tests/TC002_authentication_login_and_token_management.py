import requests
from requests.exceptions import RequestException

BASE_URL = "http://localhost:3000"
LOGIN_ENDPOINT = "/api/auth/login"
REFRESH_ENDPOINT = "/api/auth/refresh"
LOGOUT_ENDPOINT = "/api/auth/logout"

LOCKOUT_EMAIL = "lockout-burner.e2e@medime.dev"
LOCKOUT_CORRECT_PASSWORD = "TestPass!@#123"
VALID_EMAIL = "patient.e2e@medime.dev"
VALID_PASSWORD = "TestPass!@#123"
INVALID_PASSWORD = "WrongPass!@#123"

TIMEOUT = 30


def test_authentication_login_and_token_management():
    session = requests.Session()
    # Step 1: Test login with valid email and password returns access and refresh tokens
    login_payload = {"email": VALID_EMAIL, "password": VALID_PASSWORD}
    headers = {"Content-Type": "application/json"}
    try:
        # Patient logins must NOT send web-portal Origin/Referer headers
        response = session.post(
            BASE_URL + LOGIN_ENDPOINT, json=login_payload, headers=headers, timeout=TIMEOUT
        )
        assert response.status_code == 200, f"Expected 200 OK login, got {response.status_code}"
        json_data = response.json()
        assert "accessToken" in json_data and isinstance(json_data["accessToken"], str) and json_data["accessToken"]
        assert "refreshToken" in json_data and isinstance(json_data["refreshToken"], str) and json_data["refreshToken"]
        assert "user" in json_data and "id" in json_data["user"] and "role" in json_data["user"]
        access_token = json_data["accessToken"]
        refresh_token = json_data["refreshToken"]
    except (RequestException, AssertionError) as e:
        raise AssertionError(f"Valid login test failed: {e}")

    # Step 2: Verify account locks after 5 failed login attempts with incorrect password for lockout user
    failed_login_payload = {"email": LOCKOUT_EMAIL, "password": INVALID_PASSWORD}
    failed_attempts = 5
    try:
        for attempt in range(failed_attempts):
            resp = session.post(
                BASE_URL + LOGIN_ENDPOINT, json=failed_login_payload, headers=headers, timeout=TIMEOUT
            )
            # Accept 401 or 423 for all attempts
            assert resp.status_code in (401, 423), f"Attempt {attempt+1}: Expected 401 or 423, got {resp.status_code}"
            if attempt == failed_attempts - 1:
                data = resp.json()
                # The response message or error should mention lock or locked
                assert any(
                    word in data.get("message", "").lower() or word in data.get("error", "").lower() for word in ["lock", "locked", "account locked"]
                ), f"Attempt {attempt+1}: Expected lock message, got {data}"
    except (RequestException, AssertionError) as e:
        raise AssertionError(f"Lockout after 5 failed attempts test failed: {e}")

    # Step 3: Test POST /api/auth/refresh with valid refresh token returns new access token
    refresh_headers = {"Content-Type": "application/json"}
    refresh_payload = {"refreshToken": refresh_token}
    try:
        resp = session.post(
            BASE_URL + REFRESH_ENDPOINT, json=refresh_payload, headers=refresh_headers, timeout=TIMEOUT
        )
        assert resp.status_code == 200, f"Expected 200 OK refresh, got {resp.status_code}"
        refresh_response_data = resp.json()
        assert "accessToken" in refresh_response_data and isinstance(refresh_response_data["accessToken"], str) and refresh_response_data["accessToken"]
        # Optionally the refresh token might rotate; if so, can check for refreshToken too
    except (RequestException, AssertionError) as e:
        raise AssertionError(f"Refresh token test failed: {e}")

    # Step 4: Test POST /api/auth/logout invalidates refresh token
    # We use the refresh token to logout
    logout_payload = {"refreshToken": refresh_token}
    try:
        resp = session.post(
            BASE_URL + LOGOUT_ENDPOINT, json=logout_payload, headers={"Content-Type": "application/json", "Authorization": f"Bearer {access_token}"}, timeout=TIMEOUT
        )
        assert resp.status_code == 200, f"Expected 200 OK logout, got {resp.status_code}"
    except (RequestException, AssertionError) as e:
        raise AssertionError(f"Logout test failed: {e}")

    # Step 5: Confirm that the refresh token is invalid after logout by attempting a refresh
    try:
        resp = session.post(
            BASE_URL + REFRESH_ENDPOINT, json=refresh_payload, headers={"Content-Type": "application/json"}, timeout=TIMEOUT
        )
        # After logout, the refresh token should be invalid, expect 401 or 400 error
        assert resp.status_code in (401, 400), f"Expected 401 or 400 for refresh token after logout, got {resp.status_code}"
    except (RequestException, AssertionError) as e:
        raise AssertionError(f"Refresh with invalidated token after logout test failed: {e}")


test_authentication_login_and_token_management()
