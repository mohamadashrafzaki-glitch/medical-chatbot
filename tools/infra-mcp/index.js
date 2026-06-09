#!/usr/bin/env node
'use strict';

/**
 * MediMe Infra MCP — Model Context Protocol server exposing the infrastructure
 * "tool" APIs used to run MediMe:
 *
 *   - DigitalOcean  (raw REST, Bearer token)  → droplets, sizes, snapshots, actions, firewalls
 *   - Oracle Cloud  (OCI, via the local `oci` CLI) → instances, actions, raw passthrough
 *
 * AI/inference APIs (Cerebras/Groq/SambaNova/Google/OpenRouter) are intentionally
 * NOT exposed here — those live in backend/services/llmRouter.js.
 *
 * Transport: stdio. Run: node index.js   (or `node index.js --selftest`)
 *
 * Env:
 *   DIGITALOCEAN_TOKEN   (required for DO tools)
 *   OCI_CLI_PATH         (path to the oci executable; default "oci" on PATH)
 *   OCI_PROFILE          (oci config profile; default "DEFAULT")
 *   OCI_DEFAULT_COMPARTMENT (optional default compartment/tenancy OCID)
 */

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import { z } from 'zod';
import { execFile } from 'node:child_process';

// ---------------------------------------------------------------------------
// DigitalOcean REST helper
// ---------------------------------------------------------------------------

const DO_BASE = 'https://api.digitalocean.com/v2';

