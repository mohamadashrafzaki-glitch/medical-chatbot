import requests

BASE_URL = "http://localhost:3000"
ADMIN_EMAIL = "admin.support@medime-test.com"
ADMIN_PASSWORD = "password123"
TIMEOUT = 30


def login(email: str, password: str) -> dict:
    url = f"{BASE_URL}/api/auth/login"
    payload = {"email": email, "password": password}
    resp = requests.post(url, json=payload, timeout=TIMEOUT)
    resp.raise_for_status()
    data = resp.json()
    assert "access_token" in data and "refresh_token" in data and "user" in data
    return data


def get_admin_users(token: str):
    url = f"{BASE_URL}/api/admin/users"
    headers = {"Authorization": f"Bearer {token}"}
    resp = requests.get(url, headers=headers, timeout=TIMEOUT)
    return resp


def update_user_permissions(token: str, user_id: str, permissions_payload: dict):
    url = f"{BASE_URL}/api/admin/users/{user_id}/permissions"
    headers = {"Authorization": f"Bearer {token}"}
    resp = requests.put(url, json=permissions_payload, headers=headers, timeout=TIMEOUT)
    return resp


def get_user(token: str, user_id: str):
    url = f"{BASE_URL}/api/admin/users"
    headers = {"Authorization": f"Bearer {token}"}
    resp = requests.get(url, headers=headers, timeout=TIMEOUT)
    resp.raise_for_status()
    data = resp.json()
    for u in data.get("users", []):
        if u.get("id") == user_id:
            return u
    return None


def test_admin_user_management_allows_permission_updates():
    # Login as admin
    login_data = login(ADMIN_EMAIL, ADMIN_PASSWORD)
    access_token = login_data["access_token"]
    user_role = login_data["user"]["role"]
    assert user_role == "admin"

    # Verify GET /api/admin/users returns paginated list of users
    response = get_admin_users(access_token)
    assert response.status_code == 200
    users_list = response.json()
    assert "users" in users_list and isinstance(users_list["users"], list)
    assert "pagination" in users_list
    assert users_list["users"], "Expected at least one user in the list"

    # Find a user to update permissions (not the admin user itself)
    target_user = None
    for user in users_list["users"]:
        if user["id"] != login_data["user"]["id"]:
            target_user = user
            break
    if not target_user:
        # Create a user if none available for update - but no schema to create a user,
        # so fallback to the current admin user (should be safe to update own perms for test)
        target_user = login_data["user"]

    user_id = target_user["id"]
    original_permissions = target_user.get("permissions", {})

    # Define a toggle for permission access - example assumes permissions is a dict of booleans
    # Find first permission key for toggle or create example if none exists
    if original_permissions and isinstance(original_permissions, dict):
        keys = list(original_permissions.keys())
        if not keys:
            test_permission_key = "test_permission"
            original_permissions = {test_permission_key: False}
        else:
            test_permission_key = keys[0]
    else:
        test_permission_key = "test_permission"
        original_permissions = {test_permission_key: False}

    new_permission_value = not original_permissions.get(test_permission_key, False)
    new_permissions_payload = {test_permission_key: new_permission_value}

    # Update user permission access via PUT /api/admin/users/:id/permissions
    put_response = update_user_permissions(access_token, user_id, new_permissions_payload)
    assert put_response.status_code == 200
    updated_user_data = put_response.json()
    assert test_permission_key in updated_user_data.get("permissions", {})
    assert updated_user_data["permissions"][test_permission_key] == new_permission_value

    # Verify GET /api/admin/users reflects the permission change
    updated_user_after = get_user(access_token, user_id)
    assert updated_user_after is not None
    assert test_permission_key in updated_user_after.get("permissions", {})
    assert updated_user_after["permissions"][test_permission_key] == new_permission_value

    # Verify non-admin roles get 403 Forbidden on GET /api/admin/users
    patient_login = login("patient.e2e@medime.dev", "TestPass!@#123")
    patient_token = patient_login["access_token"]
    resp_patient = get_admin_users(patient_token)
    assert resp_patient.status_code == 403

    # Also verify no token returns 401 Unauthorized
    no_token_response = requests.get(f"{BASE_URL}/api/admin/users", timeout=TIMEOUT)
    assert no_token_response.status_code == 401


test_admin_user_management_allows_permission_updates()
