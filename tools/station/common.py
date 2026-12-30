"""Shared helpers of the station-management content builder (see build_station_data.py)."""
import csv
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STRINGS: dict[str, str] = {}
KEY = re.compile(r"^[A-Z][A-Z0-9_]*$")


def s(key: str, text: str) -> str:
    """Registers one translated line and returns its key."""
    assert KEY.match(key), key
    if key in STRINGS and STRINGS[key] != text:
        raise SystemExit(f"string {key} given twice with different text")
    STRINGS[key] = text
    return key


def many(rows: str) -> None:
    """'KEY = text' lines."""
    for line in rows.strip().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, text = line.split(" = ", 1)
        s(key.strip(), text.strip())


def write_json(path: str, data) -> None:
    target = ROOT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print("wrote", path)


def write_strings(path: str) -> None:
    target = ROOT / path
    with target.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(["keys", "he"])
        for key, text in STRINGS.items():
            writer.writerow([key, text])
    print("wrote", path, len(STRINGS), "rows")


def write_price_table(path: str, table_id: str, items: list[dict]) -> None:
    """A PriceTable .tres; every item: id, price and optional category, wallet, rank, given, mission, item, repeat, max."""
    lines = ['[gd_resource type="Resource" script_class="PriceTable" format=3]', "",
             '[ext_resource type="Script" path="res://data/economy/shop_item_data.gd" id="1_item"]',
             '[ext_resource type="Script" path="res://data/economy/price_table.gd" id="2_table"]', ""]
    refs = []
    for item in items:
        rid = "Resource_" + item["id"]
        refs.append(f'SubResource("{rid}")')
        lines += [f'[sub_resource type="Resource" id="{rid}"]', 'script = ExtResource("1_item")',
                  f'item_id = &"{item["id"]}"', f'name_key = "SHOP_{item["id"].upper()}"',
                  f'category = &"{item["category"]}"']
        if item.get("wallet"):
            lines.append(f'wallet = &"{item["wallet"]}"')
        if item.get("price"):
            lines.append(f'price = {item["price"]}')
        if item.get("rank", 1) > 1:
            lines.append(f'rank_required = {item["rank"]}')
        if item.get("given"):
            lines.append("given = true")
        if item.get("mission"):
            lines.append(f'required_mission = &"{item["mission"]}"')
        if item.get("item"):
            lines.append(f'required_item = &"{item["item"]}"')
        if item.get("repeat"):
            lines.append("repeatable = true")
        if item.get("max"):
            lines.append(f'max_count = {item["max"]}')
        lines.append("")
    lines += ["[resource]", 'script = ExtResource("2_table")', f'table_id = &"{table_id}"',
              f'items = Array[ExtResource("1_item")]([{", ".join(refs)}])', ""]
    (ROOT / path).write_text("\n".join(lines), encoding="utf-8")
    print("wrote", path, len(items), "items")
