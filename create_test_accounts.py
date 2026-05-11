"""Create 2-3 test accounts for every role and write them to test_accounts.txt"""
import requests, json, sys

BASE = "https://medime.dev/api"
ADMIN_EMAIL = "moussa03mohamed@gmail.com"
ADMIN_PASSWORD = "Asamousa@1"

# ── helpers ──────────────────────────────────────────────────────────────────
def login(email, password):
    r = requests.post(f"{BASE}/auth/login", json={"email": email, "password": password}, timeout=15)
    r.raise_for_status()
    return r.json()["accessToken"]

def register_patient(email, password, firstName, lastName, phone):
    r = requests.post(f"{BASE}/auth/register", json={
        "email": email, "password": password, "role": "patient",
        "firstName": firstName, "lastName": lastName, "phone": phone,
    }, timeout=15)
    if r.status_code == 409:
        return "already_exists"
    r.raise_for_status()
    return r.json()

def create_provider(token, payload):
    r = requests.post(f"{BASE}/admin/create-user",
                      json=payload,
                      headers={"Authorization": f"Bearer {token}"},
                      timeout=15)
    if r.status_code == 409:
        return "already_exists"
    r.raise_for_status()
    return r.json()

# ── accounts to create ────────────────────────────────────────────────────────
PATIENTS = [
    {"email": "alice.johnson@medime-test.com",  "password": "Alice@12345",  "firstName": "Alice",   "lastName": "Johnson",  "phone": "+1-555-0101"},
    {"email": "bob.martinez@medime-test.com",   "password": "Bob@12345",    "firstName": "Bob",     "lastName": "Martinez", "phone": "+1-555-0102"},
    {"email": "carol.white@medime-test.com",    "password": "Carol@12345",  "firstName": "Carol",   "lastName": "White",    "phone": "+1-555-0103"},
]

DOCTORS = [
    {"email": "dr.adam.smith@medime-test.com",    "firstName": "Adam",    "lastName": "Smith",    "phone": "+1-555-0201",
     "specialization": "Cardiology",     "licenseNumber": "MD-001-2024", "experienceYears": 12, "consultationPrice": 120,
     "bio": "Senior cardiologist with 12 years of experience.", "city": "New York", "country": "US"},
    {"email": "dr.sarah.lee@medime-test.com",     "firstName": "Sarah",   "lastName": "Lee",      "phone": "+1-555-0202",
     "specialization": "Pediatrics",      "licenseNumber": "MD-002-2024", "experienceYears": 8,  "consultationPrice": 90,
     "bio": "Pediatric specialist focused on child development.", "city": "Los Angeles", "country": "US"},
    {"email": "dr.james.patel@medime-test.com",   "firstName": "James",   "lastName": "Patel",    "phone": "+1-555-0203",
     "specialization": "Dermatology",     "licenseNumber": "MD-003-2024", "experienceYears": 15, "consultationPrice": 100,
     "bio": "Board-certified dermatologist.", "city": "Chicago", "country": "US"},
]

PHARMACIES = [
    {"email": "metro.pharmacy@medime-test.com",    "firstName": "Metro",   "lastName": "Pharmacy",  "phone": "+1-555-0301",
     "entityName": "Metro Pharmacy",      "licenseNumber": "PH-001-2024", "address": "100 Main St",
     "city": "New York", "country": "US", "entityPhone": "+1-555-0301", "deliveryAvailable": True, "deliveryFee": 5.00, "deliveryTime": "2-4 hours"},
    {"email": "healthplus.pharmacy@medime-test.com","firstName": "Health",  "lastName": "Plus",      "phone": "+1-555-0302",
     "entityName": "HealthPlus Pharmacy", "licenseNumber": "PH-002-2024", "address": "200 Oak Ave",
     "city": "Boston", "country": "US", "entityPhone": "+1-555-0302", "deliveryAvailable": True, "deliveryFee": 3.50, "deliveryTime": "1-3 hours"},
    {"email": "medcare.pharmacy@medime-test.com",  "firstName": "MedCare", "lastName": "Pharmacy",  "phone": "+1-555-0303",
     "entityName": "MedCare Pharmacy",    "licenseNumber": "PH-003-2024", "address": "300 Elm St",
     "city": "Houston", "country": "US", "entityPhone": "+1-555-0303", "deliveryAvailable": False, "deliveryFee": 0, "deliveryTime": None},
]

