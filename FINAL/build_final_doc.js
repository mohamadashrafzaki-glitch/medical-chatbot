// MediMe Senior Project 1 Final Documentation Builder
// Structure mirrors template exactly: 1→2→3→4

const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  ImageRun, Header, Footer, AlignmentType, HeadingLevel, BorderStyle,
  WidthType, ShadingType, VerticalAlign, PageNumber, PageBreak,
  LevelFormat, TableOfContents
} = require('docx');
const fs = require('fs');
const path = require('path');

const FINAL = __dirname;
const MEDIME_ROOT = path.join(FINAL, '..');

// Page: A4, 2.5cm margins (standard SIM format)
const PAGE = {
  size: { width: 11906, height: 16838 },
  margin: { top: 1417, right: 1417, bottom: 1417, left: 1417 }
};
// Content width = 11906 - 2834 = 9072 DXA
const CW = 9072;

// Colors
const TEAL = '0D9488';
const DARK = '1F2937';
const MID  = '6B7280';
const LIGHT_BG = 'F0FDFA';
const HEADER_BG = '0D9488';
const ROW_ALT = 'F9FAFB';

const border = { style: BorderStyle.SINGLE, size: 1, color: 'D1D5DB' };
const borders = { top: border, bottom: border, left: border, right: border };
const noBorder = { style: BorderStyle.NONE, size: 0, color: 'FFFFFF' };
const noBorders = { top: noBorder, bottom: noBorder, left: noBorder, right: noBorder };

// ─── helpers ────────────────────────────────────────────────────────────────

function h1(text) {
  return new Paragraph({
    heading: HeadingLevel.HEADING_1,
    keepNext: true,
    spacing: { before: 360, after: 120 },
    children: [new TextRun({ text, bold: true, size: 28, color: DARK, font: 'Calibri' })]
  });
}

function h2(text) {
  return new Paragraph({
    heading: HeadingLevel.HEADING_2,
    keepNext: true,
    spacing: { before: 240, after: 80 },
    children: [new TextRun({ text, bold: true, size: 24, color: TEAL, font: 'Calibri' })]
  });
}

function body(text, opts = {}) {
  return new Paragraph({
    spacing: { before: 60, after: 80, line: 276 },
    alignment: AlignmentType.JUSTIFIED,
    children: [new TextRun({ text, size: 22, color: DARK, font: 'Calibri', ...opts })]
  });
}

function gap(n = 1) {
  return Array.from({ length: n }, () => new Paragraph({ spacing: { before: 0, after: 60 }, children: [new TextRun('')] }));
}

function pageBreak() {
  return new Paragraph({ children: [new PageBreak()] });
}

function hCell(text, width) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    borders,
    shading: { fill: HEADER_BG, type: ShadingType.CLEAR },
    margins: { top: 100, bottom: 100, left: 140, right: 140 },
    verticalAlign: VerticalAlign.CENTER,
    children: [new Paragraph({
      alignment: AlignmentType.CENTER,
      children: [new TextRun({ text, bold: true, size: 20, color: 'FFFFFF', font: 'Calibri' })]
    })]
  });
}

function dCell(text, width, shade = false, center = false) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    borders,
    shading: { fill: shade ? ROW_ALT : 'FFFFFF', type: ShadingType.CLEAR },
    margins: { top: 80, bottom: 80, left: 140, right: 140 },
    verticalAlign: VerticalAlign.CENTER,
    children: [new Paragraph({
      alignment: center ? AlignmentType.CENTER : AlignmentType.LEFT,
      children: [new TextRun({ text, size: 20, color: DARK, font: 'Calibri' })]
    })]
  });
}

function tableRow(cells) {
  return new TableRow({ children: cells, cantSplit: true });
}

// ─── LOGOS ──────────────────────────────────────────────────────────────────

function loadImg(p) {
  try { return fs.readFileSync(p); } catch { return null; }
}

const logoMediMe = loadImg(path.join(MEDIME_ROOT, 'medime_app', 'assets', 'images', 'app_logo.png'));
const logoSim    = loadImg(path.join(FINAL, 'sim_logo.jpg'));
const logoAlex   = loadImg(path.join(FINAL, 'alex_logo.png'));

function logoImg(data, ext, w, h) {
  if (!data) return new TextRun('');
  return new ImageRun({ type: ext, data, transformation: { width: w, height: h },
    altText: { title: 'Logo', description: 'Logo', name: 'Logo' } });
}

