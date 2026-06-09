# Triage Datasets — Manifest

Downloaded for DoctorBot triage accuracy improvement. Raw reference data only —
NOT yet wired into `triage_graph.py`. License terms below MUST be honored before
any production/certification use.

## Downloaded (open access)

| File | Size | Source | License | PAD coverage |
|---|---|---|---|---|
| `icd10cm_codes.csv` | 14.6 MB | CMS ICD-10-CM 2024 (GitHub mirror kamillamagna/ICD-10-CSV) | Public domain (US gov) | ✅ I70.21x intermittent claudication, I70.2x, I73.9 |
| `ddxplus_train_patients.zip` | 140 MB | DDXPlus (figshare 20043374) | CC BY 4.0 | ❌ 49 conditions, French, no PAD |
| `ddxplus_test_patients.zip` | 19 MB | DDXPlus | CC BY 4.0 | ❌ |
| `ddxplus_validate_patients.zip` | 19 MB | DDXPlus | CC BY 4.0 | ❌ |
| `ddxplus_evidences.json` | 199 KB | DDXPlus | CC BY 4.0 | evidence→symptom defs (FR) |
| `ddxplus_conditions.json` | 27 KB | DDXPlus | CC BY 4.0 | 49 conditions (FR) |
| `columbia_disease_symptom.html` | 1.5 MB | Columbia DBMI Disease-Symptom KB | academic, cite | ~556 diseases, 1 claudication ref |

## Coverage verdict
- **ICD-10-CM** = the only download here with full peripheral-artery-disease
  granularity (claudication, rest pain, ulceration by limb). Best terminology
  backbone. But it is a CODE LIST, not a symptom→disease inference model.
- **DDXPlus** = large validated synthetic differential dataset BUT only 49
  acute conditions, French labels, NO PAD. Good for respiratory/acute ML demo,
  will NOT diagnose this bot's PAD failure case.
- **Columbia KB** = broad (~556 diseases) but shallow vascular coverage.

## Still GATED — require YOUR registration (not downloadable by agent)
- **SNOMED CT / UMLS Metathesaurus** — NLM UMLS license + account. The real
  symptom↔disorder graph certified systems use.
- **NHS Pathways** — NHS commercial license. Validated triage content.
- **Schmitt-Thompson / Manchester Triage** — commercial.
- **MIMIC-IV** — PhysioNet credentialed access (CITI training + DUA).
- **Infermedica / Ada** — paid pre-cleared API (inherit certification).

## Honest certification note
No dataset here makes the bot "certified." Certification = regulatory clearance
(FDA SaMD / EU MDR Class IIa / UKCA) requiring a clinical validation study,
ISO 13485 QMS, ISO 14971 risk file. Datasets feed accuracy; clearance needs
evidence + process. Fastest certifiable path = license a pre-cleared engine
(Infermedica/Ada) rather than self-curate.

## Comprehensive disease ontologies (ontologies/ — added)

Goal: collect every catalogued human disease. MONDO is the canonical MERGED
superset (folds in ICD, SNOMED, OMIM, Orphanet, DOID, MeSH, UMLS via xrefs).

| File | Size | Content | License |
|---|---|---|---|
| `mondo.obo` | 52 MB | **60,843 disease classes** — the merged superset. incl. peripheral arterial disease | CC BY 4.0 |
| `doid.obo` | 7 MB | 14,703 Human Disease Ontology classes | CC0 |
| `hp.obo` | 11 MB | 20,384 HPO phenotype/symptom terms (the symptom side) | HPO open |
| `phenotype.hpoa` | 35 MB | **284,704 disease→phenotype links** (symptom↔disease graph) | HPO open |

### MONDO embedded cross-references (no extra license to use the MAP)
- UMLS: 21,502 · OMIM: 10,797 · Orphanet: 10,491 · SNOMED CT: 9,154 · ICD-10: 2,350

This gives a disease→{ICD10,SNOMED,UMLS,Orphanet,OMIM} crosswalk for free.
(SNOMED/UMLS *content* still licensed; the ID mapping is public via MONDO.)

## Disease universe now COMPLETE. Remaining gaps are NOT disease lists:
1. Triage URGENCY labels — ESI (free) / Manchester (licensed). Not in any disease set.
2. Disease→SPECIALTY routing — derive from MONDO/ICD chapter or referral guidelines.
3. Real validation data for certification — MIMIC-IV/eICU (PhysioNet, gated).

## Missing-3 progress

### #2 Disease→Specialty routing — DONE (built locally)
`icd10_specialty_routing.csv` — 71,704 ICD-10-CM codes mapped to specialty +
default urgency via ICD chapter rules. PAD I70.21x → Vascular Surgery/semi-urgent.
Derived offline from icd10cm_codes.csv. No license issue (US-gov ICD + own rules).

### #1 Urgency labels + #3 Real validation data — BLOCKED on PhysioNet credentialing
Both satisfied by MIMIC-IV-ED (real ER visits WITH ESI triage acuity 1-5).
Requires credentialed PhysioNet access — cannot be auto-downloaded.

### Fused triage tables — BUILT (build_fused_triage_table.py)
`fused_disease_table.csv` — 29,867 diseases: mondo_id, name, icd10, specialty,
urgency, specialty_source(direct|inherited|default), num_symptoms, symptoms.
`fused_symptom_index.csv` — 10,956 symptoms -> num_diseases, top_specialty, examples.

Routing coverage 67% (2,088 direct ICD10 + 18,080 inherited via MONDO is_a).
HPO symptoms attached to 10,640 (rare/genetic-heavy) diseases.

KNOWN LIMITS (deferred to MIMIC-IV-ED):
- Common diseases (PAD, GERD, migraine) have 0 HPO symptoms — HPOA is rare-disease centric.
- PAD routes Cardiology/urgent (inherited), not Vascular-Surgery-precise.
- Real common-disease symptom->dx->acuity comes from MIMIC-IV-ED once credentialed.
