# MediMe Infra MCP

A Model Context Protocol (stdio) server exposing the **infrastructure tool APIs**
used to run MediMe — **DigitalOcean** and **Oracle Cloud (OCI)**. AI/inference
providers are intentionally **not** here (those live in `backend/services/llmRouter.js`).

## Tools

### DigitalOcean (raw REST)
| Tool | Purpose |
|---|---|
| `do_account` | Account status + limits |
| `do_list_regions` | Regions + availability |
| `do_list_sizes` | Droplet sizes (slug, vcpu, RAM, disk, price); optional `region` filter |
| `do_list_droplets` | All droplets (id, region, size, status, IPs, vpc) |
| `do_get_droplet` | Full detail for one droplet |
| `do_power` | `power_on` / `power_off` / `shutdown` / `reboot` |
| `do_snapshot` | Snapshot a droplet |
| `do_resize` | Resize (`disk:true` = permanent disk growth) |
| `do_action_status` | Poll a droplet action (in-progress/completed/errored) |
| `do_list_snapshots` | List snapshots |
| `do_list_firewalls` | List cloud firewalls + rules |
| `do_create_droplet` | Create a droplet |
| `do_delete_droplet` | **Destructive** delete (requires `confirm:true`) |

### DigitalOcean — networking
| Tool | Purpose |
|---|---|
| `do_list_ssh_keys` | SSH keys (id, name, fingerprint) |
| `do_list_vpcs` / `do_create_vpc` | VPCs |
| `do_list_reserved_ips` / `do_create_reserved_ip` / `do_assign_reserved_ip` | Floating IPs |
| `do_create_firewall` / `do_assign_firewall` / `do_add_firewall_rules` | Cloud firewalls |
| `do_list_domains` | Domains |
| `do_list_dns_records` / `do_create_dns_record` / `do_delete_dns_record` | DNS |
| `do_list_load_balancers` / `do_create_load_balancer` | Load balancers |

### Oracle Cloud (via local `oci` CLI)
| Tool | Purpose |
|---|---|
| `oci_list_availability_domains` | ADs in a compartment |
| `oci_list_instances` | Compute instances in a compartment |
| `oci_instance_action` | `START`/`STOP`/`SOFTSTOP`/`RESET`/`SOFTRESET` |
| `oci_list_vcns` / `oci_list_subnets` | Networking |
| `oci_list_images` | Images (filter by OS/version/shape) |
| `oci_launch_instance` | Launch a compute instance (flex-shape aware) |
| `oci_list_block_volumes` | Block volumes |
| `oci_list_work_requests` / `oci_get_work_request` | Async operation tracking |
| `oci_run` | Arbitrary OCI CLI passthrough (`args` array). JSON output + profile auto-added |

OCI tools shell out to the installed `oci` CLI (uses `~/.oci/config`) so request
signing is handled by Oracle's own tooling — no key handling in this server.

## Setup

```bash
cd tools/infra-mcp
npm install
cp .env.example .env   # fill DIGITALOCEAN_TOKEN, OCI_CLI_PATH
npm run selftest       # verifies DO account + OCI regions
```

## Register with Claude Code

Set the token in your environment (never commit it):
```bash
# Windows PowerShell
$env:DIGITALOCEAN_TOKEN = "dop_v1_..."
# bash
export DIGITALOCEAN_TOKEN=dop_v1_...
```

Then either run the CLI:
```bash
claude mcp add infra -- node tools/infra-mcp/index.js
```
…or merge `mcp.example.json` into your project `.mcp.json` (it uses `${DIGITALOCEAN_TOKEN}`
expansion, so no secret is written to disk).

Verify inside Claude: `/mcp` → `infra` connected → tools listed.

## Security
- Token + OCI keys stay in env / `~/.oci/config`; nothing is hardcoded.
- `do_delete_droplet` requires explicit `confirm:true`.
- `do_resize` with `disk:true` is irreversible (disk cannot shrink).
