"""Delete leftover test accounts from automated test runs."""
import paramiko

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

def run(cmd, timeout=30):
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors="replace").strip()
    err = stderr.read().decode(errors="replace").strip()
    if out: print(out)
    if err: print(err)
    return out

DCMD = "docker compose -f /opt/medime/docker-compose.yml exec -T db psql -U medime_user -d medime_db"
pat = r"email LIKE '%medime-test.com%'"
deletes = [
    f"DELETE FROM audit_logs WHERE user_id IN (SELECT id FROM users WHERE {pat})",
    f"DELETE FROM referrals WHERE patient_id IN (SELECT id FROM users WHERE {pat})",
    f"DELETE FROM referrals WHERE from_doctor_id IN (SELECT id FROM doctors WHERE user_id IN (SELECT id FROM users WHERE {pat}))",
    f"DELETE FROM lab_orders WHERE patient_id IN (SELECT id FROM users WHERE {pat})",
    f"DELETE FROM appointments WHERE patient_id IN (SELECT id FROM users WHERE {pat})",
    f"DELETE FROM notifications WHERE user_id IN (SELECT id FROM users WHERE {pat})",
    f"DELETE FROM users WHERE {pat}",
]
for stmt in deletes:
    run(f'{DCMD} -c "{stmt}"')

# Step 3: confirm
run("""docker compose -f /opt/medime/docker-compose.yml exec -T db psql -U medime_user -d medime_db -c "SELECT COUNT(*) AS remaining_test_users FROM users WHERE email LIKE '%medime-test.com%';" """)

client.close()
print("Done.")
