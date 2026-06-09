#!/usr/bin/env python3
"""Fuse MONDO + HPO + ICD-10 chapter routing into triage tables.

Inputs (in this dir):
  ontologies/mondo.obo        disease classes + xrefs (ICD10/OMIM/Orphanet)
  ontologies/hp.obo           HPO id -> symptom name
  ontologies/phenotype.hpoa   disease(OMIM/ORPHA) -> HPO phenotype links
  (specialty derived from ICD chapter rules; mirrors icd10_specialty_routing)

Outputs:
  fused_disease_table.csv     one row per disease: id,name,icd10,specialty,urgency,symptoms
  fused_symptom_index.csv     one row per symptom: symptom,num_diseases,top_specialty,example_diseases
"""
import csv, re, sys
from collections import defaultdict, Counter

HERE = "."
ONT = "ontologies"
SYMPTOM_CAP = 40          # max symptoms listed per disease
DISEASE_EX_CAP = 8        # example diseases per symptom in the index


def specialty(cat: str):
    """ICD-10 category code (e.g. 'I70') -> (specialty, default_urgency)."""
    if not cat:
        return "General Practice", "routine"
    L = cat[0]
    try:
        n = int(cat[1:3])
    except ValueError:
        n = 0
    if L in "AB": return "Infectious Disease", "semi-urgent"
    if L == "C" or (L == "D" and n <= 49): return "Oncology", "semi-urgent"
    if L == "D": return "Hematology", "routine"
    if L == "E": return "Endocrinology", "routine"
    if L == "F": return "Psychiatry", "routine"
    if L == "G": return "Neurology", "semi-urgent"
    if L == "H" and n <= 59: return "Ophthalmology", "routine"
    if L == "H": return "ENT", "routine"
    if L == "I":
        if cat[:3] in ("I70","I71","I72","I73","I74","I77","I79","I80","I82","I83","I87"):
            return "Vascular Surgery", "semi-urgent"
        return "Cardiology", "urgent"
    if L == "J": return "Pulmonology", "semi-urgent"
    if L == "K": return "Gastroenterology", "semi-urgent"
    if L == "L": return "Dermatology", "routine"
    if L == "M": return "Orthopedics", "routine"
    if L == "N": return "Nephrology/Urology", "semi-urgent"
    if L == "O": return "Obstetrics", "urgent"
    if L == "P": return "Neonatology", "urgent"
    if L == "Q": return "Medical Genetics", "routine"
    if L == "R": return "General Practice", "routine"
    if L in "STVWXY": return "Emergency", "urgent"
    if L == "Z": return "General Practice", "routine"
    return "General Practice", "routine"


def parse_hp_names(path):
    """HP:id -> name."""
    names = {}
    cur = None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if line == "[Term]":
                cur = None
            elif line.startswith("id: HP:"):
                cur = line[4:].strip()
            elif line.startswith("name:") and cur:
                names[cur] = line[5:].strip()
    return names


def parse_hpoa(path):
    """database_id (OMIM:/ORPHA:) -> set(HP ids). Phenotypic abnormalities only,
    excluding negated (qualifier == 'NOT')."""
    dmap = defaultdict(set)
    with open(path, encoding="utf-8", errors="replace") as f:
        # skip leading #comment lines, then header row
        header = None
        reader = csv.reader(f, delimiter="\t")
        for row in reader:
            if not row or row[0].startswith("#"):
                continue
            if header is None:
                header = {c: i for i, c in enumerate(row)}
                continue
            try:
                dbid = row[header["database_id"]]
                hpoid = row[header["hpo_id"]]
                qual = row[header.get("qualifier", -1)] if "qualifier" in header else ""
                aspect = row[header.get("aspect", -1)] if "aspect" in header else "P"
            except (KeyError, IndexError):
                continue
            if aspect != "P":      # P = phenotypic abnormality (a symptom/sign)
                continue
            if qual == "NOT":
                continue
            dmap[dbid].add(hpoid)
    return dmap


def parse_mondo(path):
    """Yield dicts per disease term: id, name, icd10(list), omim, orpha, parents."""
    term = None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if line == "[Term]":
                if term and term.get("id"):
                    yield term
                term = {"id": None, "name": None, "icd10": [], "omim": [], "orpha": [], "parents": [], "obsolete": False}
            elif term is not None:
                if line.startswith("id: MONDO:"):
                    term["id"] = line[4:].strip()
                elif line.startswith("name:"):
                    term["name"] = line[5:].strip()
                elif line.startswith("is_obsolete: true"):
                    term["obsolete"] = True
                elif line.startswith("is_a: MONDO:"):
                    term["parents"].append(line.split("is_a:", 1)[1].strip().split()[0])
                elif line.startswith("xref: ICD10:") or line.startswith("xref: ICD10CM:"):
                    code = line.split(":", 2)[2].strip().split()[0].replace(".", "")
                    if code:
                        term["icd10"].append(code)
                elif line.startswith("xref: OMIM:"):
                    term["omim"].append("OMIM:" + line.split("OMIM:", 1)[1].strip().split()[0])
                elif line.startswith("xref: Orphanet:"):
                    term["orpha"].append("ORPHA:" + line.split("Orphanet:", 1)[1].strip().split()[0])
        if term and term.get("id"):
            yield term


