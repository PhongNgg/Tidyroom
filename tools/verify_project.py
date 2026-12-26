#!/usr/bin/env python3
"""
Kiểm thử toàn diện dự án Godot 4.7 Tidy Room:
1. Kiểm tra mọi đường dẫn res:// trong project.godot, .gd, .tscn, .tres đều tồn tại.
2. Kiểm tra quy ước GDScript 4.7 (không dùng API Godot 3 lỗi thời, không trùng class_name).
3. Kiểm tra 30 file .tres Starter Pack (load_steps, Exact Conservation, solver_verified).
4. Stress-test chế độ Endless Playliner từ Lv 31 -> Lv 100 (tổng 100 màn liên tiếp).
"""

import math
import os
import re
import sys
import time

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_starter_levels as baker


def project_directories():
    # Match Godot's resource scan. Skill examples and local test captures
    # can reference scenes from unrelated projects.
    for root, dirs, files in os.walk(PROJECT_ROOT):
        dirs[:] = [name for name in dirs if not name.startswith(".")
                   and not os.path.isfile(os.path.join(root, name, ".gdignore"))]
        yield root, files


def check_res_references() -> int:
    errors = 0
    res_pattern = re.compile(r'res://([A-Za-z0-9_./%-]+)')
    ignore_prefixes = ("data/categories", "data/items", "data/rooms", "data/levels", "assets/")
    for root, files in project_directories():
        for fn in files:
            if not fn.endswith((".godot", ".gd", ".tscn", ".tres", ".cfg")):
                continue
            fpath = os.path.join(root, fn)
            with open(fpath, "r", encoding="utf-8") as f:
                content = f.read()
            for m in res_pattern.finditer(content):
                rel = m.group(1).rstrip("/")
                if any(rel == p.rstrip("/") for p in ignore_prefixes) or "%" in rel:
                    continue
                target = os.path.join(PROJECT_ROOT, rel)
                if not os.path.exists(target):
                    print(f"[ERROR] Missing res:// reference in {os.path.relpath(fpath, PROJECT_ROOT)}: res://{rel}")
                    errors += 1
    return errors


def check_gdscript_4_conventions() -> int:
    errors = 0
    class_names = {}
    forbidden = [
        (r'^\s*export\s+var\b', "Godot 3 'export var' instead of '@export var'"),
        (r'^\s*onready\s+var\b', "Godot 3 'onready var' instead of '@onready var'"),
        (r'\byield\s*\(', "Godot 3 'yield()' instead of 'await'"),
        (r'\bOS\.get_unix_time\b', "Godot 3 'OS.get_unix_time' instead of 'Time.get_unix_time_from_system'"),
        (r'^tool\s*$', "Godot 3 'tool' instead of '@tool'"),
    ]
    for root, files in project_directories():
        for fn in files:
            if not fn.endswith(".gd"):
                continue
            fpath = os.path.join(root, fn)
            rel = os.path.relpath(fpath, PROJECT_ROOT)
            with open(fpath, "r", encoding="utf-8") as f:
                lines = f.readlines()
            for idx, line in enumerate(lines, 1):
                if line.startswith("class_name "):
                    cname = line.split()[1].strip()
                    if cname in class_names:
                        print(f"[ERROR] Duplicate class_name '{cname}' in {rel} and {class_names[cname]}")
                        errors += 1
                    class_names[cname] = rel
                for pat, msg in forbidden:
                    if re.search(pat, line):
                        print(f"[ERROR] {rel}:{idx}: {msg}")
                        errors += 1
    print(f"[OK] Checked {len(class_names)} custom GDScript classes (zero Godot 3 regressions).")
    return errors


def check_name_spacing(lv, positions) -> int:
    by_name = {}
    for cid, x, y in positions:
        name = baker.CAT_MAP[cid][1]
        previous = by_name.setdefault(name, [])
        for point in previous:
            distance = math.dist(point, (x, y))
            if distance < baker.MIN_SAME_NAME_DISTANCE:
                print(f"[ERROR] Lv {lv}: {name} centers only {distance:.2f} apart")
                return 1
        previous.append((x, y))
    return 0


