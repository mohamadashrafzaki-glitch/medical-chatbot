import paramiko, os

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"
PROJECT = r"C:\Users\moham\.gemini\antigravity\scratch\medime"

def ssh_run(client, cmd, timeout=300):
    print(f"$ {cmd[:120]}")
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors='replace')
    if out.strip(): print(out[-2000:].encode('ascii', errors='replace').decode('ascii'))
    return out

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!")

sftp = client.open_sftp()
files = []

for local_rel, remote in files:
    local = os.path.join(PROJECT, local_rel.replace("/", os.sep))
    print(f"Uploading {local_rel}...")
    sftp.put(local, remote)
sftp.close()
print("\nDone!")
client.close()
