import requests

BASE_URL = "http://localhost:3000"
PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"
TIMEOUT = 30


def test_doctorbot_triage_chat_returns_structured_response():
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
        assert access_token is not None, "No accessToken in login response"

        headers = {"Authorization": f"Bearer {access_token}"}

        # POST /api/chat with a symptom message to get triage response
        chat_payload = {
            "messages": [
                {
                    "role": "user",
                    "content": "I have a severe headache and blurred vision."
                }
            ]
        }
        chat_resp = session.post(
            f"{BASE_URL}/api/chat",
            json=chat_payload,
            headers=headers,
            timeout=TIMEOUT,
        )
        assert chat_resp.status_code == 200, f"POST /api/chat failed: {chat_resp.text}"
        chat_data = chat_resp.json()
        # Verify structured response keys exist and are non-empty
        assert isinstance(chat_data, dict), f"Expected JSON object, got: {chat_data}"
        assert "likelyDifferentials" in chat_data, "Response missing 'likelyDifferentials'"
        assert isinstance(chat_data["likelyDifferentials"], list), "'likelyDifferentials' not a list"
        assert len(chat_data["likelyDifferentials"]) > 0, "'likelyDifferentials' is empty"
        assert "specialtyGuidance" in chat_data, "Response missing 'specialtyGuidance'"
        assert isinstance(chat_data["specialtyGuidance"], str), "'specialtyGuidance' not a string"
        assert chat_data["specialtyGuidance"].strip() != "", "'specialtyGuidance' is empty"
        assert "bookingSignals" in chat_data, "Response missing 'bookingSignals'"
        assert isinstance(chat_data["bookingSignals"], dict), "'bookingSignals' not an object"

        # GET /api/chat/ai-health to get triage router service health status
        health_resp = session.get(
            f"{BASE_URL}/api/chat/ai-health",
            headers=headers,
            timeout=TIMEOUT,
        )
        assert health_resp.status_code == 200, f"GET /api/chat/ai-health failed: {health_resp.text}"
        health_data = health_resp.json()
        assert isinstance(health_data, dict), f"Expected JSON object, got: {health_data}"
        # Basic health keys to check presence
        assert "status" in health_data, "Health response missing 'status'"
        assert isinstance(health_data["status"], str), "'status' in health response not a string"
        assert health_data["status"].lower() in ("ok", "healthy", "running"), "Unexpected health status value"
        # Optionally verify presence of timestamp or version if available
        # (Not required by PRD but typical)
    finally:
        session.close()


test_doctorbot_triage_chat_returns_structured_response()