LABS = [
    {"email": "citylab@medime-test.com",       "firstName": "City",    "lastName": "Lab",       "phone": "+1-555-0401",
     "entityName": "City Diagnostics Lab",  "licenseNumber": "LB-001-2024", "address": "10 Lab Blvd",
     "city": "New York", "country": "US", "entityPhone": "+1-555-0401",
     "description": "Full-service diagnostic laboratory.",
     "availableServices": ["blood_tests", "urine_tests", "imaging", "microbiology"]},
    {"email": "precisionlab@medime-test.com",   "firstName": "Precision","lastName": "Lab",       "phone": "+1-555-0402",
     "entityName": "Precision Pathology",   "licenseNumber": "LB-002-2024", "address": "20 Science Park",
     "city": "San Francisco", "country": "US", "entityPhone": "+1-555-0402",
     "description": "Specialized pathology and genomics lab.",
     "availableServices": ["blood_tests", "genetic_testing", "pathology"]},
    {"email": "quicktest.lab@medime-test.com",  "firstName": "QuickTest","lastName": "Lab",       "phone": "+1-555-0403",
     "entityName": "QuickTest Laboratories","licenseNumber": "LB-003-2024", "address": "30 Health Center Dr",
     "city": "Miami", "country": "US", "entityPhone": "+1-555-0403",
     "description": "Rapid turnaround diagnostic services.",
     "availableServices": ["blood_tests", "urine_tests", "covid_testing"]},
]

HOSPITALS = [
    {"email": "greenvalley.hospital@medime-test.com","firstName": "Green Valley","lastName": "Hospital","phone": "+1-555-0501",
     "entityName": "Green Valley Medical Center","licenseNumber": "HS-001-2024","address": "500 Hospital Rd",
     "city": "New York", "country": "US", "entityPhone": "+1-555-0501"},
    {"email": "sunrise.hospital@medime-test.com",   "firstName": "Sunrise",     "lastName": "Hospital","phone": "+1-555-0502",
     "entityName": "Sunrise General Hospital",     "licenseNumber": "HS-002-2024","address": "600 Sunrise Blvd",
     "city": "Phoenix", "country": "US", "entityPhone": "+1-555-0502"},
    {"email": "metropolitan.hospital@medime-test.com","firstName": "Metropolitan","lastName": "Hospital","phone": "+1-555-0503",
     "entityName": "Metropolitan Hospital",        "licenseNumber": "HS-003-2024","address": "700 Metro Ave",
     "city": "Chicago", "country": "US", "entityPhone": "+1-555-0503"},
]

ADMINS = [
    {"email": "admin.ops@medime-test.com",     "firstName": "Ops",     "lastName": "Admin",   "phone": "+1-555-0601"},
    {"email": "admin.support@medime-test.com", "firstName": "Support", "lastName": "Admin",   "phone": "+1-555-0602"},
]

# ── run ───────────────────────────────────────────────────────────────────────
print("Logging in as super admin...")
token = login(ADMIN_EMAIL, ADMIN_PASSWORD)
print("OK\n")

results = {}   # role -> list of dicts with email/password/status

# Patients — use self-registration (admin can't create patients)
print("=== PATIENTS ===")
results["patient"] = []
for p in PATIENTS:
    resp = register_patient(**{k: p[k] for k in ["email","password","firstName","lastName","phone"]})
    status = "already exists" if resp == "already_exists" else "created"
    print(f"  {p['email']} -> {status}")
    results["patient"].append({"email": p["email"], "password": p["password"], "status": status,
                                "name": f"{p['firstName']} {p['lastName']}"})

