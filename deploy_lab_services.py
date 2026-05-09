import paramiko, os

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"
PROJECT = r"C:\Users\moham\.gemini\antigravity\scratch\medime"

def ssh_run(client, cmd, timeout=300):
    print(f"$ {cmd[:120]}")
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors='replace')
    err = stderr.read().decode(errors='replace')
    combined = (out + err).strip()
    if combined:
        print(combined[-3000:])
    return out

def upload_file(sftp, local_path, remote_path):
    print(f"  upload: {remote_path}")
    sftp.put(local_path, remote_path)

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

sftp = client.open_sftp()

# 1. Upload backend route files
print("\n--- Uploading backend files ---")
upload_file(sftp,
    os.path.join(PROJECT, "backend", "routes", "admin.routes.js"),
    "/opt/medime/backend/routes/admin.routes.js")
upload_file(sftp,
    os.path.join(PROJECT, "backend", "routes", "lab.routes.js"),
    "/opt/medime/backend/routes/lab.routes.js")

# 2. Upload frontend files
print("\n--- Uploading frontend files ---")
upload_file(sftp,
    os.path.join(PROJECT, "website-admin", "dashboard", "admin.html"),
    "/opt/medime/website-admin/dashboard/admin.html")
upload_file(sftp,
    os.path.join(PROJECT, "website-provider", "dashboard", "lab.html"),
    "/opt/medime/website-provider/dashboard/lab.html")

sftp.close()

# 3. Run DB migration
print("\n--- Running DB migration ---")
ssh_run(client,
    'cd /opt/medime && docker compose exec -T db psql -U medime -d medime_db -c '
    '"ALTER TABLE labs ADD COLUMN IF NOT EXISTS available_services TEXT[] DEFAULT \'{}\';"',
    60)

# 4. Rebuild and restart backend only
print("\n--- Rebuilding backend ---")
ssh_run(client,
    'cd /opt/medime && docker compose up -d --build backend 2>&1 | tail -20',
    300)

# 5. Status
print("\n--- Container status ---")
ssh_run(client, 'cd /opt/medime && docker compose ps')

# 6. Quick smoke test
print("\n--- Health check ---")
ssh_run(client, 'curl -sf http://localhost:3000/api/health || echo "Health check failed"', 15)

print("\nDone!")
client.close()
