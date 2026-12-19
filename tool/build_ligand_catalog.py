#!/usr/bin/env python3
"""Builds assets/ligand_catalog.json from tool/ligand_ids.txt.

For every ligand ID it fetches the name, formula, weight, type and SMILES
from the RCSB PDB GraphQL API (in batches), then lays out a 2D skeletal
formula with RDKit. The app bundles the result, so the ligand list shows
names and structure thumbnails offline, without a request per ligand.

Usage (RDKit is only needed here, not by the app):
    python3 -m venv .venv && .venv/bin/pip install rdkit
    .venv/bin/python tool/build_ligand_catalog.py
"""

import json
import re
import sys
import time
import urllib.request
from pathlib import Path

from rdkit import Chem, RDLogger
from rdkit.Chem import rdDepictor

RDLogger.DisableLog("rdApp.*")
rdDepictor.SetPreferCoordGen(True)

ROOT = Path(__file__).resolve().parent.parent
IDS_FILE = ROOT / "tool" / "ligand_ids.txt"
OUT_FILE = ROOT / "assets" / "ligand_catalog.json"
API = "https://data.rcsb.org/graphql"
BATCH = 100

QUERY = """query($ids: [String!]!) {
  chem_comps(comp_ids: $ids) {
    chem_comp { id name formula formula_weight type }
    rcsb_chem_comp_descriptor { SMILES SMILES_stereo }
    rcsb_chem_comp_synonyms { name provenance_source }
  }
}"""

BOND_ORDER = {
    Chem.BondType.SINGLE: 1,
    Chem.BondType.DOUBLE: 2,
    Chem.BondType.TRIPLE: 3,
    Chem.BondType.DATIVE: 1,
}


def fetch(ids):
    body = json.dumps({"query": QUERY, "variables": {"ids": ids}}).encode()
    request = urllib.request.Request(
        API,
        data=body,
        headers={
            "Content-Type": "application/json",
            "User-Agent": "mol-finder-catalog-builder",
        },
    )
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                return json.load(response)["data"]["chem_comps"]
        except Exception as error:  # network hiccup: back off and retry
            if attempt == 3:
                raise
            print(f"  retrying after {error}", file=sys.stderr)
            time.sleep(2 ** attempt)


ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"}
# Element symbols that appear as words in PDB names ("CONTAINING FE").
# Words that are also English (IN, AS, HE, NO...) are left out.
METALS = {"FE", "ZN", "MG", "MN", "CU", "NI", "CO", "NA", "CL", "BR", "HG",
          "CD", "PT", "AU", "AG", "MO", "SE", "RU", "RH", "PD", "GD", "YB"}


def sentence_case(name):
    """'N-ACETYL-D-GLUCOSAMINE' -> 'N-acetyl-D-glucosamine',
    'PROTOPORPHYRIN IX CONTAINING FE' -> 'Protoporphyrin IX containing Fe'.
    Mixed-case names are returned unchanged."""
    if name != name.upper():
        return name
    out = []
    for token in re.split(r"([A-Za-z]+)", name):
        if not token.isalpha():
            out.append(token)
        elif len(token) == 1 or token in ROMAN:
            out.append(token)  # locants and stereo: N-, D-, R, S, E, Z
        elif token in METALS:
            out.append(token.capitalize())
        else:
            out.append(token.lower())
    text = "".join(out)
    for i, ch in enumerate(text):  # capitalize the first word
        if ch.isalpha():
            if not (i + 1 < len(text) and text[i + 1] in "-,'"):
                text = text[:i] + ch.upper() + text[i + 1:]
            break
    return text


def display_name(entry):
    """The PDB name, in DrugBank's casing when DrugBank has the same name,
    otherwise sentence-cased (PDB names are written in capitals)."""
    pdb_name = " ".join((entry["chem_comp"]["name"] or "").split())
    for s in entry.get("rcsb_chem_comp_synonyms") or []:
        if s["name"].lower() == pdb_name.lower() and s["name"] != s["name"].upper():
            return s["name"]
    return sentence_case(pdb_name)


