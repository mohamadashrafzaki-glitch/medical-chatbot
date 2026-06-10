import requests
import datetime
import time

BASE_URL = "http://localhost:3000"
TIMEOUT = 30

PATIENT_EMAIL = "patient.e2e@medime.dev"
PATIENT_PASSWORD = "TestPass!@#123"
DOCTOR_EMAIL = "doctor.e2e@medime.dev"
DOCTOR_PASSWORD = "TestPass!@#123"
LAB_EMAIL = "lab.e2e@medime.dev"
LAB_PASSWORD = "TestPass!@#123"

def login(email, password):
    url = f"{BASE_URL}/api/auth/login"
    payload = {"email": email, "password": password}
    r = requests.post(url, json=payload, timeout=TIMEOUT)
    r.raise_for_status()
    data = r.json()
    return data["accessToken"]

def get_doctor_id(token):
    url = f"{BASE_URL}/api/doctors"
    headers = {"Authorization": f"Bearer {token}"}
    r = requests.get(url, headers=headers, timeout=TIMEOUT)
    r.raise_for_status()
    doctors = r.json()
    assert isinstance(doctors, list) and len(doctors) > 0
    return doctors[0]["id"]

def book_appointment(token, doctor_id, date, time_slot):
    url = f"{BASE_URL}/api/appointments/book"
    headers = {"Authorization": f"Bearer {token}"}
    payload = {
        "doctorId": doctor_id,
        "date": date,
        "time": time_slot
    }
    r = requests.post(url, json=payload, headers=headers, timeout=TIMEOUT)
    if r.status_code == 409:
        raise RuntimeError("Duplicate appointment slot - booking conflict")
    r.raise_for_status()
    data = r.json()
    assert "id" in data and "referenceCode" in data
    return data["id"]

def complete_visit(token, appointment_id, diagnosis, next_action_payload):
    url = f"{BASE_URL}/api/appointments/{appointment_id}/complete-visit"
    headers = {"Authorization": f"Bearer {token}"}
    payload = {"diagnosis": diagnosis}
    payload.update(next_action_payload)
    r = requests.put(url, json=payload, headers=headers, timeout=TIMEOUT)
    r.raise_for_status()
    return r.json()

def get_referrals(token):
    url = f"{BASE_URL}/api/appointments/referrals"
    headers = {"Authorization": f"Bearer {token}"}
    r = requests.get(url, headers=headers, timeout=TIMEOUT)
    r.raise_for_status()
    return r.json()

def upload_referral_document(token, referral_id):
    url = f"{BASE_URL}/api/appointments/referrals/{referral_id}/upload"
    headers = {"Authorization": f"Bearer {token}"}
    # For testing purposes we'll upload a small dummy text file content as referral document
    files = {
        "file": ("referral.txt", b"Test referral document content", "text/plain")
    }
    r = requests.put(url, files=files, headers=headers, timeout=TIMEOUT)
    r.raise_for_status()
    return r.json()

def delete_appointment(token, appointment_id):
    url = f"{BASE_URL}/api/appointments/{appointment_id}"
    headers = {"Authorization": f"Bearer {token}"}
    r = requests.delete(url, headers=headers, timeout=TIMEOUT)
    if r.status_code not in [200, 204]:
        r.raise_for_status()

def test_post_visit_clinical_dispatcher_creates_followups_and_referrals():
    # Login as patient and doctor and lab
    patient_token = login(PATIENT_EMAIL, PATIENT_PASSWORD)
    doctor_token = login(DOCTOR_EMAIL, DOCTOR_PASSWORD)
    lab_token = login(LAB_EMAIL, LAB_PASSWORD)

    # Get a real doctor id to book appointment
    doctor_id = get_doctor_id(patient_token)

    # Create appointment for tomorrow at 10:00:00 AM
    tomorrow = (datetime.date.today() + datetime.timedelta(days=1)).isoformat()
    time_slot = "10:00:00"

    appointment_id = None

    try:
        # Patient books the appointment
        appointment_id = book_appointment(patient_token, doctor_id, tomorrow, time_slot)

        # Wait a bit to ensure appointment is created properly
        time.sleep(1)

        # 1) Complete the visit with diagnosis and no nextAction (mark visit complete)
        diagnosis_text = "Patient diagnosed with mild flu symptoms."
        complete_resp = complete_visit(doctor_token, appointment_id, diagnosis_text, {"nextAction": "none"})
        assert "status" in complete_resp and complete_resp["status"] == "completed"

        # 2) Book another appointment for follow-up test (same doctor, later time)
        followup_date = (datetime.date.today() + datetime.timedelta(days=7)).isoformat()
        followup_time = "11:00:00"
        follow_up_appointment_id = book_appointment(patient_token, doctor_id, followup_date, followup_time)

        try:
            # Complete the visit with followup date to create follow-up care
            followup_date_payload = {"nextAction": "followup", "followUpDate": followup_date}
            complete_followup_resp = complete_visit(doctor_token, follow_up_appointment_id, "Follow-up visit for flu.", followup_date_payload)
            assert "followUpCreated" in complete_followup_resp and complete_followup_resp["followUpCreated"] is True

        finally:
            # Clean up follow-up appointment
            delete_appointment(patient_token, follow_up_appointment_id)

        # 3) Book another appointment for lab referral test
        lab_referral_date = (datetime.date.today() + datetime.timedelta(days=3)).isoformat()
        lab_referral_time = "09:00:00"
        lab_appointment_id = book_appointment(patient_token, doctor_id, lab_referral_date, lab_referral_time)

        referral_id = None

        try:
            # Complete visit with lab referral nextAction
            lab_referral_payload = {
                "nextAction": "lab",
                "labReferral": {
                    "testType": "CBC",
                    "priority": "routine",
                    "notes": "Please perform complete blood count."
                }
            }
            complete_lab_resp = complete_visit(doctor_token, lab_appointment_id, "Suspected anemia, ordering CBC lab tests.", lab_referral_payload)
            assert "referralId" in complete_lab_resp
            referral_id = complete_lab_resp["referralId"]
            assert referral_id is not None

            # Verify referral created with pending status
            # List referrals for doctor or lab to verify referral status
            referrals = get_referrals(doctor_token)
            found = False
            for r in referrals:
                if r.get("id") == referral_id:
                    found = True
                    assert r.get("status") == "pending"
                    break
            assert found, "Referral not found in referral list"

            # Upload referral document via PUT /api/appointments/referrals/:id/upload
            upload_response = upload_referral_document(lab_token, referral_id)
            assert upload_response.get("uploadSuccess") is True or upload_response.get("status") == "uploaded"

        finally:
            # Clean up lab referral appointment
            delete_appointment(patient_token, lab_appointment_id)

    finally:
        if appointment_id:
            delete_appointment(patient_token, appointment_id)


test_post_visit_clinical_dispatcher_creates_followups_and_referrals()