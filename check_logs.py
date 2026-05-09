import paramiko

KEY_PATH = r"C:\Users\moham\.ssh\medime_deploy"
HOST = "167.99.247.130"

def ssh_run(client, cmd, timeout=30):
    stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout, get_pty=True)
    out = stdout.read().decode(errors='replace')
    if out.strip(): print(out[-3000:].encode('ascii', errors='replace').decode('ascii'))
    return out

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
client.connect(HOST, username="root", pkey=key, timeout=15)
print("Connected!\n")

print("=== Backend logs (last 50 lines) ===")
ssh_run(client, "docker logs medime-backend --tail 50 2>&1")

print("\n=== SMTP env check ===")
ssh_run(client, "docker exec medime-backend sh -c 'echo SMTP_HOST=$SMTP_HOST SMTP_USER=$SMTP_USER SMTP_FROM=$SMTP_FROM'")

client.close()