async function doRequest(method, path, body) {
  const token = process.env.DIGITALOCEAN_TOKEN;
  if (!token) throw new Error('DIGITALOCEAN_TOKEN not set');
  const res = await fetch(`${DO_BASE}${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json;
  try { json = text ? JSON.parse(text) : {}; } catch { json = { raw: text }; }
  if (!res.ok) {
    const msg = json?.message || json?.raw || res.statusText;
    throw new Error(`DigitalOcean ${res.status}: ${msg}`);
  }
  return json;
}

// ---------------------------------------------------------------------------
// Oracle Cloud (OCI) helper — shell the installed `oci` CLI to avoid
// reimplementing OCI request signing. Always returns parsed JSON when possible.
// ---------------------------------------------------------------------------

function ociRun(args, { timeoutMs = 120000 } = {}) {
  const bin = process.env.OCI_CLI_PATH || 'oci';
  const profile = process.env.OCI_PROFILE || 'DEFAULT';
  // Ensure JSON output + profile unless the caller already specified them.
  const full = [...args];
  if (!full.includes('--output')) full.push('--output', 'json');
  if (!full.includes('--profile')) full.push('--profile', profile);
  return new Promise((resolve, reject) => {
    execFile(bin, full, { timeout: timeoutMs, maxBuffer: 16 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) {
        return reject(new Error(`oci CLI failed: ${stderr?.trim() || err.message}`));
      }
      const out = (stdout || '').trim();
      try { resolve(out ? JSON.parse(out) : {}); }
      catch { resolve({ raw: out }); }
    });
  });
}

const compartment = (id) => id || process.env.OCI_DEFAULT_COMPARTMENT;

// ---------------------------------------------------------------------------
// MCP wiring
// ---------------------------------------------------------------------------

const ok = (data) => ({
  content: [{ type: 'text', text: typeof data === 'string' ? data : JSON.stringify(data, null, 2) }],
});
const fail = (e) => ({
  isError: true,
  content: [{ type: 'text', text: `Error: ${e instanceof Error ? e.message : String(e)}` }],
});

const server = new McpServer({ name: 'medime-infra', version: '1.0.0' });

// ───────────────── DigitalOcean tools ─────────────────

server.tool('do_account', 'Get the DigitalOcean account profile (status, limits).', {}, async () => {
  try { return ok((await doRequest('GET', '/account')).account); } catch (e) { return fail(e); }
});

server.tool('do_list_regions', 'List DigitalOcean regions and which are available.', {}, async () => {
  try {
    const r = await doRequest('GET', '/regions');
    return ok(r.regions.map((x) => ({ slug: x.slug, name: x.name, available: x.available })));
  } catch (e) { return fail(e); }
});

server.tool(
  'do_list_sizes',
  'List DigitalOcean droplet sizes (slug, vcpus, memory, disk, price). Optionally filter to a region.',
  { region: z.string().optional().describe('Region slug, e.g. fra1') },
  async ({ region }) => {
    try {
      const r = await doRequest('GET', '/sizes?per_page=300');
      let sizes = r.sizes;
      if (region) sizes = sizes.filter((s) => s.regions.includes(region));
      return ok(sizes.map((s) => ({
        slug: s.slug, vcpus: s.vcpus, memory_mb: s.memory, disk_gb: s.disk,
        price_monthly: s.price_monthly, available: s.available,
      })));
    } catch (e) { return fail(e); }
  }
);

server.tool('do_list_droplets', 'List all DigitalOcean droplets (id, name, region, size, status, IPs).', {}, async () => {
  try {
    const r = await doRequest('GET', '/droplets?per_page=200');
    return ok(r.droplets.map((d) => ({
      id: d.id, name: d.name, region: d.region.slug, size: d.size_slug,
      status: d.status, vcpus: d.vcpus, memory_mb: d.memory, disk_gb: d.disk,
      vpc_uuid: d.vpc_uuid,
      public_ip: (d.networks.v4.find((n) => n.type === 'public') || {}).ip_address || null,
      private_ip: (d.networks.v4.find((n) => n.type === 'private') || {}).ip_address || null,
    })));
  } catch (e) { return fail(e); }
});

server.tool(
  'do_get_droplet', 'Get full detail for one DigitalOcean droplet.',
  { id: z.number().int().describe('Droplet id') },
  async ({ id }) => {
    try { return ok((await doRequest('GET', `/droplets/${id}`)).droplet); } catch (e) { return fail(e); }
  }
);

server.tool(
  'do_power',
  'Power a droplet on or off (graceful shutdown / power_on / reboot).',
  {
    id: z.number().int(),
    action: z.enum(['power_on', 'power_off', 'shutdown', 'reboot']).describe('shutdown = graceful, power_off = hard'),
  },
  async ({ id, action }) => {
    try { return ok((await doRequest('POST', `/droplets/${id}/actions`, { type: action })).action); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_snapshot', 'Take a snapshot of a droplet (droplet should be powered off for consistency).',
  { id: z.number().int(), name: z.string().describe('Snapshot name') },
  async ({ id, name }) => {
    try { return ok((await doRequest('POST', `/droplets/${id}/actions`, { type: 'snapshot', name })).action); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_resize',
  'Resize a droplet (must be powered off first). disk=true grows disk permanently (irreversible).',
  {
    id: z.number().int(),
    size: z.string().describe('Target size slug, e.g. s-4vcpu-8gb'),
    disk: z.boolean().default(false).describe('true = full resize incl. disk (permanent); false = CPU/RAM only'),
  },
  async ({ id, size, disk }) => {
    try { return ok((await doRequest('POST', `/droplets/${id}/actions`, { type: 'resize', size, disk })).action); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_action_status', 'Check the status of a droplet action (in-progress/completed/errored).',
  { id: z.number().int(), action_id: z.number().int() },
  async ({ id, action_id }) => {
    try { return ok((await doRequest('GET', `/droplets/${id}/actions/${action_id}`)).action); }
    catch (e) { return fail(e); }
  }
);

server.tool('do_list_snapshots', 'List DigitalOcean snapshots.', {}, async () => {
  try { return ok((await doRequest('GET', '/snapshots?per_page=200')).snapshots); } catch (e) { return fail(e); }
});

server.tool('do_list_firewalls', 'List DigitalOcean cloud firewalls and their rules.', {}, async () => {
  try { return ok((await doRequest('GET', '/firewalls')).firewalls); } catch (e) { return fail(e); }
});

server.tool(
  'do_create_droplet',
  'Create a new DigitalOcean droplet. Returns the created droplet (provisioning).',
  {
    name: z.string(),
    region: z.string().describe('e.g. fra1'),
    size: z.string().describe('e.g. s-2vcpu-4gb'),
    image: z.string().describe('image slug or id, e.g. ubuntu-22-04-x64'),
    ssh_keys: z.array(z.union([z.string(), z.number()])).optional().describe('SSH key ids or fingerprints'),
    vpc_uuid: z.string().optional(),
    tags: z.array(z.string()).optional(),
  },
  async (a) => {
    try { return ok((await doRequest('POST', '/droplets', a)).droplet); } catch (e) { return fail(e); }
  }
);

server.tool(
  'do_delete_droplet', 'DESTRUCTIVE: permanently delete a droplet.',
  { id: z.number().int(), confirm: z.literal(true).describe('Must be true to proceed') },
  async ({ id }) => {
    try { await doRequest('DELETE', `/droplets/${id}`); return ok(`Droplet ${id} deleted.`); }
    catch (e) { return fail(e); }
  }
);

// ───────────────── Oracle Cloud (OCI) tools ─────────────────

server.tool(
  'oci_list_availability_domains', 'List OCI availability domains in a compartment/tenancy.',
  { compartment_id: z.string().optional().describe('Compartment OCID; defaults to OCI_DEFAULT_COMPARTMENT') },
  async ({ compartment_id }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      return ok(await ociRun(['iam', 'availability-domain', 'list', '-c', c]));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_list_instances', 'List OCI compute instances in a compartment.',
  { compartment_id: z.string().optional() },
  async ({ compartment_id }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      return ok(await ociRun(['compute', 'instance', 'list', '-c', c]));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_instance_action', 'Start/stop/reset an OCI compute instance.',
  {
    instance_id: z.string().describe('Instance OCID'),
    action: z.enum(['START', 'STOP', 'SOFTSTOP', 'RESET', 'SOFTRESET']),
  },
  async ({ instance_id, action }) => {
    try { return ok(await ociRun(['compute', 'instance', 'action', '--instance-id', instance_id, '--action', action])); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_run',
  'Run an arbitrary OCI CLI command. Pass args as an array, e.g. ["compute","image","list","-c","<ocid>"]. JSON output + profile are added automatically.',
  { args: z.array(z.string()).describe('OCI CLI argument vector (without the leading "oci")') },
  async ({ args }) => {
    try { return ok(await ociRun(args)); } catch (e) { return fail(e); }
  }
);

// ───────────────── DigitalOcean — networking & firewalls ─────────────────

server.tool('do_list_ssh_keys', 'List DigitalOcean SSH keys (id, name, fingerprint).', {}, async () => {
  try {
    const r = await doRequest('GET', '/account/keys?per_page=200');
    return ok(r.ssh_keys.map((k) => ({ id: k.id, name: k.name, fingerprint: k.fingerprint })));
  } catch (e) { return fail(e); }
});

server.tool('do_list_vpcs', 'List DigitalOcean VPCs.', {}, async () => {
  try { return ok((await doRequest('GET', '/vpcs?per_page=200')).vpcs); } catch (e) { return fail(e); }
});

server.tool(
  'do_create_vpc', 'Create a DigitalOcean VPC in a region.',
  {
    name: z.string(),
    region: z.string().describe('e.g. fra1'),
    ip_range: z.string().optional().describe('CIDR, e.g. 10.10.0.0/24 (auto if omitted)'),
  },
  async (a) => {
    try { return ok((await doRequest('POST', '/vpcs', a)).vpc); } catch (e) { return fail(e); }
  }
);

server.tool('do_list_reserved_ips', 'List DigitalOcean reserved (floating) IPs.', {}, async () => {
  try { return ok((await doRequest('GET', '/reserved_ips?per_page=200')).reserved_ips); } catch (e) { return fail(e); }
});

server.tool(
  'do_create_reserved_ip', 'Reserve a floating IP — either in a region or bound to a droplet.',
  {
    region: z.string().optional().describe('Region slug (mutually exclusive with droplet_id)'),
    droplet_id: z.number().int().optional().describe('Assign immediately to this droplet'),
  },
  async ({ region, droplet_id }) => {
    try {
      if (!region && !droplet_id) throw new Error('Provide region or droplet_id');
      const body = droplet_id ? { droplet_id } : { region };
      return ok((await doRequest('POST', '/reserved_ips', body)).reserved_ip);
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'do_assign_reserved_ip', 'Assign an existing reserved IP to a droplet.',
  { ip: z.string().describe('The reserved IP address'), droplet_id: z.number().int() },
  async ({ ip, droplet_id }) => {
    try { return ok((await doRequest('POST', `/reserved_ips/${ip}/actions`, { type: 'assign', droplet_id })).action); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_create_firewall',
  'Create a DigitalOcean cloud firewall. Rules are DO-format objects. Example inbound rule: '
  + '{"protocol":"tcp","ports":"11434","sources":{"addresses":["10.0.0.0/8"]}}.',
  {
    name: z.string(),
    inbound_rules: z.array(z.record(z.any())).optional(),
    outbound_rules: z.array(z.record(z.any())).optional(),
    droplet_ids: z.array(z.number().int()).optional().describe('Droplets to attach on creation'),
    tags: z.array(z.string()).optional(),
  },
  async (a) => {
    try { return ok((await doRequest('POST', '/firewalls', a)).firewall); } catch (e) { return fail(e); }
  }
);

server.tool(
  'do_assign_firewall', 'Attach droplets to an existing cloud firewall.',
  { firewall_id: z.string(), droplet_ids: z.array(z.number().int()) },
  async ({ firewall_id, droplet_ids }) => {
    try { await doRequest('POST', `/firewalls/${firewall_id}/droplets`, { droplet_ids }); return ok('Droplets attached.'); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_add_firewall_rules', 'Add inbound/outbound rules to an existing firewall.',
  {
    firewall_id: z.string(),
    inbound_rules: z.array(z.record(z.any())).optional(),
    outbound_rules: z.array(z.record(z.any())).optional(),
  },
  async ({ firewall_id, inbound_rules, outbound_rules }) => {
    try {
      await doRequest('POST', `/firewalls/${firewall_id}/rules`, { inbound_rules, outbound_rules });
      return ok('Rules added.');
    } catch (e) { return fail(e); }
  }
);

// ───────────────── Oracle Cloud — networking & launch ─────────────────

server.tool(
  'oci_list_vcns', 'List OCI VCNs in a compartment.',
  { compartment_id: z.string().optional() },
  async ({ compartment_id }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      return ok(await ociRun(['network', 'vcn', 'list', '-c', c]));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_list_subnets', 'List OCI subnets in a compartment (optionally within a VCN).',
  { compartment_id: z.string().optional(), vcn_id: z.string().optional() },
  async ({ compartment_id, vcn_id }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      const args = ['network', 'subnet', 'list', '-c', c];
      if (vcn_id) args.push('--vcn-id', vcn_id);
      return ok(await ociRun(args));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_list_images', 'List OCI compute images, filterable by OS / version / shape.',
  {
    compartment_id: z.string().optional(),
    operating_system: z.string().optional().describe('e.g. "Canonical Ubuntu"'),
    operating_system_version: z.string().optional().describe('e.g. "22.04"'),
    shape: z.string().optional().describe('e.g. VM.Standard.A1.Flex'),
  },
  async ({ compartment_id, operating_system, operating_system_version, shape }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      const args = ['compute', 'image', 'list', '-c', c, '--sort-by', 'TIMECREATED'];
      if (operating_system) args.push('--operating-system', operating_system);
      if (operating_system_version) args.push('--operating-system-version', operating_system_version);
      if (shape) args.push('--shape', shape);
      return ok(await ociRun(args));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_launch_instance',
  'Launch an OCI compute instance. For flex shapes pass ocpus + memory_gb. Provide either '
  + 'ssh_authorized_keys_file (path) or ssh_public_key (text). Does not wait for RUNNING.',
  {
    compartment_id: z.string().optional(),
    availability_domain: z.string().describe('e.g. "kCMB:EU-FRANKFURT-1-AD-1"'),
    shape: z.string().describe('e.g. VM.Standard.A1.Flex'),
    image_id: z.string(),
    subnet_id: z.string(),
    display_name: z.string().default('instance'),
    assign_public_ip: z.boolean().default(true),
    ocpus: z.number().optional().describe('Flex shapes only'),
    memory_gb: z.number().optional().describe('Flex shapes only'),
    ssh_authorized_keys_file: z.string().optional(),
    ssh_public_key: z.string().optional(),
  },
  async (a) => {
    try {
      const c = compartment(a.compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      const args = [
        'compute', 'instance', 'launch', '-c', c,
        '--availability-domain', a.availability_domain,
        '--shape', a.shape,
        '--image-id', a.image_id,
        '--subnet-id', a.subnet_id,
        '--assign-public-ip', String(a.assign_public_ip),
        '--display-name', a.display_name,
      ];
      if (a.ocpus != null || a.memory_gb != null) {
        const sc = {};
        if (a.ocpus != null) sc.ocpus = a.ocpus;
        if (a.memory_gb != null) sc.memoryInGBs = a.memory_gb;
        args.push('--shape-config', JSON.stringify(sc));
      }
      if (a.ssh_authorized_keys_file) args.push('--ssh-authorized-keys-file', a.ssh_authorized_keys_file);
      else if (a.ssh_public_key) args.push('--metadata', JSON.stringify({ ssh_authorized_keys: a.ssh_public_key }));
      return ok(await ociRun(args, { timeoutMs: 180000 }));
    } catch (e) { return fail(e); }
  }
);

// ───────────────── DigitalOcean — DNS & load balancers ─────────────────

server.tool('do_list_domains', 'List DigitalOcean domains.', {}, async () => {
  try { return ok((await doRequest('GET', '/domains?per_page=200')).domains); } catch (e) { return fail(e); }
});

server.tool(
  'do_list_dns_records', 'List DNS records for a domain.',
  { domain: z.string().describe('e.g. medime.dev'), type: z.string().optional().describe('Filter, e.g. A, CNAME') },
  async ({ domain, type }) => {
    try {
      const r = await doRequest('GET', `/domains/${domain}/records?per_page=200`);
      let recs = r.domain_records;
      if (type) recs = recs.filter((x) => x.type === type.toUpperCase());
      return ok(recs);
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'do_create_dns_record', 'Create a DNS record on a domain.',
  {
    domain: z.string(),
    type: z.string().describe('A, AAAA, CNAME, TXT, MX, etc.'),
    name: z.string().describe('Subdomain or @ for root'),
    data: z.string().describe('Record value (IP, target, text)'),
    ttl: z.number().int().default(3600),
    priority: z.number().int().optional().describe('For MX/SRV'),
  },
  async ({ domain, ...rec }) => {
    try { return ok((await doRequest('POST', `/domains/${domain}/records`, rec)).domain_record); }
    catch (e) { return fail(e); }
  }
);

server.tool(
  'do_delete_dns_record', 'Delete a DNS record by id.',
  { domain: z.string(), record_id: z.number().int(), confirm: z.literal(true) },
  async ({ domain, record_id }) => {
    try { await doRequest('DELETE', `/domains/${domain}/records/${record_id}`); return ok('Record deleted.'); }
    catch (e) { return fail(e); }
  }
);

server.tool('do_list_load_balancers', 'List DigitalOcean load balancers.', {}, async () => {
  try { return ok((await doRequest('GET', '/load_balancers?per_page=200')).load_balancers); } catch (e) { return fail(e); }
});

server.tool(
  'do_create_load_balancer',
  'Create a DigitalOcean load balancer. forwarding_rules are DO-format objects, e.g. '
  + '{"entry_protocol":"https","entry_port":443,"target_protocol":"http","target_port":80}.',
  {
    name: z.string(),
    region: z.string(),
    forwarding_rules: z.array(z.record(z.any())),
    droplet_ids: z.array(z.number().int()).optional(),
    vpc_uuid: z.string().optional(),
  },
  async (a) => {
    try { return ok((await doRequest('POST', '/load_balancers', a)).load_balancer); } catch (e) { return fail(e); }
  }
);

// ───────────────── Oracle Cloud — volumes & work requests ─────────────────

server.tool(
  'oci_list_block_volumes', 'List OCI block volumes in a compartment.',
  { compartment_id: z.string().optional(), availability_domain: z.string().optional() },
  async ({ compartment_id, availability_domain }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      const args = ['bv', 'volume', 'list', '-c', c];
      if (availability_domain) args.push('--availability-domain', availability_domain);
      return ok(await ociRun(args));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_list_work_requests', 'List OCI work requests in a compartment (async operation tracking).',
  { compartment_id: z.string().optional() },
  async ({ compartment_id }) => {
    try {
      const c = compartment(compartment_id);
      if (!c) throw new Error('compartment_id required (or set OCI_DEFAULT_COMPARTMENT)');
      return ok(await ociRun(['work-requests', 'work-request', 'list', '-c', c]));
    } catch (e) { return fail(e); }
  }
);

server.tool(
  'oci_get_work_request', 'Get the status/progress of one OCI work request.',
  { work_request_id: z.string() },
  async ({ work_request_id }) => {
    try { return ok(await ociRun(['work-requests', 'work-request', 'get', '--work-request-id', work_request_id])); }
    catch (e) { return fail(e); }
  }
);

// ---------------------------------------------------------------------------
// Selftest / start
// ---------------------------------------------------------------------------

if (process.argv.includes('--selftest')) {
  (async () => {
    try {
      const acct = (await doRequest('GET', '/account')).account;
      process.stdout.write(`DO selftest OK: status=${acct.status} droplet_limit=${acct.droplet_limit}\n`);
    } catch (e) {
      process.stdout.write(`DO selftest FAIL: ${e.message}\n`);
    }
    try {
      const oci = await ociRun(['iam', 'region', 'list']);
      const n = Array.isArray(oci?.data) ? oci.data.length : 'n/a';
      process.stdout.write(`OCI selftest OK: regions=${n}\n`);
    } catch (e) {
      process.stdout.write(`OCI selftest (skipped/failed): ${e.message}\n`);
    }
    process.exit(0);
  })();
} else {
  const transport = new StdioServerTransport();
  await server.connect(transport);
  process.stderr.write('medime-infra MCP server running on stdio\n');
}