// Cover page
function buildCover() {
  const rows = [];

  // Three logos in a row using a table
  const logoRow = new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: [Math.round(CW/3), Math.round(CW/3), CW - 2*Math.round(CW/3)],
    rows: [tableRow([
      new TableCell({ borders: noBorders, width: { size: Math.round(CW/3), type: WidthType.DXA },
        children: [new Paragraph({ alignment: AlignmentType.CENTER,
          children: [logoImg(logoAlex, 'png', 90, 90)] })] }),
      new TableCell({ borders: noBorders, width: { size: Math.round(CW/3), type: WidthType.DXA },
        children: [new Paragraph({ alignment: AlignmentType.CENTER,
          children: [logoImg(logoMediMe, 'png', 90, 90)] })] }),
      new TableCell({ borders: noBorders, width: { size: CW - 2*Math.round(CW/3), type: WidthType.DXA },
        children: [new Paragraph({ alignment: AlignmentType.CENTER,
          children: [logoImg(logoSim, 'jpg', 90, 90)] })] }),
    ])]
  });

  rows.push(
    new Paragraph({ spacing: { before: 1800, after: 0 }, children: [new TextRun('')] }),
    logoRow,
    new Paragraph({ spacing: { before: 600, after: 0 }, children: [new TextRun('')] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 200, after: 80 },
      children: [new TextRun({ text: 'Alexandria University — Faculty of Engineering', size: 22, font: 'Calibri', color: MID })] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 0, after: 80 },
      children: [new TextRun({ text: 'Systems & Information Management Department', size: 22, font: 'Calibri', color: MID })] }),
    new Paragraph({ spacing: { before: 480, after: 0 }, children: [new TextRun('')] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 0, after: 120 },
      children: [new TextRun({ text: 'MediMe', bold: true, size: 56, font: 'Calibri', color: TEAL })] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 0, after: 80 },
      children: [new TextRun({ text: 'AI-Powered Mobile Healthcare Platform', size: 28, font: 'Calibri', color: DARK })] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 40, after: 0 },
      children: [new TextRun({ text: 'Senior Project 1 — Final Documentation', size: 24, font: 'Calibri', color: MID })] }),
    new Paragraph({ spacing: { before: 600, after: 0 }, children: [new TextRun('')] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 0, after: 60 },
      children: [new TextRun({ text: 'Prepared by: MediMe Team', size: 22, font: 'Calibri', color: DARK })] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 0, after: 60 },
      children: [new TextRun({ text: 'Academic Year: 2025 – 2026', size: 22, font: 'Calibri', color: DARK })] }),
    pageBreak()
  );
  return rows;
}

// ─── SECTION 1: INTRODUCTION ────────────────────────────────────────────────

