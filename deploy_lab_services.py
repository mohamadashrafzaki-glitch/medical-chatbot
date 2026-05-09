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

def upload_file(sftp, local_path, remote_path):
    print(f"  upload: {remote_path}")
    sftp.put(local_path, remote_path)

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

sftp = client.open_sftp()
print("\n--- Uploading ---")
upload_file(sftp,
    os.path.join(PROJECT, "website-admin", "dashboard", "admin.html"),
    "/opt/medime/website-admin/dashboard/admin.html")
sftp.close()

print("\nDone! (static file — live immediately)")
client.close()
