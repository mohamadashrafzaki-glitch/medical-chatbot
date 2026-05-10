"""Deploy chat validation fix + clean up test accounts."""
import paramiko, os

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"
PROJECT = r"C:\Users\moham\.gemini\antigravity\scratch\medime"

def ssh_run(client, cmd, timeout=120):
    print(f"$ {cmd[:120]}")
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors='replace')
    err = stderr.read().decode(errors='replace')
    combined = (out + err).strip()
    if combined:
        print(combined[-2000:])
    return out

def upload(sftp, local, remote):
    print(f"  upload: {remote}")
    sftp.put(local, remote)

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

sftp = client.open_sftp()
print("\n--- Uploading fixed file ---")
upload(sftp, os.path.join(PROJECT, "backend", "routes", "chat.routes.js"),
       "/opt/medime/backend/routes/chat.routes.js")
sftp.close()

print("\n--- Cleaning up test accounts ---")
# Delete test accounts created during the test run (emails matching medime-test.com pattern)
ssh_run(client, """
docker compose -f /opt/medime/docker-compose.yml exec -T db psql -U medime_user -d medime_db -c "
SELECT email, role FROM users WHERE email LIKE '%medime-test.com%';"
""")
ssh_run(client, """
docker compose -f /opt/medime/docker-compose.yml exec -T db psql -U medime_user -d medime_db -c "
DELETE FROM users WHERE email LIKE '%medime-test.com%';"
""")
print("Test accounts deleted.")

print("\n--- Rebuilding backend ---")
ssh_run(client, "cd /opt/medime && docker compose --profile production up -d --build backend 2>&1 | tail -15", 300)
ssh_run(client, "docker compose -f /opt/medime/docker-compose.yml ps")

print("\nDone!")
client.close()