function buildSection1() {
  const rows = [];
  rows.push(h1('1. Introduction'), ...gap());

  // 1a. Motivation
  rows.push(h2('1.a  Motivation'));
  rows.push(body('Egypt\'s healthcare system faces significant strain: overcrowded hospitals, long waiting times, fragmented patient records, and low medication adherence. Patients must navigate multiple, disconnected systems to book appointments, receive lab results, manage prescriptions, and monitor family health — with no single digital solution bridging these gaps in the Egyptian and MENA context.'));
  rows.push(...gap());

  // 1b. Problem Statement
  rows.push(h2('1.b  Problem Statement'));
  rows.push(body('Current health applications are either single-purpose (medication trackers, appointment bookers) or English-only platforms designed for Western markets. No integrated, bilingual, AI-augmented platform exists that serves patients, doctors, laboratories, pharmacies, and hospital administrators within a unified ecosystem. Patients lack real-time access to their medical history, families have no centralized health dashboard, and healthcare providers lack tools for digital appointment management and referral tracking.'));
  rows.push(...gap());

  // 1c. Goals
  rows.push(h2('1.c  Goals of the Project'));
  const goals = [
    'Provide a unified mobile platform for patients to book appointments, receive AI-powered symptom triage, manage medications, and track family health.',
    'Enable doctors, labs, pharmacies, and hospitals to manage their workflows through role-specific web dashboards.',
    'Implement a bilingual (Arabic / English) interface with RTL support for the MENA market.',
    'Ensure HIPAA/GDPR-compliant data security using AES-256-CBC encryption and role-based access control.',
    'Support offline operation with automatic sync when connectivity is restored.',
  ];
  goals.forEach((g, i) => rows.push(new Paragraph({
    numbering: { reference: 'goals', level: 0 },
    spacing: { before: 40, after: 40 },
    children: [new TextRun({ text: g, size: 22, font: 'Calibri', color: DARK })]
  })));
  rows.push(...gap());

  // 1d. Currently Available Solutions
  rows.push(h2('1.d  Currently Available Solutions'));
  rows.push(body('Several applications address partial aspects of MediMe\'s scope. WebMD provides health information but lacks appointment booking or AI consultation. K Health offers AI symptom checking but no medication reminders or family tracking. Symptomate is a symptom checker with no integration into the care pathway. Bearable focuses on health tracking and mood logging for chronic conditions. None of these solutions offer a fully integrated, bilingual platform for the Egyptian market.'));
  rows.push(...gap());

  // 1e. Features Matrix
  rows.push(h2('1.e  Feature Matrix — Competitive Comparison'));
  const fmCols = [Math.round(CW * 0.28), Math.round(CW * 0.12), Math.round(CW * 0.12), Math.round(CW * 0.16), Math.round(CW * 0.12), Math.round(CW * 0.20)];
  // Adjust last to reach CW
  fmCols[5] = CW - fmCols.slice(0,5).reduce((a,b)=>a+b,0);
  const fmHeaders = ['Feature', 'WebMD', 'K Health', 'Symptomate', 'Bearable', 'MediMe'];
  const fmData = [
    ['AI Consultation / Triage', '✗', '✓', '✓', '✗', '✓'],
    ['Medication Reminders', '✗', '✗', '✗', '✓', '✓'],
    ['Appointment Scheduling', '✗', '✗', '✗', '✗', '✓'],
    ['Lab Referral Tracking', '✗', '✗', '✗', '✗', '✓'],
    ['Family Health Monitoring', '✗', '✗', '✗', '✗', '✓'],
    ['Emergency Card', '✗', '✗', '✗', '✗', '✓'],
    ['Doctor / Provider Integration', '✗', '✓', '✗', '✗', '✓'],
    ['Bilingual (Arabic / English)', '✗', '✗', '✗', '✗', '✓'],
    ['Offline Mode', '✗', '✗', '✗', '✗', '✓'],
    ['Multi-Role Web Dashboards', '✗', '✗', '✗', '✗', '✓'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: fmCols,
    rows: [
      tableRow(fmHeaders.map((h, i) => hCell(h, fmCols[i]))),
      ...fmData.map((row, ri) => tableRow(row.map((cell, i) => dCell(cell, fmCols[i], ri % 2 === 1, i > 0))))
    ]
  }));
  rows.push(...gap());

  // 1f. Development Methodology
  rows.push(h2('1.f  Software Development Methodology'));
  rows.push(body('MediMe was developed using the Agile / Scrum methodology with two-week sprints. Scrum was chosen because it accommodates evolving requirements — particularly the iterative refinement of DoctorBot\'s triage logic and the survey-driven prioritization of features. Each sprint began with backlog grooming, proceeded through daily standups, and concluded with a sprint review and retrospective. User story acceptance criteria were mapped directly to functional requirements, ensuring traceability from survey findings to implemented features. This iterative approach allowed the team to validate each module (authentication, medication management, appointment workflow, DoctorBot) incrementally before integration.'));
  rows.push(...gap());

  return rows;
}

// ─── SECTION 2: REQUIREMENTS ANALYSIS ───────────────────────────────────────

