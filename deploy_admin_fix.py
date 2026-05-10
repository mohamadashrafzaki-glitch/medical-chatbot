"""Deploy admin DELETE handler fix to live server."""
import paramiko, os
KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"
PROJECT = r"C:\Users\moham\.gemini\antigravity\scratch\medime"

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect(HOST, username="root",
               pkey=paramiko.Ed25519Key.from_private_key_file(KEY_PATH), timeout=15)
print("Connected!")

sftp = client.open_sftp()
sftp.put(os.path.join(PROJECT, "backend", "routes", "admin.routes.js"),
         "/opt/medime/backend/routes/admin.routes.js")
sftp.close()
print("Uploaded admin.routes.js")

stdin, stdout, _ = client.exec_command(
    "cd /opt/medime && docker compose --profile production up -d --build backend 2>&1 | tail -8",
    timeout=300, get_pty=True)
print(stdout.read().decode(errors='replace'))
client.close()
print("Done.")
