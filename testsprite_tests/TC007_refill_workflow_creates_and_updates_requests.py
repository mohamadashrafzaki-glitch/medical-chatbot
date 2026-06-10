import requests
import time

BASE_URL = "http://localhost:3000"
PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"
PHARMACY_EMAIL = "pharmacy.e2e@medime.dev"
PHARMACY_PASSWORD = "TestPass!@#123"
TIMEOUT = 30


def login(email: str, password: str):
    resp = requests.post(
        f"{BASE_URL}/api/auth/login",
        json={"email": email, "password": password},
        timeout=TIMEOUT,
    )
    assert resp.status_code == 200, f"Login failed for {email}, status: {resp.status_code}, body: {resp.text}"
    json_resp = resp.json()
    assert "accessToken" in json_resp and "refreshToken" in json_resp and "user" in json_resp
    return json_resp["accessToken"], json_resp["refreshToken"], json_resp["user"]


def test_refill_workflow_creates_and_updates_requests():
    patient_token, _, patient_user = login(PATIENT_EMAIL, PATIENT_PASSWORD)
    pharmacy_token, _, pharmacy_user = login(PHARMACY_EMAIL, PHARMACY_PASSWORD)

    headers_patient = {"Authorization": f"Bearer {patient_token}"}
    headers_pharmacy = {"Authorization": f"Bearer {pharmacy_token}"}

    refill_request = {
        # Minimal example, adjust fields if API requires more
        "prescriptionId": 1,  # Assuming 1 is a valid prescription for the patient in the test DB
        "requestedQuantity": 30,
        "notes": "Need refill urgently"
    }

    refill_id = None
    try:
        # Create new prescription refill as patient
        resp_create = requests.post(
            f"{BASE_URL}/api/refills",
            headers=headers_patient,
            json=refill_request,
            timeout=TIMEOUT,
        )
        assert resp_create.status_code == 201, f"Refill creation failed: {resp_create.status_code}, {resp_create.text}"
        create_data = resp_create.json()
        assert "id" in create_data, f"Response missing refill id: {create_data}"
        refill_id = create_data["id"]

        # Initial status expected (e.g., "pending" or similar)
        assert create_data.get("status") in ("pending", "requested", None)

        # Pharmacy approves the refill
        approve_payload = {
            "status": "approved",
            "pharmacyNotes": "Refill approved, ready for pickup"
        }
        resp_approve = requests.put(
            f"{BASE_URL}/api/refills/{refill_id}",
            headers=headers_pharmacy,
            json=approve_payload,
            timeout=TIMEOUT,
        )
        assert resp_approve.status_code == 200, f"Refill approve failed: {resp_approve.status_code}, {resp_approve.text}"
        approve_data = resp_approve.json()
        assert approve_data.get("id") == refill_id, f"Approve response refill id mismatch"
        assert approve_data.get("status") == "approved", "Refill status did not update to approved"

        # Confirm the refill status update is reflected when fetched as patient
        # Allow short delay for backend processing / events propagation if needed
        time.sleep(1)

        resp_get_patient = requests.get(
            f"{BASE_URL}/api/refills/{refill_id}",
            headers=headers_patient,
            timeout=TIMEOUT,
        )
        assert resp_get_patient.status_code == 200, f"Patient refill fetch failed after approval"
        get_data = resp_get_patient.json()
        assert get_data.get("status") == "approved", "Patient does not see updated approved status"

        # Pharmacy rejects the refill - create a new refill request first
        refill_request_2 = {
            "prescriptionId": 1,
            "requestedQuantity": 10,
            "notes": "Second refill request to test rejection"
        }
        resp_create_2 = requests.post(
            f"{BASE_URL}/api/refills",
            headers=headers_patient,
            json=refill_request_2,
            timeout=TIMEOUT,
        )
        assert resp_create_2.status_code == 201, f"Second refill creation failed"
        refill_id_2 = resp_create_2.json()["id"]

        # Pharmacy rejects the refill
        reject_payload = {
            "status": "rejected",
            "pharmacyNotes": "Refill rejected due to missing info"
        }
        resp_reject = requests.put(
            f"{BASE_URL}/api/refills/{refill_id_2}",
            headers=headers_pharmacy,
            json=reject_payload,
            timeout=TIMEOUT,
        )
        assert resp_reject.status_code == 200, f"Refill reject failed: {resp_reject.status_code}, {resp_reject.text}"
        reject_data = resp_reject.json()
        assert reject_data.get("status") == "rejected", "Refill status did not update to rejected"

        # Confirm patient sees rejected status
        time.sleep(1)
        resp_get_patient_2 = requests.get(
            f"{BASE_URL}/api/refills/{refill_id_2}",
            headers=headers_patient,
            timeout=TIMEOUT,
        )
        assert resp_get_patient_2.status_code == 200, f"Patient refill fetch failed after rejection"
        get_data_2 = resp_get_patient_2.json()
        assert get_data_2.get("status") == "rejected", "Patient does not see updated rejected status"

        # NOTE: Socket.IO event emission cannot be directly tested with HTTP.
        # This test confirms server response reflects state changes that would trigger Socket.IO events.

    finally:
        # Cleanup: delete created refill requests if deletions are supported
        if refill_id is not None:
            try:
                requests.delete(
                    f"{BASE_URL}/api/refills/{refill_id}",
                    headers=headers_patient,
                    timeout=TIMEOUT,
                )
            except Exception:
                pass
        if 'refill_id_2' in locals():
            try:
                requests.delete(
                    f"{BASE_URL}/api/refills/{refill_id_2}",
                    headers=headers_patient,
                    timeout=TIMEOUT,
                )
            except Exception:
                pass


test_refill_workflow_creates_and_updates_requests()