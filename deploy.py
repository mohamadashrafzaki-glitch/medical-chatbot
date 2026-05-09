import paramiko, os, tarfile, io

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"
PROJECT = r"C:\Users\moham\.gemini\antigravity\scratch\medime"

def ssh_run(client, cmd, timeout=300):
    print(f"$ {cmd[:100]}")
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors='replace')
    err = stderr.read().decode(errors='replace')
    if out.strip(): print(out[-3000:])
    return out

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

# 1. Add deploy key permanently
ssh_run(client, 'grep -qF "medime-deploy" ~/.ssh/authorized_keys 2>/dev/null || echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICN9RnOwNYD5te70OH2ajRkjnY2daEWH1NyWcH/8h49Z medime-deploy" >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys')

# 2. Install Docker
ssh_run(client, 'apt-get update -qq 2>&1 | tail -2', 120)
ssh_run(client, 'apt-get install -y -qq curl 2>&1 | tail -2', 60)
ssh_run(client, 'curl -fsSL https://get.docker.com | sh 2>&1 | tail -8', 180)
ssh_run(client, 'docker --version && docker compose version')

# 3. Create project dir
ssh_run(client, 'mkdir -p /opt/medime')

# 4. Build tar archive (exclude large/unnecessary dirs)
EXCLUDE = {'.git', 'node_modules', '__pycache__', 'medime_app', '.claude',
           'build', '.dart_tool', '.pub-cache', '.metadata', 'deploy.py'}
print("\nBuilding archive...")
buf = io.BytesIO()
with tarfile.open(fileobj=buf, mode='w:gz') as tar:
    for root, dirs, files in os.walk(PROJECT):
        dirs[:] = [d for d in dirs if d not in EXCLUDE]
        rel_root = os.path.relpath(root, PROJECT)
        skip = False
        for part in rel_root.replace('\\', '/').split('/'):
            if part in EXCLUDE:
                skip = True
                break
        if skip:
            continue
        for f in files:
            if f in EXCLUDE:
                continue
            fp = os.path.join(root, f)
            arc = os.path.join('medime', rel_root, f).replace('\\', '/').replace('/./', '/')
            try:
                tar.add(fp, arcname=arc)
            except Exception as e:
                print(f"  skip {fp}: {e}")

size = buf.tell()
buf.seek(0)
print(f"Archive size: {size/1024/1024:.1f} MB")

# 5. Upload
print("Uploading...")
sftp = client.open_sftp()
sftp.putfo(buf, '/tmp/medime.tar.gz')
sftp.close()
print("Upload complete.")

# 6. Extract (overwrite existing)
ssh_run(client, 'cd /opt && tar xzf /tmp/medime.tar.gz 2>&1 && rm /tmp/medime.tar.gz && ls /opt/medime/')

# 7. Verify .env
ssh_run(client, 'ls -la /opt/medime/.env')
ssh_run(client, 'grep -E "ADMIN_EMAIL|SMTP_USER|CORS_ORIGIN" /opt/medime/.env')

# 8. Launch with production profile (Caddy handles SSL)
print("\nLaunching stack...")
ssh_run(client, 'cd /opt/medime && docker compose --profile production up -d --build 2>&1 | tail -20', 600)

# 9. Status
ssh_run(client, 'docker compose -f /opt/medime/docker-compose.yml ps')

print("\nDone! Check https://medime.dev in a few minutes.")
client.close()
