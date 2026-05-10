"""Deploy the bumped rate limits to the live server."""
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
        print(combined[-2500:])
    return out

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

sftp = client.open_sftp()
print("\n--- Uploading rateLimiter.js ---")
sftp.put(os.path.join(PROJECT, "backend", "middleware", "rateLimiter.js"),
         "/opt/medime/backend/middleware/rateLimiter.js")
sftp.close()

print("\n--- Rebuilding backend ---")
ssh_run(client, "cd /opt/medime && docker compose --profile production up -d --build backend 2>&1 | tail -10", 300)

print("\n--- Verifying new limits via headers ---")
ssh_run(client, "sleep 4 && curl -s -o /dev/null -w 'Global limit: %{http_code} | Headers below:\\n' "
                "http://localhost:3000/api/health -D - | grep -i ratelimit")

print("\nDone! New limits: Global 1000/15min, Auth 100/15min, Chat 60/min")
client.close()