def main():
    print("parsing hp.obo ...", flush=True)
    hp_names = parse_hp_names(f"{ONT}/hp.obo")
    print(f"  {len(hp_names)} HPO terms", flush=True)

    print("parsing phenotype.hpoa ...", flush=True)
    hpoa = parse_hpoa(f"{ONT}/phenotype.hpoa")
    print(f"  {len(hpoa)} annotated diseases (OMIM/ORPHA)", flush=True)

    print("parsing mondo.obo (load all terms) ...", flush=True)
    terms = {}
    for t in parse_mondo(f"{ONT}/mondo.obo"):
        if t["obsolete"] or not t["name"]:
            continue
        terms[t["id"]] = t
    n_total = len(terms)
    print(f"  {n_total} active disease terms", flush=True)

    # --- direct ICD10 -> (specialty, urgency, icd10) ---
    direct = {}
    for tid, t in terms.items():
        if t["icd10"]:
            sp, urg = specialty(t["icd10"][0][:3])
            direct[tid] = (sp, urg, t["icd10"][0])
    n_with_icd = len(direct)

    # --- hierarchy propagation: nearest ICD10-bearing ancestor ---
    resolved = dict(direct)            # tid -> (sp, urg, icd10, source)
    for tid in resolved:
        sp, urg, code = resolved[tid]
        resolved[tid] = (sp, urg, code, "direct")

    def resolve(tid, _seen=None):
        if tid in resolved:
            return resolved[tid]
        _seen = _seen or set()
        if tid in _seen or tid not in terms:
            return None
        _seen.add(tid)
        for p in terms[tid]["parents"]:
            r = resolve(p, _seen)
            if r:
                sp, urg, code, _ = r
                ans = (sp, urg, code, "inherited")
                resolved[tid] = ans
                return ans
        return None

    for tid in list(terms):
        resolve(tid)

    print("fusing + writing ...", flush=True)
    disease_rows = []
    symptom_to_diseases = defaultdict(list)
    n_with_sym = n_routed = 0

    for tid, t in terms.items():
        r = resolved.get(tid)
        if r:
            sp, urg, icd10, src = r
            n_routed += 1
        else:
            sp, urg, icd10, src = "General Practice", "routine", "", "default"
        hp_ids = set()
        for key in t["omim"] + t["orpha"]:
            hp_ids |= hpoa.get(key, set())
        symptoms = sorted({hp_names[h] for h in hp_ids if h in hp_names})
        if symptoms:
            n_with_sym += 1
        sym_list = symptoms[:SYMPTOM_CAP]
        disease_rows.append([
            tid, t["name"], icd10, sp, urg, src, len(symptoms), "|".join(sym_list)
        ])
        for s in sym_list:
            if len(symptom_to_diseases[s]) < 5000:
                symptom_to_diseases[s].append((t["name"], sp))

    # write disease table
    with open("fused_disease_table.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["mondo_id","disease_name","icd10","specialty","default_urgency","specialty_source","num_symptoms","symptoms"])
        w.writerows(disease_rows)

    # write symptom index
    with open("fused_symptom_index.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["symptom","num_diseases","top_specialty","example_diseases"])
        for sym in sorted(symptom_to_diseases):
            diseases = symptom_to_diseases[sym]
            spc = Counter(sp for _, sp in diseases)
            top_sp = spc.most_common(1)[0][0]
            ex = "|".join(d for d, _ in diseases[:DISEASE_EX_CAP])
            w.writerow([sym, len(diseases), top_sp, ex])

    print("\n=== FUSED ===", flush=True)
    print(f"  diseases total:            {n_total}")
    print(f"  direct ICD10 specialty:    {n_with_icd}")
    print(f"  routed (direct+inherited): {n_routed}  ({100*n_routed//n_total}%)")
    print(f"  with >=1 symptom (HPO):    {n_with_sym}")
    print(f"  symptom index entries:     {len(symptom_to_diseases)}")
    print("  -> fused_disease_table.csv, fused_symptom_index.csv")


if __name__ == "__main__":
    main()
