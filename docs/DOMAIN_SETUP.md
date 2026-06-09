# Domain & HTTPS Setup Guide

---

## Live MediMe Production Domains (current state)

Server: `root@167.99.247.130`. DNS + SSL via **Cloudflare** (Full strict).
All web portals are served by Nginx containers in Docker (not Firebase Hosting).

| Domain | Target | Audience |
|--------|--------|----------|
| `medime.dev` | Patient landing → App Store / Google Play download | Public / patients |
| `provider.medime.dev` | Provider portal (`website-provider/`) | Doctor, Hospital, Pharmacy, Lab, Staff |
| `admin.medime.dev` | Admin portal (`website/dashboard/admin.html`) | Admin / super-admin |
| `monitor.medime.dev` | Uptime Kuma dashboard (see `docs/MONITORING.md`) | Ops |

Patients are blocked from all web portals (backend Origin/Referer check → 403); they use the mobile app only.

**Triage Engine tunnel:** the LangGraph DoctorBot engine (`triage-engine/`) is reached by the backend over
`TRIAGE_URL` via a named Cloudflare Tunnel (`triage-engine/triage-url.txt`, `*.ps1` launchers). Not publicly exposed.

The sections below are the **generic** registrar/HTTPS reference (placeholder `medime.com`) — use `.dev` domains for MediMe.

---

## Recommended Domain Registrars (Cheapest)

| Registrar | .com price/yr | Notes |
|-----------|--------------|-------|
| [Porkbun](https://porkbun.com) | ~$9–11 | Free WHOIS privacy, clean UI |
| [Namecheap](https://namecheap.com) | ~$10–12 | Good for .health TLD (~$20/yr) |
| [Cloudflare Registrar](https://cloudflare.com/products/registrar) | At-cost (~$8–9) | No markup, but must use Cloudflare DNS |
| [Google Domains](https://domains.google) / Squarespace Domains | ~$12–14 | Simple UI, Google integration |

**Suggested domains:**
- `medime.health` — descriptive, ~$18/yr on Porkbun
- `getmedime.com` — brandable, ~$10/yr
- `medime.app` — modern, ~$14/yr

---

## DNS Configuration

Once you have a domain, point it to your server:

### Basic setup (A records)

```
Type  Name    Value              TTL
A     @       YOUR_SERVER_IP     Auto
A     www     YOUR_SERVER_IP     Auto
A     admin   YOUR_SERVER_IP     Auto
```

- `medime.com` → Provider Portal (port 3001)
- `www.medime.com` → same
- `admin.medime.com` → Admin Portal (port 3002)

---

## Recommended: Cloudflare (Free Tier)

Cloudflare gives you free CDN, DDoS protection, and automatic SSL — highly recommended.

### Setup steps:

1. Register on [cloudflare.com](https://cloudflare.com) → **Add a Site** → enter your domain
2. Cloudflare will scan existing DNS records
3. Update your domain's nameservers at your registrar to the two Cloudflare nameservers shown
4. Wait for propagation (usually 5–30 minutes)
5. In Cloudflare dashboard → **SSL/TLS** → set mode to **Full (strict)**
6. **Edge Certificates** → enable **Always Use HTTPS**

### Cloudflare Page Rules (recommended):

| URL | Setting |
|-----|---------|
| `admin.medime.com/*` | Cache Level: Bypass |
| `medime.com/api/*` | Cache Level: Bypass |

---

## HTTPS with Let's Encrypt (without Cloudflare)

### Option A — Caddy (easiest)

Install Caddy on your server and replace Nginx:

```
medime.com {
    reverse_proxy localhost:3001
}

www.medime.com {
    redir https://medime.com{uri}
}

admin.medime.com {
    reverse_proxy localhost:3002
    # Optional: IP restriction
    # @blocked not remote_ip 203.0.113.0/24
    # respond @blocked 403
}
```

Caddy handles certificate issuance and renewal automatically.

### Option B — Nginx + Certbot

```bash
# Install certbot
sudo apt install certbot python3-certbot-nginx

# Get certificates
sudo certbot --nginx -d medime.com -d www.medime.com
sudo certbot --nginx -d admin.medime.com

# Certbot auto-renews — verify:
sudo certbot renew --dry-run
```

---

## Production Nginx Config (with HTTPS + domain names)

Update `nginx-provider.conf` for production:

```nginx
server {
    listen 80;
    server_name medime.com www.medime.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    server_name medime.com www.medime.com;
    ssl_certificate     /etc/letsencrypt/live/medime.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/medime.com/privkey.pem;

    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    # ... rest of your nginx-provider.conf
}
```

Same pattern for `nginx-admin.conf` using `admin.medime.com`.

---

## Email Setup (SPF/DMARC)

If you send transactional email from the domain:

```
Type   Name               Value
TXT    @                  v=spf1 include:sendgrid.net ~all
TXT    _dmarc             v=DMARC1; p=quarantine; rua=mailto:dmarc@medime.com
```

---

## Admin Portal Security (Production)

In `nginx-admin.conf`, uncomment the IP allowlist:

```nginx
# Restrict admin portal to your office/VPN IP range
allow 203.0.113.42;     # Your office static IP
allow 10.8.0.0/24;      # Your VPN subnet
deny all;
```

This is critical — admin portal should never be publicly accessible.

---

## Production Checklist

- [ ] Domain purchased and DNS pointed to server
- [ ] Cloudflare enabled (or Let's Encrypt certs installed)
- [ ] HTTPS redirect active
- [ ] HSTS header enabled
- [ ] Admin portal restricted to office/VPN IPs
- [ ] SPF + DMARC DNS records added (if sending email)
- [ ] `docker compose up -d --build` runs cleanly
- [ ] `curl https://medime.com/api/health` returns `{"status":"ok"}`
