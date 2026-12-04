"""Prepare the two CSV inputs used by the original Python analysis notebook
for import into the normalized MySQL schema.

Only Python's standard library is required.
"""
from __future__ import annotations

import csv
import json
from collections import Counter
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
SOURCE = BASE_DIR / "data" / "source_data"
OUTPUT = BASE_DIR / "data" / "sql_ready"
OUTPUT.mkdir(parents=True, exist_ok=True)


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open("r", encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write_csv(path: Path, fieldnames: list[str], rows: list[dict[str, object]]) -> None:
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames, extrasaction="ignore", lineterminator="\n")
        writer.writeheader()
        for row in rows:
            writer.writerow({key: r"\N" if value is None else value for key, value in row.items()})


def as_bit(value: str) -> int:
    normalized = value.strip().lower()
    if normalized in {"true", "1", "yes"}:
        return 1
    if normalized in {"false", "0", "no"}:
        return 0
    raise ValueError(f"Unexpected Boolean value: {value!r}")


master_path = SOURCE / "Master_HS6.csv"
sector_path = SOURCE / "long_hs_sector.csv"
if not master_path.exists() or not sector_path.exists():
    raise FileNotFoundError("Both source_data/Master_HS6.csv and source_data/long_hs_sector.csv are required.")

master = read_csv(master_path)
sector_links = read_csv(sector_path)
if not master or not sector_links:
    raise ValueError("One of the source CSV files is empty.")

# check one row per hs6 code
hs6_codes = [row["hs6"].strip().zfill(6) for row in master]
if len(hs6_codes) != len(set(hs6_codes)):
    duplicates = [code for code, count in Counter(hs6_codes).items() if count > 1]
    raise ValueError(f"Duplicate HS6 codes in Master_HS6.csv: {duplicates[:10]}")

PRODUCT_COLUMNS = [
    "hs6", "hs_section", "description", "analysis_scope",
    "imp_2022_usd", "imp_2023_usd", "imp_2024_usd", "imp_2025_usd",
    "exp_2022_usd", "exp_2023_usd", "exp_2024_usd", "exp_2025_usd",
    "imp_cagr_22_25_pct", "export_import_ratio_2025",
    "bn_hs6_main_supplier", "supplier_concentrated", "isic4", "in_imc_guide",
    "bn_hs6_supplier_share_pct",
]

product_rows: list[dict[str, object]] = []
industry_by_code: dict[str, dict[str, object]] = {}
for source_row in master:
    hs6 = source_row["hs6"].strip().zfill(6)
    raw_isic = source_row.get("isic4_class", "").strip()
    isic4 = raw_isic.zfill(4) if raw_isic else None

    product_rows.append({
        "hs6": hs6,
        "hs_section": source_row["hs_section"].strip(),
        "description": source_row["description"],
        "analysis_scope": source_row["analysis_scope"].strip(),
        "imp_2022_usd": source_row["imp_2022_usd"].strip(),
        "imp_2023_usd": source_row["imp_2023_usd"].strip(),
        "imp_2024_usd": source_row["imp_2024_usd"].strip(),
        "imp_2025_usd": source_row["imp_2025_usd"].strip(),
        "exp_2022_usd": source_row["exp_2022_usd"].strip(),
        "exp_2023_usd": source_row["exp_2023_usd"].strip(),
        "exp_2024_usd": source_row["exp_2024_usd"].strip(),
        "exp_2025_usd": source_row["exp_2025_usd"].strip(),
        "imp_cagr_22_25_pct": source_row["imp_cagr_22_25_pct"].strip() or None,
        "export_import_ratio_2025": source_row["export_import_ratio_2025"].strip() or None,
        "bn_hs6_main_supplier": source_row["bn_hs6_main_supplier"].strip() or None,
        "bn_hs6_supplier_share_pct": source_row["bn_hs6_supplier_share_pct"].strip() or None,
        "supplier_concentrated": as_bit(source_row["supplier_concentrated"]),
        "isic4": isic4,
        "in_imc_guide": as_bit(source_row["in_imc_guide"]),
    })

    if isic4:
        record = {
            "isic4": isic4,
            "isic4_name": source_row["isic4_name"].strip(),
            "isic4_local_output_usd": source_row["isic4_local_output_usd"].strip() or None,
            "isic4_imports_to_local_output_ratio": source_row["isic4_imports_to_local_output_ratio"].strip() or None,
            "isic4_local_data_flag": source_row["isic4_local_data_flag"].strip(),
        }
        previous = industry_by_code.get(isic4)
        if previous is not None and previous != record:
            raise ValueError(f"Conflicting industry data for ISIC code {isic4}: {previous} vs {record}")
        industry_by_code[isic4] = record

# keep sector membership in the bridge table
# keep product details in the products table
# calculate sector counts from the bridge table
sector_names = sorted({row["sector"].strip() for row in sector_links if row["sector"].strip()})
map_pairs = sorted({
    (row["sector"].strip(), row["hs6"].strip().zfill(6))
    for row in sector_links
    if row["sector"].strip() and row["hs6"].strip()
})
product_code_set = set(hs6_codes)
missing_product_links = sorted({hs6 for _, hs6 in map_pairs} - product_code_set)
if missing_product_links:
    raise ValueError(f"Sector links reference products missing from Master_HS6.csv: {missing_product_links[:10]}")

write_csv(OUTPUT / "products.csv", PRODUCT_COLUMNS, product_rows)
write_csv(
    OUTPUT / "industries.csv",
    ["isic4", "isic4_name", "isic4_local_output_usd", "isic4_imports_to_local_output_ratio", "isic4_local_data_flag"],
    [industry_by_code[key] for key in sorted(industry_by_code)],
)
write_csv(OUTPUT / "sectors.csv", ["sector_name"], [{"sector_name": name} for name in sector_names])
write_csv(
    OUTPUT / "sector_product_map.csv",
    ["sector_name", "hs6_code"],
    [{"sector_name": sector, "hs6_code": hs6} for sector, hs6 in map_pairs],
)

# check source flags independently
in_scope_rows = [
    row for row in master
    if row["analysis_scope"] == "manufactured" and row["hs6"].strip().zfill(6) not in {"880510", "999999"}
]

multiple_sector_counts = Counter(hs6 for _, hs6 in map_pairs)
validation = {
    "source_files": ["Master_HS6.csv", "long_hs_sector.csv"],
    "master_rows": len(master),
    "unique_hs6_codes": len(set(hs6_codes)),
    "industry_rows": len(industry_by_code),
    "products_without_industry_code": sum(not row["isic4"] for row in product_rows),
    "sector_names": len(sector_names),
    "sector_product_links": len(map_pairs),
    "unique_products_in_sector_map": len(multiple_sector_counts),
    "products_linked_to_multiple_sectors": sum(count > 1 for count in multiple_sector_counts.values()),
    "missing_products_in_sector_map": len(missing_product_links),
    "in_scope_products": len(in_scope_rows),
    "shortlist_policy": "within-class top quartile of either score, generated by the Python notebook",
    "score_exports": [
        "data/sql_ready/analysis_product_scores.csv",
        "data/sql_ready/score_model_weights.csv"
    ],
    "excluded_datasets": ["Score_Weights.csv", "Opportunity_Scores.csv", "Weight_Stability_Top20.csv"]
}
(OUTPUT / "validation.json").write_text(json.dumps(validation, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(validation, ensure_ascii=False, indent=2))
