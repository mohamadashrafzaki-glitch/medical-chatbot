import requests

def test_health_check_endpoint_returns_status_ok():
    base_url = "http://localhost:3000"
    url = f"{base_url}/api/health"
    timeout = 30

    try:
        response = requests.get(url, timeout=timeout)
    except requests.RequestException as e:
        assert False, f"Request to {url} failed: {e}"

    assert response.status_code == 200, f"Expected status code 200, got {response.status_code}"
    try:
        data = response.json()
    except ValueError:
        assert False, "Response is not valid JSON"

    assert "status" in data, "Response JSON does not contain 'status' field"
    assert data["status"] == "ok", f"Expected status 'ok', got {data['status']}"
    assert "timestamp" in data, "Response JSON does not contain 'timestamp' field"
    assert isinstance(data["timestamp"], str) and len(data["timestamp"]) > 0, "timestamp should be a non-empty string"
    assert "version" in data, "Response JSON does not contain 'version' field"
    assert isinstance(data["version"], str) and len(data["version"]) > 0, "version should be a non-empty string"

test_health_check_endpoint_returns_status_ok()