# Providers & admins — use admin create-user
for role, accounts in [("doctor", DOCTORS), ("pharmacy", PHARMACIES),
                        ("lab", LABS), ("hospital", HOSPITALS), ("admin", ADMINS)]:
    print(f"\n=== {role.upper()}S ===")
    results[role] = []
    for acc in accounts:
        payload = dict(acc)
        payload["role"] = role
        # admin-created accounts get a generated password — we capture it from the API but
        # the API only returns userId/email/role. We'll set a known password via a workaround:
        # Actually, the API generates a random password internally. Let's just note it as
        # "temp — check email" but we want predictable passwords for testing.
        # Workaround: use the auth/register endpoint for patients; for providers we must use
        # the admin endpoint which generates a random password. We'll reset it right after.
        known_pw = "MediMe@Test2024!"
        resp = create_provider(token, payload)
        if resp == "already_exists":
            # Look up their user ID and still reset the password
            r_lookup = requests.get(f"{BASE}/admin/users",
                                    params={"search": acc["email"], "role": role},
                                    headers={"Authorization": f"Bearer {token}"}, timeout=15)
            r_lookup.raise_for_status()
            users_list = r_lookup.json().get("users", [])
            match = next((u for u in users_list if u["email"].lower() == acc["email"].lower()), None)
            if match:
                user_id = match["id"]
                r2 = requests.put(f"{BASE}/admin/users/{user_id}/password",
                                  json={"newPassword": known_pw},
                                  headers={"Authorization": f"Bearer {token}"}, timeout=15)
                r2.raise_for_status()
                print(f"  {acc['email']} -> already existed, password reset to {known_pw}")
                results[role].append({"email": acc["email"], "password": known_pw, "status": "existing (pw reset)",
                                       "name": f"{acc['firstName']} {acc['lastName']}"})
            else:
                print(f"  {acc['email']} -> already exists (could not find to reset)")
                results[role].append({"email": acc["email"], "password": "unknown", "status": "already exists",
                                       "name": f"{acc['firstName']} {acc['lastName']}"})
            continue
        user_id = resp["userId"]
        r2 = requests.put(f"{BASE}/admin/users/{user_id}/password",
                          json={"newPassword": known_pw},
                          headers={"Authorization": f"Bearer {token}"}, timeout=15)
        r2.raise_for_status()
        print(f"  {acc['email']} -> created, password set to {known_pw}")
        results[role].append({"email": acc["email"], "password": known_pw, "status": "created",
                               "name": f"{acc['firstName']} {acc['lastName']}"})

# ── write output file ─────────────────────────────────────────────────────────
OUT = r"c:\Users\moham\.gemini\antigravity\scratch\medime\test_accounts.txt"
lines = []
lines.append("=" * 72)
lines.append("  MediMe — Test Accounts")
lines.append("  Generated: 2026-05-12")
lines.append("  API: https://medime.dev/api")
lines.append("  Provider portal: https://medime.dev")
lines.append("  Admin portal:    https://medime.dev:3002")
lines.append("=" * 72)

ROLE_LABELS = {
    "patient":  "PATIENTS  (login via Flutter app)",
    "doctor":   "DOCTORS   (login via https://medime.dev/login.html)",
    "pharmacy": "PHARMACIES (login via https://medime.dev/login.html)",
    "lab":      "LABS      (login via https://medime.dev/login.html)",
    "hospital": "HOSPITALS (login via https://medime.dev/login.html)",
    "admin":    "ADMINS    (login via https://medime.dev:3002)",
}

for role in ["patient","doctor","pharmacy","lab","hospital","admin"]:
    lines.append("")
    lines.append(f"  ── {ROLE_LABELS[role]} {'─'*(40-len(ROLE_LABELS[role]))}")
    lines.append(f"  {'NAME':<30} {'EMAIL':<45} {'PASSWORD':<25} STATUS")
    lines.append(f"  {'-'*28} {'-'*43} {'-'*23} {'------'}")
    for acc in results.get(role, []):
        lines.append(f"  {acc['name']:<30} {acc['email']:<45} {acc['password']:<25} {acc['status']}")

lines.append("")
lines.append("=" * 72)
lines.append("  SUPER ADMIN (existing)")
lines.append(f"  Email:    {ADMIN_EMAIL}")
lines.append(f"  Password: {ADMIN_PASSWORD}")
lines.append("  Portal:   https://medime.dev:3002")
lines.append("=" * 72)
lines.append("")
lines.append("NOTE: Provider accounts with 'see welcome email' were created")
lines.append("      with a system-generated password. Check the welcome email")
lines.append("      sent to that address or use the admin portal to reset.")
lines.append("")

with open(OUT, "w", encoding="utf-8") as f:
    f.write("\n".join(lines))

print(f"\nWrote {OUT}")
print("\nSummary:")
for role, accs in results.items():
    print(f"  {role}: {len(accs)} accounts")
