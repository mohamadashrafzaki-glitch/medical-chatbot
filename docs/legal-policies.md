# MediMe Legal Policies
*All documents effective 1 June 2026 · Version 1.0*

---

## Table of Contents
1. [Privacy Policy](#1-privacy-policy)
2. [Data Processing Agreement (DPA)](#2-data-processing-agreement-dpa)
3. [Terms of Service](#3-terms-of-service)
4. [HIPAA Compliance](#4-hipaa-compliance)
5. [Cookie Policy](#5-cookie-policy)
6. [Medical Disclaimer](#6-medical-disclaimer)
7. [Refund Policy](#7-refund-policy)
8. [Sub-Processor List](#8-sub-processor-list)

---

# 1. Privacy Policy

**Effective date:** 1 June 2026 · **Version:** 1.0

MediMe ("we", "us", "our") is committed to protecting your personal and health data. This Privacy Policy explains what data we collect, why we collect it, how we use it, and your rights. MediMe operates as a healthcare management platform connecting patients, doctors, hospitals, pharmacies, and laboratories.

> **Healthcare Providers & Institutions — Data Processing Agreement**
> If you are a clinic, hospital, pharmacy, laboratory, or other healthcare organisation using MediMe to process patient data on behalf of your institution, our Data Processing Agreement (DPA) governs the processor relationship under GDPR Article 28.

## 1.1 Who We Are

**MediMe Sarl** is the data controller for personal data processed through the MediMe mobile application and public website. Where healthcare providers use MediMe to manage their patients' data, the provider acts as data controller and MediMe acts as data processor.

Contact: privacy@medime.dev

## 1.2 Data We Collect

**Account Data**
- Full name, email address, phone number, date of birth
- Password (stored as bcrypt hash — never in plaintext)
- Profile photo (optional)

**Health Data**
- Appointment records, diagnoses, clinical notes
- Prescriptions and medication history
- Lab referrals and uploaded test results
- Medical history timeline entries

**Usage Data**
- Log-in timestamps, IP address, device type
- Feature usage patterns (aggregated, not sold)
- Push notification delivery receipts

**Files**
- Documents you upload (AES-256-CBC encrypted before storage)

## 1.3 How We Use Your Data

- Providing and operating the MediMe platform and mobile app
- Booking and managing appointments between patients and providers
- Delivering lab results, prescriptions, and referral notifications
- Powering the DoctorBot AI assistant (MediMe Core Technologies)
- Sending push notifications for clinical updates and reminders
- Maintaining audit logs for HIPAA and GDPR compliance
- Detecting and preventing fraud, abuse, and security incidents
- Improving platform performance and reliability (aggregated analytics only)

**We do not sell your personal data. We do not use health data for advertising.**

## 1.4 Legal Bases for Processing

- **Contract (Article 6(1)(b)).** Processing necessary to deliver the Services you have requested.
- **Legal obligation (Article 6(1)(c)).** Audit logging and record retention required by healthcare regulations.
- **Legitimate interests (Article 6(1)(f)).** Security monitoring, fraud prevention, and platform improvement.
- **Consent (Article 6(1)(a)).** Marketing communications and optional analytics — you may withdraw consent at any time.

## 1.5 Special Category Health Data

Health data is a special category under GDPR Article 9. We process it on the basis of **Article 9(2)(h)** (provision of health care or treatment) and, where applicable, with your explicit consent. Health data is:

- Encrypted at rest using AES-256-CBC before database storage
- Accessible only to the authorised healthcare providers involved in your care
- Never sold, licensed, or shared with advertisers or insurance companies

## 1.6 Sharing & Sub-processors

We share your data only with the following categories of recipients:

- **Your healthcare providers.** Doctors, hospitals, pharmacies, and laboratories involved in your care see only the data relevant to your treatment.
- **Sub-processors.** Cloudflare R2 (encrypted file storage), Google Firebase FCM (push notifications). Full list in our DPA, Section 6.
- **Legal authorities.** Where required by law or to protect the vital interests of data subjects.

We do not share data with third-party analytics, advertising networks, or data brokers.

## 1.7 International Data Transfers

Where we transfer your data to third countries, we use Standard Contractual Clauses (EU Commission Decision 2021/914) or equivalent UK IDTAs to ensure an adequate level of protection.

## 1.8 Data Retention

| Data Type | Retention Period |
|-----------|-----------------|
| Account data | Life of account + 3 years after deletion request |
| Health records | 10 years from date of creation |
| Audit logs | 2 years rolling |
| Push notification payloads | 90 days |
| Anonymised analytics | Indefinitely (no personal identifiers) |

## 1.9 Your Rights

Under the GDPR and UK GDPR, you have the right to:

- **Access** — obtain a copy of your personal data
- **Rectification** — correct inaccurate data
- **Erasure** — request deletion, subject to legal retention obligations
- **Restriction** — limit how we process your data in certain circumstances
- **Portability** — receive your data in a machine-readable format
- **Object** — object to processing based on legitimate interests
- **Withdraw consent** — at any time, without affecting prior lawful processing
- **Lodge a complaint** — with your national supervisory authority (e.g., the ICO in the UK)

To exercise any right, email privacy@medime.dev. We will respond within **30 days**.

## 1.10 Security

MediMe implements AES-256-CBC encryption at rest, TLS 1.2+ in transit, role-based access controls, JWT token management with short-lived access tokens, account lockout after failed login attempts, and comprehensive audit logging.

## 1.11 Children

The MediMe app supports family accounts where an adult may manage health records for minor dependants. We do not knowingly collect data directly from children under 16 without parental or guardian consent.

## 1.12 Contact & Data Protection Officer

- Email: privacy@medime.dev
- Response time: within 30 days

---

# 2. Data Processing Agreement (DPA)

**Effective date:** 1 June 2026 · **Version:** 1.0 · **Jurisdiction:** EU/EEA & UK

This DPA is incorporated into and forms part of the MediMe Terms of Service between MediMe Sarl (**"Controller"** or **"MediMe"**) and each healthcare provider, institution, or business entity (**"Processor Client"**) that processes personal data through the MediMe platform. It sets out the obligations of MediMe as a data processor under **GDPR Article 28** and the UK GDPR.

## 2.1 Definitions

- **"Controller"** — the healthcare provider, hospital, clinic, pharmacy, or laboratory that determines the purposes and means of processing personal data via the MediMe platform.
- **"Processor"** — MediMe Sarl, which processes personal data on behalf of the Controller.
- **"Data Subjects"** — patients, staff members, and other natural persons whose personal data is processed through MediMe.
- **"Services"** — the MediMe healthcare management platform including the mobile app, web portals, API, file service, and AI assistance features.
- **"Special Category Data"** — health data, genetic data, and biometric data as defined in GDPR Article 9.
- **"GDPR"** — Regulation (EU) 2016/679.
- **"UK GDPR"** — the retained EU law version of the GDPR, as it forms part of UK domestic law.

## 2.2 Scope & Purpose of Processing

| Category | Data Types | Purpose | Retention |
|----------|-----------|---------|-----------|
| Patient Records | Name, date of birth, contact details, patient ID | Appointment booking, identity verification | Duration of contract + 7 years |
| Health Data (Article 9) | Diagnoses, prescriptions, lab results, medical history, referrals | Clinical workflow, audit trail | Duration of contract + 10 years |
| Medical Files | Uploaded PDFs, images, documents (AES-256-CBC encrypted) | Lab result delivery, document storage | Duration of contract + 10 years |
| Staff / Provider Data | Name, role, email, license number, login credentials (hashed) | Authentication, RBAC, audit logging | Duration of employment + 3 years |
| Usage & Audit Logs | IP address, timestamps, action type, resource ID | Security monitoring, HIPAA audit compliance | 2 years rolling |
| Communications | Push notification content, in-app messages | Clinical notifications | 90 days |

## 2.3 Controller Obligations

The Controller warrants and undertakes that:

- It has a valid lawful basis under GDPR Article 6 and, for health data, Article 9(2)(h) or another applicable condition for all personal data submitted to the Services.
- It has provided all required notices to data subjects and obtained any necessary consents before submitting their data.
- It will use the Services only for healthcare management purposes permitted under applicable law.
- It will notify MediMe promptly of any changes to the scope of processing that may require an update to this DPA.
- Access credentials issued to staff will be managed under a need-to-know basis and deactivated immediately upon staff departure.

## 2.4 MediMe's Processor Obligations

In accordance with GDPR Article 28(3), MediMe agrees to:

- **Process only on instruction.** Process personal data only on documented instructions from the Controller.
- **Confidentiality.** Ensure all personnel are bound by confidentiality obligations.
- **Security.** Implement technical and organisational security measures (see Section 2.5).
- **Sub-processors.** Engage sub-processors only in accordance with Section 2.6.
- **Assistance.** Assist the Controller in fulfilling data subject rights requests, breach notifications, DPIAs, and prior consultations.
- **Deletion or return.** Delete or return all personal data on termination in accordance with Section 2.11.
- **Demonstrate compliance.** Make available all information necessary to demonstrate compliance with GDPR Article 28.
- **Notify of conflicting instructions.** Immediately inform the Controller if any instruction would infringe the GDPR.

## 2.5 Technical & Organisational Security Measures

**Encryption**
- All patient data fields marked `_encrypted` in the database are encrypted using **AES-256-CBC** at the application layer before persistence.
- All files uploaded to cloud storage are encrypted with **AES-256-CBC** prior to upload; the IV and original filename are stored in object metadata.
- Data in transit is protected using **TLS 1.2+** enforced by Caddy reverse proxy.
- Database connections use SSL/TLS; credentials are injected via environment variables, never hardcoded.

**Access Control**
- Role-based access control (RBAC) enforced on every API endpoint via `requireRole()` middleware.
- JWT access tokens are short-lived; refresh tokens are stored as SHA-256 hashes in the database.
- Account lockout after 5 failed login attempts.
- Patient access is restricted to the mobile application; web portals enforce an Origin/Referer header check at the backend.

**Audit Logging**
- Every data modification is captured by the `audit.js` middleware with timestamp, user identity, action type, and resource ID.
- Audit records are immutable and retained for 2 years.

**Infrastructure & Availability**
- Services are containerised (Docker) and deployed to hardened Linux infrastructure.
- Rate limiting is applied to all public API endpoints.
- Helmet, HPP, and compression middleware mitigate common web attack vectors.
- Automated backups run on a defined schedule; restoration is tested periodically.

**Organisational Measures**
- Access to production systems is limited to authorised personnel using SSH key authentication.
- Personnel handling personal data receive data protection training.
- A security review is performed before any significant new data processing activity.

## 2.6 Sub-processors

By entering into this DPA, the Controller provides general written authorisation for MediMe to engage the sub-processors listed below. MediMe will notify the Controller of any intended changes.

| Sub-processor | Service | Data Processed | Location |
|--------------|---------|----------------|----------|
| Cloudflare, Inc. (R2 Storage) | Encrypted file storage | AES-256-CBC encrypted patient documents | EU / USA (Standard Contractual Clauses) |
| Google LLC (Firebase FCM) | Push notifications | Device token, notification payload | EU / USA (Standard Contractual Clauses) |
| Google LLC (Fonts API) | Web font delivery | IP address (transient, no logging by MediMe) | EU / USA (Standard Contractual Clauses) |
| PostgreSQL hosting provider | Relational database | All structured personal data | EU |

## 2.7 Data Subject Rights

MediMe will assist the Controller in fulfilling data subject rights requests within **5 business days** of receiving a written request. Assistance includes:

- **Access (Article 15).** Providing an export of the data subject's personal data in a machine-readable format.
- **Rectification (Article 16).** Updating inaccurate personal data fields upon Controller instruction.
- **Erasure (Article 17).** Deleting personal data except where retention is required by law.
- **Restriction (Article 18).** Flagging and restricting automated processing of specific records.
- **Portability (Article 20).** Exporting structured data in JSON or CSV format.
- **Objection (Article 21).** Ceasing processing activities on Controller instruction where legally applicable.

## 2.8 Personal Data Breach Notification

MediMe will:

- Notify the Controller of a confirmed personal data breach without undue delay and **within 24 hours** of becoming aware of it.
- Include in the notification: nature of the breach, categories and approximate number of data subjects and records affected, likely consequences, and measures taken.
- Cooperate with the Controller's incident investigation and remediation efforts.
- Maintain an internal record of all breaches.

Breach notifications: privacy@medime.dev

## 2.9 International Data Transfers

Where personal data is transferred outside the EEA or the UK, MediMe ensures adequate protection by relying on:

- **Standard Contractual Clauses (SCCs)** — Commission Implementing Decision (EU) 2021/914.
- **UK International Data Transfer Agreements (IDTAs)** — for transfers to sub-processors without UK adequacy decisions.
- **Adequacy decisions** — where issued by the European Commission or UK Secretary of State.

## 2.10 Audit Rights

MediMe will:

- Make available all information reasonably necessary to demonstrate compliance with GDPR Article 28 upon written request.
- Allow the Controller to conduct an audit no more than once per 12-month period, subject to **30 days' prior written notice**.
- Ensure audits are conducted during normal business hours, with minimum disruption, subject to appropriate confidentiality undertaking.

The costs of any audit shall be borne by the Controller unless the audit reveals a material breach of this DPA by MediMe.

## 2.11 Return & Deletion of Data

On termination or expiry of the Services agreement, MediMe will:

- Within **30 days**, provide an export of all personal data in JSON or CSV format.
- Within **60 days** of data export confirmation, securely delete or anonymise all remaining copies from live systems, backups, and sub-processor systems.
- Issue a written certificate of deletion upon completion.

## 2.12 Liability, Term, and Governing Law

**Term:** Effective from date the Controller accepts the MediMe Terms of Service until all data deletion obligations are fulfilled.

**Liability:** Subject to the limitations set out in the Terms of Service. Joint liability apportioned in accordance with GDPR Article 82.

**Governing Law:** Laws of the European Union, or the Member State where the Controller is established. For UK Controllers: UK law and the UK GDPR.

**Precedence:** In a conflict between this DPA and the Terms of Service regarding personal data processing, this DPA takes precedence.

**Contact:** privacy@medime.dev — Subject line: *DPA Enquiry — [Your Organisation Name]*

---

# 3. Terms of Service

*Last updated: May 2026*

## 3.1 Service Description

MediMe is a cloud-based medical management software platform designed for healthcare provider organisations. The platform provides tools for appointment scheduling, electronic medical records, prescription management, lab result handling, patient communication, and clinical workflow automation.

Patients interact with MediMe exclusively through the MediMe mobile application. Web portal access is restricted to verified healthcare providers and authorised staff.

## 3.2 Account Eligibility

Access to the MediMe web portal is limited to licensed healthcare providers, hospitals, pharmacies, laboratories, and their authorised administrative staff. By creating or using a MediMe account, you represent and warrant that:

- You are a healthcare professional or authorised representative of a healthcare organisation.
- You have the legal authority to bind your organisation to these Terms.
- Your use of the platform complies with all applicable professional licensing requirements.
- You are not a patient seeking to access clinical records through the web portal.

Provider registration is invitation-only. To request access, contact sales@medime.dev.

## 3.3 Acceptable Use

Permitted uses include:

- Managing appointments, medical records, and clinical workflows within your organisation.
- Accessing patient data for which you have a legitimate clinical relationship and appropriate consent.
- Uploading and retrieving medical documents using the platform's encrypted file service.
- Administering staff accounts within your organisation's subscription.

## 3.4 Prohibited Conduct

You must not:

- Access patient records without a legitimate clinical or administrative purpose.
- Share account credentials with unauthorised individuals.
- Attempt to circumvent authentication, role-based access controls, or encryption.
- Scrape, reverse-engineer, or extract data from the platform in bulk without written consent.
- Use the platform for any purpose that violates applicable healthcare privacy laws (HIPAA, GDPR, or local equivalents).
- Transmit malicious code, conduct denial-of-service attacks, or interfere with platform integrity.
- Misrepresent your professional credentials or organisational affiliation.

## 3.5 No Medical Advice Disclaimer

MediMe is a software platform and does not provide medical advice, diagnosis, or treatment. All clinical decisions are the sole responsibility of the licensed healthcare provider using the platform. MediMe's tools — including any AI-assisted features — are designed to support, not replace, professional clinical judgement.

## 3.6 Subscription and Payment

MediMe is offered on a subscription basis (monthly or annual billing). All fees are non-refundable except as provided in the Refund Policy. Subscription cancellation takes effect at the end of the current billing period.

## 3.7 Data and Privacy

Your use of MediMe is subject to the Privacy Policy. For EU organisations, the Data Processing Agreement (DPA) is available at /dpa.html. You are responsible for ensuring appropriate legal bases exist for processing patient data entered into the platform.

## 3.8 Intellectual Property

All software, interfaces, and proprietary content on the MediMe platform are owned by MediMe. You are granted a limited, non-exclusive, non-transferable licence to use the platform during your subscription period. You retain ownership of all patient and clinical data you input into the platform.

## 3.9 Limitation of Liability

MediMe's total liability for any claim shall not exceed the amounts paid by you in the twelve months preceding the claim. MediMe shall not be liable for indirect, incidental, consequential, or punitive damages.

Nothing in these Terms limits liability for death or personal injury caused by negligence, fraud, or any liability that cannot be excluded by law.

## 3.10 Termination

Either party may terminate the subscription with notice. MediMe may suspend or terminate accounts immediately if there is a material breach of these Terms, risk of harm to patients, or legal requirement to do so. Upon termination, data is retained for 30 days and then deleted per the data retention policy.

## 3.11 Changes to Terms

MediMe will provide at least 30 days' notice of material changes via email. Continued use of the platform after the effective date constitutes acceptance of the updated Terms.

## 3.12 Governing Law

These Terms are governed by the laws of the Arab Republic of Egypt. Disputes shall be subject to the exclusive jurisdiction of the courts of Egypt.

**Contact:** legal@medime.dev

---

# 4. HIPAA Compliance

*Last updated: May 2026*

## 4.1 Overview

MediMe is designed and operated with HIPAA compliance requirements in mind. This document describes safeguards for Protected Health Information (PHI) and provides information for covered entities and business associates.

## 4.2 Business Associate Agreement (BAA)

If your organization is a HIPAA Covered Entity or Business Associate and requires a signed Business Associate Agreement with MediMe, contact the compliance team at legal@medime.dev.

Include in your request: organization name, role (Covered Entity / BA), intended use of MediMe, and primary contact details.

Subject line: *BAA Request — [Organization Name]*

Response time: within 5 business days.

## 4.3 Technical Safeguards

- **Encryption at rest:** All PHI stored using AES-256-CBC encryption
- **Encryption in transit:** TLS 1.2+ for all data transmission
- **Access controls:** Role-based access control (RBAC); minimum necessary access principle
- **Audit logging:** All PHI access and modifications are logged with user, timestamp, and action
- **Authentication:** JWT-based with short-lived tokens; account lockout after failed attempts
- **Automatic logoff:** Sessions expire after inactivity

## 4.4 Administrative Safeguards

- Designated Security Officer responsible for HIPAA compliance programme
- Regular risk assessments and vulnerability reviews
- Staff training on PHI handling and breach response
- Incident response procedures with breach notification protocols
- Business Associate Agreements with all subprocessors handling PHI

## 4.5 Physical Safeguards

- Infrastructure hosted with SOC 2 certified cloud providers
- No PHI stored on portable or unmanaged devices
- Secure data centre access controls maintained by infrastructure providers

## 4.6 Breach Notification

In the event of a breach affecting PHI, MediMe will notify covered entities within the timeframes required by the HIPAA Breach Notification Rule (45 CFR §§ 164.400–414).

Immediate contact: security@medime.dev

## 4.7 Subprocessors Handling PHI

All subprocessors are bound by appropriate data protection agreements. See the Sub-Processor List (Section 8).

**Contact:**
- HIPAA / Compliance: legal@medime.dev
- Security incidents: security@medime.dev

---

# 5. Cookie Policy

*Last updated: May 2026*

## 5.1 What Are Cookies?

Cookies are small text files placed on your device by a website when you visit it. MediMe uses a minimal set of cookies to operate the platform securely and remember your preferences.

## 5.2 Cookies We Use

**Essential Cookies — Required**

These cookies are strictly necessary for the platform to function and cannot be disabled.

| Cookie | Purpose | Duration |
|--------|---------|---------|
| `medime_session` | Authenticates your session after login. Contains a signed JWT reference required to authorise API requests. | Session (cleared on sign-out) |
| `medime_refresh` | Stores the refresh token reference used to silently renew expired access tokens without requiring re-login. | 7 days |

**Preference Cookies — Optional**

Stored in your browser's `localStorage` (not sent to our servers). Can be cleared at any time.

| Key | Purpose | Duration |
|-----|---------|---------|
| `medime-theme` | Remembers your colour theme preference (light or dark mode) so it persists across visits. | Persistent (until cleared) |

## 5.3 What We Do Not Use

MediMe does **not** use:

- Advertising or marketing cookies
- Cross-site tracking cookies
- Third-party analytics cookies (e.g. Google Analytics)
- Social media pixels or tracking scripts
- Fingerprinting or device tracking technologies

## 5.4 How to Manage Cookies

Instructions for major browsers:

- **Chrome:** Settings → Privacy and security → Cookies and other site data
- **Firefox:** Preferences → Privacy & Security → Cookies and Site Data
- **Safari:** Preferences → Privacy → Manage Website Data
- **Edge:** Settings → Cookies and site permissions → Cookies and site data

Disabling essential cookies will prevent you from logging in to the MediMe platform.

## 5.5 Contact

privacy@medime.dev

---

# 6. Medical Disclaimer

*Last updated: May 2026*

## 6.1 Software for Healthcare Providers

MediMe is a medical management software platform developed exclusively for use by licensed healthcare professionals and healthcare provider organisations. It is not a medical device as defined by applicable regulatory authorities.

MediMe has not been cleared or approved by the U.S. Food and Drug Administration (FDA), the Egyptian Drug Authority (EDA), or any equivalent regulatory body as a medical device for clinical decision-making.

## 6.2 No Medical Advice

Nothing on the MediMe platform, in its documentation, or in any output generated by platform features — including any AI-assisted or automated tools — constitutes medical advice, diagnosis, prognosis, or treatment recommendations. The platform does not replace professional medical judgement.

Any AI-assisted features within MediMe are provided as organisational and administrative support tools only. They are not validated clinical decision support systems and must not be used as the sole or primary basis for any clinical decision affecting patient care.

## 6.3 Provider Clinical Responsibility

Healthcare providers using MediMe retain full and exclusive responsibility for all clinical decisions, diagnoses, treatment plans, prescriptions, and patient interactions. The use of MediMe does not transfer, limit, or modify the provider's professional duty of care to their patients.

Providers are solely responsible for:

- Verifying the accuracy and completeness of all patient information entered into or retrieved from the platform.
- Exercising independent professional judgement before acting on any information, summary, or suggestion presented by the platform.
- Ensuring that their use of the platform complies with applicable professional licensing requirements and standards of care.
- Obtaining appropriate patient consent for data collection and processing in accordance with applicable law.

## 6.4 Not for Patient Self-Diagnosis

The MediMe platform is not designed for use by patients for self-diagnosis or self-treatment. Patients experiencing a medical emergency should contact emergency services immediately.

## 6.5 Accuracy of Information

MediMe makes no representations or warranties regarding the accuracy, completeness, or fitness for purpose of any clinical information, drug references, or medical guidelines that may appear within the platform. Medical knowledge evolves rapidly; providers should always consult current authoritative clinical sources.

## 6.6 Limitation of Liability

To the fullest extent permitted by law, MediMe shall not be liable for any direct, indirect, incidental, or consequential damages arising from reliance on any information, output, or feature of the platform for clinical decision-making purposes.

**Contact:** legal@medime.dev

---

# 7. Refund Policy

*Last updated: May 2026*

## 7.1 Subscription Billing

MediMe is offered on a subscription basis with the following billing cycles:

- **Monthly:** billed on the same date each month from the subscription start date.
- **Annual:** billed once per year, with a discounted rate compared to monthly billing.

All prices are displayed exclusive of applicable taxes.

## 7.2 Cancellation Policy

You may cancel your MediMe subscription at any time. Cancellation takes effect at the end of your current billing period. Your account will remain fully active and accessible until the final day of the paid period.

To cancel, contact billing@medime.dev with your organisation name and account email. No cancellation fees apply.

## 7.3 Refund Eligibility

As a general policy, subscription fees are non-refundable. Exceptions:

- **Technical failure preventing use:** If a platform fault renders the service materially unusable for a continuous period exceeding 48 hours within a billing period, you may be eligible for a pro-rata refund for the affected period.
- **Annual plan within 14-day window:** If you subscribed to an annual plan and encounter a qualifying technical failure within the first 14 days, you may request a full refund.

Refund requests must be submitted within **14 days** of the incident or billing event.

## 7.4 Non-Refundable Circumstances

Refunds will not be granted for:

- Partial months cancelled mid-billing-cycle (unless due to platform fault).
- Failure to use the service during a paid period.
- Account suspension resulting from breach of Terms of Service.
- Requests submitted more than 14 days after the billing date or incident.
- Service interruptions caused by third-party infrastructure, internet connectivity issues, or planned maintenance communicated in advance.

## 7.5 How to Request a Refund

Email billing@medime.dev with subject line **Refund Request — [Your Organisation Name]**. Include:

- Your organisation name and account email address.
- The invoice number or billing date in question.
- A description of the technical issue experienced, including dates and any error messages.

We will acknowledge your request within 2 business days and aim to resolve it within 10 business days. Approved refunds are processed to the original payment method within 5–10 business days.

**Contact:** billing@medime.dev

---

# 8. Sub-Processor List

*Last updated: 26 May 2026*

In accordance with GDPR Article 28, MediMe maintains this list of sub-processors engaged to process personal data on our customers' behalf. We will notify customers with at least 14 days advance notice before adding or replacing a sub-processor.

## 8.1 Current Sub-Processors

| Service | Provider | Purpose | Data Location | DPA / SCCs |
|---------|---------|---------|--------------|------------|
| **Cloudflare R2** | Cloudflare, Inc. | Encrypted file storage (medical documents, images, lab results). Files are AES-256-CBC encrypted before upload; Cloudflare cannot read plaintext content. | EU (configurable region) | SCCs executed |
| **Firebase Cloud Messaging (FCM)** | Google LLC | Push notification delivery for appointment reminders and lab result alerts. Only notification payload (no PHI) transmitted. | United States (Google Cloud) | SCCs executed |
| **Resend** | Resend, Inc. | Transactional email delivery (account verification, password reset, appointment notifications). No PHI included in email payloads. | United States | DPA executed |
| **MediMe Core Technologies** | MediMe Health Technologies Ltd. | Clinical intelligence features embedded within the platform. Processed on MediMe-controlled infrastructure. | EU | First-party |
| **PostgreSQL (self-hosted)** | MediMe Health Technologies Ltd. | Primary database for all platform data. Hosted on MediMe-controlled servers. Sensitive columns encrypted at application layer. | EU (DigitalOcean Frankfurt) | First-party |

## 8.2 Objecting to a New Sub-Processor

If we intend to add or replace a sub-processor, we will notify you via email with at least 14 days notice. If you object to the change on legitimate grounds, contact legal@medime.dev within the notice period. If we cannot accommodate your objection, you may terminate the agreement without penalty.

**Contact:** dpo@medime.dev

---

*© 2026 MediMe · Care, coordinated.*
*All legal enquiries: legal@medime.dev · Privacy enquiries: privacy@medime.dev · Billing: billing@medime.dev*

---

# 9. MediMe Email Directory

| Email | Purpose | When to Use |
|-------|---------|-------------|
| **privacy@medime.dev** | Data Protection Officer (DPO) contact | GDPR data subject rights requests (access, erasure, rectification, portability); privacy policy enquiries; DPA enquiries from healthcare organisations; breach notifications sent to MediMe; general privacy concerns |
| **legal@medime.dev** | Legal & compliance team | Terms of Service enquiries; HIPAA BAA requests (subject: *BAA Request — [Org Name]*); Medical Disclaimer enquiries; intellectual property matters; general legal correspondence |
| **billing@medime.dev** | Billing & payments team | Subscription cancellation requests; refund requests (subject: *Refund Request — [Org Name]*); invoice queries; payment method updates; billing cycle changes |
| **security@medime.dev** | Security incident response | Reporting security vulnerabilities; PHI breach notifications (HIPAA Breach Notification Rule); active security incidents; suspected unauthorised access |
| **dpo@medime.dev** | Data Protection Officer — institutional | Sub-processor objections and inquiries; GDPR Article 28 institutional DPA queries; audit rights requests; data transfer mechanism requests |
| **sales@medime.dev** | Provider onboarding | New provider registration requests (invite-only); enterprise pricing enquiries; partnership enquiries; provider role cards on landing pages link here |
