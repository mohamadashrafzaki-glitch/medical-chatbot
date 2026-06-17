const jwt = require('jsonwebtoken');

// Short-lived, view-scoped token for an encrypted R2 object key. Embedded in
// result payloads so the app/portal can open a decrypted file via a plain URL
// (no Authorization header needed for <a href> / launchUrl). The signed token
// is the capability — only the user we issued it to received the URL.
function signFileToken(fileKey, userId) {
  if (!fileKey) return null;
  return jwt.sign({ k: fileKey, u: userId, p: 'file-view' }, process.env.JWT_SECRET, { expiresIn: '20m' });
}

// Derive the R2 object key from a stored value: a full file_url
// (R2_PUBLIC_URL/<key>) or a raw key. Returns null for the legacy
// `pending:<name>` placeholder or anything unparseable.
function keyFromStored(stored) {
  if (!stored || typeof stored !== 'string') return null;
  if (stored.startsWith('pending:')) return null;
  if (/^https?:\/\//i.test(stored)) {
    try {
      const u = new URL(stored);
      return decodeURIComponent(u.pathname.replace(/^\/+/, ''));
    } catch (_) {
      return null;
    }
  }
  return stored;
}

// Absolute view URL for a stored file (or null). Uses the caller's own
// host/proto (trust proxy is enabled) so the link is reachable by the same
// client — web dashboards and the mobile app alike.
function fileViewUrl(req, stored, userId) {
  const key = keyFromStored(stored);
  if (!key) return null;
  const base = `${req.protocol}://${req.get('host')}`;
  return `${base}/api/files/view?token=${signFileToken(key, userId)}`;
}

// Short-lived token to render a structured lab result (lab_results.id) as a PDF
// on the fly, for results entered item-by-item (no uploaded document).
function labResultPdfToken(resultId) {
  if (!resultId) return null;
  return jwt.sign({ rid: resultId, p: 'lab-pdf' }, process.env.JWT_SECRET, { expiresIn: '20m' });
}

function labResultPdfUrl(req, resultId) {
  if (!resultId) return null;
  const base = `${req.protocol}://${req.get('host')}`;
  return `${base}/api/files/lab-result-pdf?token=${labResultPdfToken(resultId)}`;
}

// Pick the right viewable document URL for a result row: a decrypted view of an
// uploaded file when present, otherwise an on-the-fly PDF of the structured
// items, otherwise null.
function resultDocumentUrl(req, { storedFileUrl, userId, resultId }) {
  if (storedFileUrl) return fileViewUrl(req, storedFileUrl, userId);
  if (resultId) return labResultPdfUrl(req, resultId);
  return null;
}

module.exports = {
  signFileToken,
  keyFromStored,
  fileViewUrl,
  labResultPdfToken,
  labResultPdfUrl,
  resultDocumentUrl,
};
