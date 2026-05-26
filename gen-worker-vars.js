// Generate JSON vars for file-service swarm workers
const path = require('path');
const workers = [
  { id: 0, task: 'Add pytest suite covering encrypt→upload→download→decrypt round-trip with `STORAGE_BACKEND=local`; assert IV uniqueness across uploads' },
  { id: 1, task: 'Stream uploads instead of buffering whole file in memory — current implementation blocks on large `.dcm` files' },
  { id: 2, task: 'Add HMAC-SHA256 integrity check stored alongside IV in R2 metadata; verify on download to detect tampering' },
  { id: 3, task: 'Add mutual TLS or shared-secret header between backend and file-service for defense-in-depth (currently only network isolation)' },
  { id: 4, task: 'Switch from sync `boto3` to `aioboto3` so uvicorn workers don\'t block on R2 calls' },
  { id: 5, task: 'Add Prometheus `/metrics` endpoint (upload count, decrypt failures, latency histogram); scrape from monitoring stack' },
  { id: 6, task: 'Add explicit MIME sniffing (`python-magic`) to validate uploaded bytes match claimed extension — extension-only check is bypassable' },
  { id: 7, task: 'Document key-rotation procedure: re-encrypt all existing R2 objects when `AES_ENCRYPTION_KEY` is rotated' },
];

const TENTACLE_ID = 'file-service';
const contextPath = process.env.OCTOGENT_TENTACLE_BASE
  ? path.join(process.env.OCTOGENT_TENTACLE_BASE, TENTACLE_ID)
  : path.resolve(__dirname, '.octogent', 'tentacles', TENTACLE_ID);
const idx = parseInt(process.argv[2]);

if (isNaN(idx) || idx < 0 || idx > 7) {
  console.error('Usage: node gen-worker-vars.js <0-7>');
  process.exit(1);
}

const w = workers[idx];
const tid = 'file-service-swarm-' + w.id;
const branch = 'octogent/' + tid;
const vars = {
  tentacleName: 'File Service',
  tentacleId: TENTACLE_ID,
  tentacleContextPath: contextPath,
  todoItemText: w.task,
  terminalId: tid,
  apiPort: '8787',
  workspaceContextIntro: 'You are working on an isolated worktree branch, not the main branch.',
  workspaceGuidelines: '- You are working in an isolated git worktree on branch `' + branch + '`. Make changes freely without worrying about conflicts with other agents.',
  commitGuidance: '- Commit your changes with a clear commit message describing what you did.',
  definitionOfDoneCommitStep: 'Changes are committed with a descriptive message.',
  workspaceReminder: 'Commit.',
  parentTerminalId: 'file-service-swarm-parent',
  parentSection: '## Communication\n\nYour parent coordinator is at terminal `file-service-swarm-parent`.\nWhen you complete your task, report back:\n```bash\noctogent channel send file-service-swarm-parent "DONE: ' + w.task.slice(0, 60) + '..." --from ' + tid + '\n```\nIf you are blocked, ask for help:\n```bash\noctogent channel send file-service-swarm-parent "BLOCKED: <describe what you need>" --from ' + tid + '\n```'
};
process.stdout.write(JSON.stringify(vars));