function buildSection2() {
  const rows = [];
  rows.push(pageBreak(), h1('2. Requirements Analysis'), ...gap());

  // 2a. Surveys
  rows.push(h2('2.a  Survey Methodology'));
  rows.push(body('A bilingual structured survey ("MediMe Mobile Application User Acceptance Survey") was distributed in Arabic and English between January 10–23, 2026, yielding 85 valid responses across multiple age groups. The survey covered four modules: (1) respondent demographics, (2) healthcare pain points using a three-level ordinal scale, (3) feature agreement ratings on a five-point Likert scale, and (4) overall adoption likelihood. Responses were collected via Google Forms and aggregated for quantitative analysis.'));
  rows.push(...gap());

  // 2b. Results (charts reference)
  rows.push(h2('2.b  Survey Results'));

  // Key stats table
  const statCols = [Math.round(CW * 0.45), CW - Math.round(CW * 0.45)];
  const statData = [
    ['Total respondents', '85'],
    ['Primary age group', '18–35 years (majority)'],
    ['Adoption likelihood (avg)', '4.4 / 5.0'],
    ['Top pain point', 'Hospital overcrowding / long wait times'],
    ['Highest-rated feature', 'Prescription refill reminders — 93.3% agreement'],
    ['Second-highest feature', 'Medication / dose reminders — 86.7% agreement'],
    ['Family health tracking', '86.7% agreement'],
    ['Bilingual support', '80.0% agreement'],
    ['AI consultation acceptance', '53.3% (as triage assistant)'],
    ['AI diagnostic trust', '26.7% (validates triage-only positioning)'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: statCols,
    rows: [
      tableRow([hCell('Finding', statCols[0]), hCell('Result', statCols[1])]),
      ...statData.map((r, i) => tableRow([dCell(r[0], statCols[0], i%2===1), dCell(r[1], statCols[1], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 2c. Discussion
  rows.push(h2('2.c  Discussion of Results'));
  rows.push(body('The survey confirms three primary design mandates: (1) medication management is the highest-priority feature — 93.3% agreement on refill reminders validates the dual-engine architecture (backend scheduler + Flutter local notifications); (2) family health tracking at 86.7% confirms multi-user household management as a first-class feature; (3) the 26.7% trust in AI diagnostics validates DoctorBot\'s positioning as a triage assistant, not a diagnostician — it suggests medical specialties and differential considerations, never prescribes. The dominant barrier to care (long wait times) directly motivates the appointment scheduling module.'));
  rows.push(...gap());

  // 2d. Functional Requirements
  rows.push(h2('2.d  Functional Requirements'));
  const frCols = [Math.round(CW*0.10), Math.round(CW*0.58), Math.round(CW*0.32)];
  frCols[2] = CW - frCols[0] - frCols[1];
  const frData = [
    ['FR-01', 'User registration and authentication with JWT (short-lived access + hashed refresh token); lock after 5 failed attempts', 'High'],
    ['FR-02', 'Medication management: add, edit, delete medications; automated dose and refill reminders via backend worker and push notification', 'High'],
    ['FR-03', 'AI-powered symptom triage (DoctorBot): LangGraph state machine suggests specialist and differential considerations; red-flag gate escalates emergencies', 'High'],
    ['FR-04', 'Appointment scheduling with full status workflow: pending → confirmed → completed | cancelled | no_show; double-booking prevention', 'High'],
    ['FR-05', 'Lab referral pipeline: doctor creates referral, lab uploads result, patient notified via FCM push and Socket.IO', 'High'],
    ['FR-06', 'Family health monitoring: multi-user profiles, vital tracking, shared medication and appointment history', 'Medium'],
    ['FR-07', 'Emergency card and alert system: stores critical health info accessible without login', 'Medium'],
    ['FR-08', 'Bilingual support (Arabic / English) with RTL layout; Flutter gen-l10n internationalization', 'High'],
    ['FR-09', 'Offline data sync: local SQLite cache with automatic reconciliation on reconnect', 'Medium'],
    ['FR-10', 'Role-based access: patient (mobile only), doctor, lab, pharmacy, hospital, admin, super-admin; each with scoped permissions', 'High'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: frCols,
    rows: [
      tableRow([hCell('ID', frCols[0]), hCell('Requirement', frCols[1]), hCell('Priority', frCols[2])]),
      ...frData.map((r, i) => tableRow([dCell(r[0], frCols[0], i%2===1, true), dCell(r[1], frCols[1], i%2===1), dCell(r[2], frCols[2], i%2===1, true)]))
    ]
  }));
  rows.push(...gap());

  // 2e. Non-Functional Requirements
  rows.push(h2('2.e  Non-Functional Requirements'));
  const nfrCols = [Math.round(CW*0.10), Math.round(CW*0.38), Math.round(CW*0.52)];
  nfrCols[2] = CW - nfrCols[0] - nfrCols[1];
  const nfrData = [
    ['NFR-01', 'Performance', 'API response < 500 ms (p95); page load < 2 s; supports 1,000 concurrent users'],
    ['NFR-02', 'Security', 'AES-256-CBC encryption on all sensitive columns; HIPAA/GDPR compliance; audit logging on all data modifications'],
    ['NFR-03', 'Reliability', '99.9% uptime target; automated PostgreSQL backups; Docker-based fault isolation'],
    ['NFR-04', 'Usability', 'Intuitive mobile-first UI; onboarding in < 3 steps; accessible color contrast ratios'],
    ['NFR-05', 'Compatibility', 'iOS 14+ and Android 10+ (Flutter cross-platform); responsive web dashboards for all modern browsers'],
    ['NFR-06', 'Maintainability', 'Modular Clean Architecture (Flutter BLoC + Repository); Express route modules; sequential DB migrations with idempotency guards'],
    ['NFR-07', 'Privacy', 'Patient data access requires explicit consent; analytics anonymized; no PII in server logs'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: nfrCols,
    rows: [
      tableRow([hCell('ID', nfrCols[0]), hCell('Requirement', nfrCols[1]), hCell('Metric / Standard', nfrCols[2])]),
      ...nfrData.map((r, i) => tableRow([dCell(r[0], nfrCols[0], i%2===1, true), dCell(r[1], nfrCols[1], i%2===1), dCell(r[2], nfrCols[2], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 2f. Use Case Diagrams
  rows.push(h2('2.f  Use Case Diagrams'));
  rows.push(body('Use case diagrams illustrating all actor interactions (Patient, Doctor, Lab Technician, Pharmacist, Hospital Admin, System Admin) are provided in the supplementary file MediMe_UML_Diagrams.html. Key actors and primary use cases are summarised below.'));

  const ucCols = [Math.round(CW*0.30), CW - Math.round(CW*0.30)];
  const ucData = [
    ['Patient', 'Register/login, book appointment, chat with DoctorBot, manage medications, view family health, access emergency card, view medical history, receive lab results'],
    ['Doctor', 'View schedule, confirm/complete appointments, write diagnosis, create referrals, prescribe medications'],
    ['Lab Technician', 'View assigned referrals, upload test results, notify patient via system'],
    ['Pharmacist', 'View prescriptions, update medication stock, process refill requests'],
    ['Hospital Admin', 'Manage doctors and schedules, view analytics dashboard'],
    ['System Admin', 'Manage all users, assign permissions, view audit logs, configure platform'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: ucCols,
    rows: [
      tableRow([hCell('Actor', ucCols[0]), hCell('Primary Use Cases', ucCols[1])]),
      ...ucData.map((r, i) => tableRow([dCell(r[0], ucCols[0], i%2===1), dCell(r[1], ucCols[1], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  return rows;
}

// ─── SECTION 3: DESIGN ───────────────────────────────────────────────────────

function buildSection3() {
  const rows = [];
  rows.push(pageBreak(), h1('3. Design'), ...gap());

  // 3a. Sequence Diagrams
  rows.push(h2('3.a  Sequence Diagrams'));
  rows.push(body('Full interactive sequence diagrams are provided in MediMe_UML_Diagrams.html. The five primary sequences are summarised below:'));
  const seqCols = [Math.round(CW*0.32), CW - Math.round(CW*0.32)];
  const seqData = [
    ['Patient Login', 'App → POST /api/auth/login → JWT issued → refresh token stored → response with access token'],
    ['Book Appointment', 'Patient selects slot → POST /api/appointments → SELECT FOR UPDATE checks conflict → confirmed response → FCM notification to doctor'],
    ['DoctorBot Triage', 'Patient sends symptoms → POST /api/doctorbot/chat → LangGraph red-flag gate → intent router → symptom extraction → inference engine → specialist suggestion returned'],
    ['Lab Referral Upload', 'Lab uploads file → PUT /api/appointments/referrals/:id/upload → file-service encrypts → R2 storage → status "uploaded" → FCM + Socket.IO to patient'],
    ['Medication Reminder', 'Backend worker polls medications table every 60 s → computes next reminder → inserts scheduled_reminders → Firebase FCM dispatched → Flutter shows local notification'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: seqCols,
    rows: [
      tableRow([hCell('Sequence', seqCols[0]), hCell('Flow Summary', seqCols[1])]),
      ...seqData.map((r, i) => tableRow([dCell(r[0], seqCols[0], i%2===1), dCell(r[1], seqCols[1], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 3b. ERD
  rows.push(h2('3.b  Entity-Relationship Diagram (ERD)'));
  rows.push(body('The complete ERD is provided in MediMe_ERD_DFD_State_Diagrams.html. The database consists of 35+ tables and 13 enumerations. Core entity groups:'));
  const erdCols = [Math.round(CW*0.32), CW - Math.round(CW*0.32)];
  const erdData = [
    ['Users & Auth', 'users, user_sessions, admin_permissions, provider_invites'],
    ['Clinical', 'appointments, medical_histories, referrals, followup_reminders'],
    ['Medications', 'medications, scheduled_reminders, medication_logs'],
    ['Family', 'families, family_members, family_health_metrics'],
    ['Providers', 'hospitals, hospital_doctors, pharmacies, laboratories'],
    ['Billing & CRM', 'subscriptions, crm_patients, crm_interactions'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: erdCols,
    rows: [
      tableRow([hCell('Entity Group', erdCols[0]), hCell('Tables', erdCols[1])]),
      ...erdData.map((r, i) => tableRow([dCell(r[0], erdCols[0], i%2===1), dCell(r[1], erdCols[1], i%2===1)]))
    ]
  }));
  rows.push(body('Sensitive columns (e.g., diagnosis_encrypted, notes_encrypted, patient_name) use AES-256-CBC encryption at the application layer. All tables include updated_at triggers.'));
  rows.push(...gap());

  // 3c. Data Flow Diagrams
  rows.push(h2('3.c  Data Flow Diagrams (DFD Level 0 and Level 1)'));
  rows.push(body('Full DFDs (Level 0 context diagram and Level 1 decomposition) are provided in MediMe_ERD_DFD_State_Diagrams.html.'));
  rows.push(body('Level 0 (Context): External entities — Patient (mobile app), Provider (web dashboard), Admin (web dashboard) — interact with the MediMe system. The system interfaces with Firebase FCM (push notifications), Cloudflare R2 (file storage), Google Gemini / Ollama (LLM routing), and PostgreSQL (data store).'));
  rows.push(body('Level 1 (Decomposition): The system decomposes into five major processes: (1) Authentication & RBAC, (2) Appointment & Clinical Workflow, (3) Medication Reminder Engine, (4) DoctorBot Triage Engine, (5) File Upload & Storage Pipeline. Each process has defined data stores and data flows to/from external entities.'));
  rows.push(...gap());

  // 3d. State Diagrams
  rows.push(h2('3.d  State Diagrams'));
  rows.push(body('State diagrams for the appointment lifecycle and referral lifecycle are provided in MediMe_ERD_DFD_State_Diagrams.html.'));
  const stateCols = [Math.round(CW*0.32), CW - Math.round(CW*0.32)];
  const stateData = [
    ['Appointment States', 'pending → confirmed → completed | cancelled | no_show'],
    ['Referral States', 'pending → uploaded → patient_notified'],
    ['Medication Reminder States', 'scheduled → dispatched → acknowledged | snoozed | missed'],
    ['User Account States', 'active → locked (5 failed logins) → unlocked (admin action)'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: stateCols,
    rows: [
      tableRow([hCell('Entity', stateCols[0]), hCell('State Transitions', stateCols[1])]),
      ...stateData.map((r, i) => tableRow([dCell(r[0], stateCols[0], i%2===1), dCell(r[1], stateCols[1], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 3e. Algorithms
  rows.push(h2('3.e  Algorithms and Pseudocode'));
  rows.push(body('Full algorithm documentation with pseudocode, design rationale, and committee Q&A is provided in MediMe_Algorithm_Defense_Guide.docx. The five core algorithms are:'));
  const algCols = [Math.round(CW*0.32), CW - Math.round(CW*0.32)];
  const algData = [
    ['Medication Scheduling Engine', 'Backend Node.js worker: polls medications table every 60 s using SELECT FOR UPDATE SKIP LOCKED; computes next reminder time; inserts into scheduled_reminders; dispatches FCM'],
    ['Flutter Notification Scheduler', 'Client-side: translates server reminder records into native notifications using flutter_local_notifications; FNV-1a hash for stable notification IDs; DST-safe time matching; boot-time reschedule'],
    ['DoctorBot Triage Engine', 'LangGraph state machine: red-flag gate (deterministic, runs every turn) → intent router → symptom extraction → weighted differential scoring → specialist suggestion; Ollama + Gemini provider cascade'],
    ['JWT Refresh Race Guard', 'Singleton Future guard in Dio interceptor: first 401 triggers refresh, subsequent concurrent requests await same Future; finally block clears guard to prevent deadlock'],
    ['Double-Booking Prevention', 'Two-layer defence: SELECT FOR UPDATE in transaction (application layer) + partial unique index on (doctor_id, appointment_date, start_time) excluding cancelled/no_show (database layer)'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: algCols,
    rows: [
      tableRow([hCell('Algorithm', algCols[0]), hCell('Summary', algCols[1])]),
      ...algData.map((r, i) => tableRow([dCell(r[0], algCols[0], i%2===1), dCell(r[1], algCols[1], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 3f. UML Class Diagrams
  rows.push(h2('3.f  UML Class Diagrams'));
  rows.push(body('Full UML class diagrams are provided in MediMe_UML_Diagrams.html. The Flutter application follows Clean Architecture with three layers:'));
  const classCols = [Math.round(CW*0.30), Math.round(CW*0.35), CW - Math.round(CW*0.30) - Math.round(CW*0.35)];
  classCols[2] = CW - classCols[0] - classCols[1];
  const classData = [
    ['Presentation Layer', 'BLoC classes (e.g., AppointmentBloc, MedicationBloc, DoctorBotBloc)', 'Receives UI events → emits states; no direct data access'],
    ['Domain Layer', 'Repository interfaces + Use Case classes', 'Pure Dart; no Flutter dependencies; business logic only'],
    ['Data Layer', 'Repository implementations + Dio-based API clients', 'Maps JSON to domain models; handles JWT refresh interceptor'],
    ['Backend (Node.js)', 'Express Route handlers → Service layer → Prisma/pg queries', 'Middleware chain: auth → RBAC → handler → audit log'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: classCols,
    rows: [
      tableRow([hCell('Layer', classCols[0]), hCell('Key Classes', classCols[1]), hCell('Responsibility', classCols[2])]),
      ...classData.map((r, i) => tableRow([dCell(r[0], classCols[0], i%2===1), dCell(r[1], classCols[1], i%2===1), dCell(r[2], classCols[2], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  return rows;
}

// ─── SECTION 4: IMPLEMENTATION ASPECTS ──────────────────────────────────────

function buildSection4() {
  const rows = [];
  rows.push(pageBreak(), h1('4. Implementation Aspects'), ...gap());

  // 4a. System Architecture
  rows.push(h2('4.a  Overall System Architecture'));
  rows.push(body('MediMe follows a layered, service-oriented architecture with four independently deployable components, all containerised with Docker Compose and served behind Nginx on a single Ubuntu VPS (medime.dev):'));
  const archCols = [Math.round(CW*0.20), Math.round(CW*0.22), Math.round(CW*0.22), CW - Math.round(CW*0.20) - Math.round(CW*0.22) - Math.round(CW*0.22)];
  archCols[3] = CW - archCols[0] - archCols[1] - archCols[2];
  const archData = [
    ['Flutter App', 'Dart / Flutter', 'Mobile (iOS & Android)', 'GetIt DI, Dio HTTP, GoRouter, BLoC, flutter_secure_storage'],
    ['Backend API', 'Node.js / Express', ':3000 (Docker)', 'PostgreSQL, JWT auth, Socket.IO, Firebase Admin, 29 route modules'],
    ['File Service', 'Python / FastAPI', ':8000 (Docker)', 'AES-256-CBC encryption before upload; Cloudflare R2 object storage'],
    ['Admin Website', 'Vanilla HTML/CSS/JS', ':3001 via Nginx', 'Role dashboards: admin, doctor, pharmacy, hospital, lab; dark-mode toggle'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: archCols,
    rows: [
      tableRow([hCell('Component', archCols[0]), hCell('Stack', archCols[1]), hCell('Port / Platform', archCols[2]), hCell('Key Technologies', archCols[3])]),
      ...archData.map((r, i) => tableRow([dCell(r[0], archCols[0], i%2===1), dCell(r[1], archCols[1], i%2===1), dCell(r[2], archCols[2], i%2===1), dCell(r[3], archCols[3], i%2===1)]))
    ]
  }));
  rows.push(body('Request flow: Flutter app → HTTPS → Nginx → Backend API (:3000) → PostgreSQL. File uploads: Backend → File Service (:8000) → Cloudflare R2. Real-time events: Backend → Socket.IO → Flutter. Push notifications: Backend → Firebase FCM → device.'));
  rows.push(...gap());

  // 4b. Tools & Technologies
  rows.push(h2('4.b  Tools, Technologies, and Programming Languages'));
  const techCols = [Math.round(CW*0.22), Math.round(CW*0.20), CW - Math.round(CW*0.22) - Math.round(CW*0.20)];
  techCols[2] = CW - techCols[0] - techCols[1];
  const techData = [
    ['Dart / Flutter 3.x', 'Mobile App', 'Cross-platform iOS & Android; BLoC state management; GoRouter navigation; gen-l10n i18n'],
    ['Node.js 20 / Express 4', 'Backend API', 'RESTful API; Socket.IO real-time; JWT authentication; rate limiting; audit logging'],
    ['PostgreSQL 15', 'Primary Database', '35+ tables; AES-256-CBC at application layer; row-level triggers; partial unique indexes'],
    ['Python 3.12 / FastAPI', 'File Service', 'AES-256-CBC encrypt/decrypt; Cloudflare R2 via boto3; async request handling'],
    ['LangGraph / Ollama', 'DoctorBot AI', 'Stateful triage graph; llama3.1 local model; Gemini Flash fallback; MemorySaver session persistence'],
    ['Firebase FCM', 'Push Notifications', 'Cross-platform push (iOS & Android); topic-based referral notifications; medication reminders'],
    ['Cloudflare R2', 'File Storage', 'S3-compatible object storage; AES-encrypted lab results and uploads; no egress fees'],
    ['Docker / Nginx', 'Infrastructure', 'Docker Compose multi-container; Nginx reverse proxy + SSL; single VPS deployment'],
    ['Playwright', 'E2E Testing', 'Browser automation tests for all web dashboards; credential fixtures; CI-ready'],
    ['Git / GitHub', 'Version Control', 'Conventional commits; branch-based workflow; SSH deploy via scripts/deploy.sh'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: techCols,
    rows: [
      tableRow([hCell('Technology', techCols[0]), hCell('Component', techCols[1]), hCell('Usage in MediMe', techCols[2])]),
      ...techData.map((r, i) => tableRow([dCell(r[0], techCols[0], i%2===1), dCell(r[1], techCols[1], i%2===1), dCell(r[2], techCols[2], i%2===1)]))
    ]
  }));
  rows.push(...gap());

  // 4c. Prototype Screens
  rows.push(h2('4.c  Prototype — Application Screens'));
  rows.push(body('The following screens represent the implemented MediMe mobile application prototype. The application uses a teal-dominant design system (primary: #00C9A7, secondary: #1A7FFF) with light-mode-only theming, as defined in core/theme/app_theme.dart.'));

  const screenCols = [Math.round(CW*0.30), CW - Math.round(CW*0.30)];
  const screenData = [
    ['Onboarding & Authentication', 'Bilingual welcome screens, registration form with role selection, login with JWT, forgot-password flow'],
    ['Home Dashboard', 'Upcoming appointments widget, medication due today, family health summary, quick-access DoctorBot button'],
    ['DoctorBot Chat', 'Conversational AI interface, symptom input, triage result card with specialist suggestion and disclaimer'],
    ['Medication Management', 'Medication list with dose schedule, add/edit medication form, reminder configuration, refill tracker'],
    ['Appointments', 'Calendar view, time-slot selection, doctor profile cards, appointment status badges'],
    ['Medical History Timeline', 'Chronological patient history, diagnosis cards, referral status, lab result download'],
    ['Family Health', 'Family member profiles, vital metrics chart, medication and appointment overview per member'],
    ['Emergency Card', 'Offline-accessible card with blood type, allergies, chronic conditions, emergency contacts'],
  ];
  rows.push(new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: screenCols,
    rows: [
      tableRow([hCell('Screen / Module', screenCols[0]), hCell('Description', screenCols[1])]),
      ...screenData.map((r, i) => tableRow([dCell(r[0], screenCols[0], i%2===1), dCell(r[1], screenCols[1], i%2===1)]))
    ]
  }));
  rows.push(body('(Actual prototype screenshots are available in the MediMe_Graduation_Defense.pptx presentation slides 3–15.)'));
  rows.push(...gap());

  return rows;
}

// ─── DOCUMENT ASSEMBLY ───────────────────────────────────────────────────────

const children = [
  ...buildCover(),
  ...buildSection1(),
  ...buildSection2(),
  ...buildSection3(),
  ...buildSection4(),
];

const doc = new Document({
  numbering: {
    config: [
      {
        reference: 'goals',
        levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT,
          style: { paragraph: { indent: { left: 720, hanging: 360 } } } }]
      },
      {
        reference: 'bullets',
        levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT,
          style: { paragraph: { indent: { left: 720, hanging: 360 } } } }]
      }
    ]
  },
  styles: {
    default: {
      document: { run: { font: 'Calibri', size: 22, color: DARK } }
    },
    paragraphStyles: [
      {
        id: 'Heading1', name: 'Heading 1', basedOn: 'Normal', next: 'Normal', quickFormat: true,
        run: { size: 28, bold: true, font: 'Calibri', color: DARK },
        paragraph: { spacing: { before: 360, after: 120 }, outlineLevel: 0, keepNext: true }
      },
      {
        id: 'Heading2', name: 'Heading 2', basedOn: 'Normal', next: 'Normal', quickFormat: true,
        run: { size: 24, bold: true, font: 'Calibri', color: TEAL },
        paragraph: { spacing: { before: 240, after: 80 }, outlineLevel: 1, keepNext: true }
      },
      {
        id: 'Heading3', name: 'Heading 3', basedOn: 'Normal', next: 'Normal', quickFormat: true,
        run: { size: 22, bold: true, font: 'Calibri', color: DARK },
        paragraph: { spacing: { before: 180, after: 60 }, outlineLevel: 2, keepNext: true }
      },
    ]
  },
  sections: [{
    properties: {
      page: PAGE
    },
    headers: {
      default: new Header({
        children: [new Paragraph({
          border: { bottom: { style: BorderStyle.SINGLE, size: 4, color: TEAL, space: 4 } },
          children: [
            new TextRun({ text: 'MediMe — Senior Project 1 Documentation', size: 18, font: 'Calibri', color: MID }),
            new TextRun({ text: '\t', size: 18 }),
            new TextRun({ text: '2025 – 2026', size: 18, font: 'Calibri', color: MID }),
          ],
          tabStops: [{ type: 'right', position: CW }]
        })]
      })
    },
    footers: {
      default: new Footer({
        children: [new Paragraph({
          border: { top: { style: BorderStyle.SINGLE, size: 4, color: TEAL, space: 4 } },
          alignment: AlignmentType.CENTER,
          children: [
            new TextRun({ text: 'Page ', size: 18, font: 'Calibri', color: MID }),
            new TextRun({ children: [PageNumber.CURRENT], size: 18, font: 'Calibri', color: MID }),
            new TextRun({ text: ' of ', size: 18, font: 'Calibri', color: MID }),
            new TextRun({ children: [PageNumber.TOTAL_PAGES], size: 18, font: 'Calibri', color: MID }),
          ]
        })]
      })
    },
    children
  }]
});

const outPath = 'C:\\Users\\moham\\.gemini\\antigravity\\scratch\\medime\\FINAL\\MediMe_FINAL_Documentation.docx';
Packer.toBuffer(doc).then(buf => {
  fs.writeFileSync(outPath, buf);
  console.log('Written:', outPath);
  console.log('Size:', (buf.length / 1024).toFixed(1), 'KB');
}).catch(err => { console.error('ERROR:', err.message); process.exit(1); });