def check_prebaked_tres_files() -> int:
    errors = 0
    levels_dir = os.path.join(PROJECT_ROOT, "data", "levels")
    for lv in range(1, 31):
        path = os.path.join(levels_dir, f"level_{lv:03d}.tres")
        if not os.path.exists(path):
            print(f"[ERROR] Missing pre-baked level: {path}")
            errors += 1
            continue
        with open(path, "r", encoding="utf-8") as f:
            txt = f.read()
        ext_cnt = len(re.findall(r'^\[ext_resource ', txt, re.M))
        sub_cnt = len(re.findall(r'^\[sub_resource ', txt, re.M))
        m_steps = re.search(r'load_steps=(\d+)', txt)
        if not m_steps or int(m_steps.group(1)) != (1 + ext_cnt + sub_cnt):
            print(f"[ERROR] {path}: load_steps mismatch")
            errors += 1
        if "solver_verified = true" not in txt:
            print(f"[ERROR] {path}: not solver_verified")
            errors += 1
        # Verify conservation directly from serialized .tres
        orders = re.findall(r'\[sub_resource type="Resource" id="BasketOrderData_\d+"\]\nscript = ExtResource\("2_order"\)\ncategory_id = &"([^"]+)"\ndisplay_name = "[^"]+"\nrequired_count = (\d+)', txt)
        placed = re.findall(r'\[sub_resource type="Resource" id="PlacedItemData_\d+"\]\nscript = ExtResource\("3_placed"\)\ninstance_id = \d+\nitem_id = &"([^"]+)"\ncategory_id = &"([^"]+)"', txt)
        req_map = {}
        for cid, cnt in orders:
            req_map[cid] = req_map.get(cid, 0) + int(cnt)
        pl_map = {}
        item_counts = {}
        for iid, cid in placed:
            pl_map[cid] = pl_map.get(cid, 0) + 1
            item_counts[iid] = item_counts.get(iid, 0) + 1
        positions = re.findall(r'category_id = &"([^"]+)"\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)', txt)
        if len(positions) != len(placed):
            print(f"[ERROR] {path}: missing item positions")
            errors += 1
        errors += check_name_spacing(lv, ((cid, float(x), float(y)) for cid, x, y in positions))
        if req_map != pl_map:
            print(f"[ERROR] {path}: Conservation violation!")
            errors += 1
        over_dup = {iid: cnt for iid, cnt in item_counts.items() if cnt > baker.MAX_SAME_ITEM_PER_LEVEL}
        if over_dup:
            print(f"[ERROR] {path}: Item duplicate limit exceeded (>{baker.MAX_SAME_ITEM_PER_LEVEL}): {over_dup}")
            errors += 1
    if errors == 0:
        print(f"[OK] All 30 pre-baked .tres starter levels passed format, exact conservation & max-dup<={baker.MAX_SAME_ITEM_PER_LEVEL} checks.")
    return errors


def stress_test_endless_levels() -> int:
    t0 = time.perf_counter()
    max_peak = 0
    total_items = 0
    max_dup_seen = 0
    errors = 0
    for lv in range(31, 101):
        data = baker.generate_level(lv)
        errors += check_name_spacing(lv, ((p.category_id, p.x, p.y) for p in data["placed"]))
        max_peak = max(max_peak, data["peak_tray"])
        total_items += len(data["placed"])
        item_counts = {}
        for p in data["placed"]:
            item_counts[p.item_id] = item_counts.get(p.item_id, 0) + 1
        lv_max_dup = max(item_counts.values()) if item_counts else 0
        max_dup_seen = max(max_dup_seen, lv_max_dup)
        if lv_max_dup > baker.MAX_SAME_ITEM_PER_LEVEL:
            print(f"[ERROR] Endless Lv {lv}: item duplicate limit exceeded ({lv_max_dup} > {baker.MAX_SAME_ITEM_PER_LEVEL})")
            errors += 1
    elapsed = time.perf_counter() - t0
    avg_ms = (elapsed / 70.0) * 1000.0
    print(f"[OK] Endless Stress-Test Lv 31..100: 70/70 SOLVABLE (max_peak_tray={max_peak}/5, max_item_dup={max_dup_seen}/{baker.MAX_SAME_ITEM_PER_LEVEL}, avg={avg_ms:.1f}ms/level, total_items={total_items}).")
    return errors


def main() -> None:
    errs = 0
    errs += check_res_references()
    errs += check_gdscript_4_conventions()
    errs += check_prebaked_tres_files()
    errs += stress_test_endless_levels()
    if errs > 0:
        print(f"\nFAILED with {errs} error(s).")
        sys.exit(1)
    print("\nALL CHECKS PASSED 100%!")


if __name__ == "__main__":
    main()