def synonyms(entry, name):
    """Short alternative names, for search (HEM -> 'HEME')."""
    seen = {name.lower()}
    out = []
    for s in entry.get("rcsb_chem_comp_synonyms") or []:
        n = " ".join(s["name"].split())
        if s["provenance_source"] in ("OpenEye OEToolkits", "ACDLabs"):
            continue  # systematic IUPAC names: long, rarely searched
        if len(n) > 40 or n.lower() in seen:
            continue
        seen.add(n.lower())
        out.append(n)
    return out[:4]


def depict(smiles):
    """Heavy-atom 2D skeleton: element symbols, coordinates (in units of
    0.1 bond lengths) and bonds (i, j, order), Kekulé form so aromatic
    rings show alternating double bonds."""
    if not smiles:
        return None
    mol = Chem.MolFromSmiles(smiles)
    if mol is None:
        # Metal complexes (heme...) often fail valence checks.
        mol = Chem.MolFromSmiles(smiles, sanitize=False)
        if mol is None:
            return None
        mol.UpdatePropertyCache(strict=False)
    else:
        Chem.Kekulize(mol, clearAromaticFlags=True)
    mol = Chem.RemoveHs(mol, sanitize=False)
    if mol.GetNumAtoms() == 0 or mol.GetNumAtoms() > 160:
        return None
    rdDepictor.Compute2DCoords(mol)
    pos = mol.GetConformer().GetPositions()
    coords = []
    for x, y, _ in pos:
        coords += [round(x * 10 / 1.5), round(-y * 10 / 1.5)]  # 1.5 Å bonds
    bonds = []
    for b in mol.GetBonds():
        order = BOND_ORDER.get(b.GetBondType(), 1)
        if b.GetBondType() == Chem.BondType.AROMATIC:
            order = 1  # only when Kekulization was impossible
        bonds += [b.GetBeginAtomIdx(), b.GetEndAtomIdx(), order]
    charges = [
        [a.GetIdx(), a.GetFormalCharge()]
        for a in mol.GetAtoms()
        if a.GetFormalCharge() != 0
    ]
    out = {
        "e": " ".join(a.GetSymbol() for a in mol.GetAtoms()),
        "x": coords,
        "b": bonds,
    }
    if charges:
        out["q"] = [v for pair in charges for v in pair]
    return out


def main():
    ids = []
    for line in IDS_FILE.read_text().splitlines():
        line = line.strip().upper()
        if line and line not in ids:
            ids.append(line)
    print(f"{len(ids)} ligands")

    catalog = []
    missing = []
    for start in range(0, len(ids), BATCH):
        batch = ids[start : start + BATCH]
        print(f"  {start + len(batch)}/{len(ids)}")
        found = {}
        for entry in fetch(batch) or []:
            if entry and entry.get("chem_comp"):
                found[entry["chem_comp"]["id"]] = entry
        for ligand_id in batch:
            entry = found.get(ligand_id)
            if entry is None:
                missing.append(ligand_id)
                catalog.append({"id": ligand_id})
                continue
            comp = entry["chem_comp"]
            name = display_name(entry)
            descriptor = entry.get("rcsb_chem_comp_descriptor") or {}
            item = {
                "id": ligand_id,
                "n": name,
                "f": comp.get("formula") or "",
                "w": round(comp.get("formula_weight") or 0, 2),
                "t": comp.get("type") or "",
            }
            alt = synonyms(entry, name)
            if alt:
                item["s"] = alt
            drawing = depict(descriptor.get("SMILES"))
            if drawing:
                item["d"] = drawing
            catalog.append(item)
        time.sleep(0.5)  # be polite to the API

    OUT_FILE.write_text(json.dumps(catalog, separators=(",", ":")))
    drawn = sum(1 for c in catalog if "d" in c)
    print(f"wrote {OUT_FILE.relative_to(ROOT)}: {len(catalog)} entries, "
          f"{drawn} with drawings, {OUT_FILE.stat().st_size // 1024} KB")
    if missing:
        print(f"not found: {' '.join(missing)}")


if __name__ == "__main__":
    main()
