#!/usr/bin/env python3
"""
Offline Level Baker & Playliner Solver Verifier cho Tidy Room (Godot 4.7).
Sinh sẵn 30 màn Starter Pack (res://data/levels/level_001.tres .. level_030.tres)
tuân thủ chính xác thuật toán Reverse-Playliner + Sutherland-Hodgman Polygon Occlusion
+ LevelSolver (5 ô Tray cơ bản, 2 giỏ mở, không cần booster).
"""

import json
import math
import os
import random
import re
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data", "levels")
MASTER_SEED = 20261222
OCCLUSION_THRESHOLD = 0.15
OVERLAP_MIN = 0.20
OVERLAP_MAX = 0.48
SAME_LAYER_MAX_OVERLAP = 0.11
MAX_TOTAL_COVER_RATIO = 0.58
MAX_SAME_ITEM_PER_LEVEL = 2
MIN_SAME_NAME_DISTANCE = 220.0
LARGE_ITEM_SURFACE_AREA = 55000.0

# Đồng bộ 1-1 với UPRIGHT_CATEGORIES trong core/room_generator.gd
UPRIGHT_CATEGORIES = {
    "alarm_clock", "mirror", "night_lamp", "tissue_box",
    "bottled_drink", "sauce_bottle", "burger", "fries", "popcorn",
    "coffee_cup", "ceramic_mug", "milkshake", "paint_jar", "clapperboard",
    "speaker", "plush_toy", "dino_toy", "bowling_ball", "backpack",
    "shampoo_bottle", "rubber_duck", "spray_can", "toy_block",
}

# Đồng bộ 1-1 với DRAPE_CATEGORIES trong core/room_generator.gd và SoftDrape.FLEX
DRAPE_CATEGORIES = {
    "tshirt", "shirt", "pants", "dress", "skirt", "scarf",
    "towel", "pillow", "plush_toy", "backpack", "headphones",
}

# Tier enum matching LevelData.DifficultyTier
TIER_ONBOARDING = 0
TIER_NORMAL = 1
TIER_HARD = 2
TIER_SUPER_HARD = 3
TIER_RELIEF = 4

TIER_NAMES = {
    0: "ONBOARDING",
    1: "NORMAL",
    2: "HARD",
    3: "SUPER_HARD",
    4: "RELIEF",
}

SAWTOOTH_CYCLE = [
    TIER_NORMAL,
    TIER_NORMAL,
    TIER_NORMAL,
    TIER_HARD,
    TIER_RELIEF,
    TIER_NORMAL,
    TIER_NORMAL,
    TIER_HARD,
    TIER_RELIEF,
    TIER_SUPER_HARD,
]

# Đồng bộ với core/content_catalog.gd
CATEGORIES = [
    ("bottled_drink", "Bottled Drink", ["sauce_bottle", "shampoo_bottle"], (68, 114), False),
    ("sauce_bottle", "Sauce Bottle", ["bottled_drink"], (64, 108), False),
    ("onion_rings", "Onion Rings", ["popcorn", "fries"], (96, 86), False),
    ("burger", "Burger", ["croissant", "sandwich"], (96, 88), False),
    ("fries", "French Fries", ["popcorn", "onion_rings"], (82, 98), False),
    ("popcorn", "Popcorn", ["fries", "onion_rings"], (90, 104), False),
    ("coffee_cup", "Coffee Cup", ["ceramic_mug", "milkshake"], (74, 96), False),
    ("ceramic_mug", "Ceramic Mug", ["coffee_cup", "milkshake"], (78, 88), False),
    ("milkshake", "Milkshake", ["coffee_cup", "bottled_drink"], (70, 112), False),
    ("croissant", "Croissant", ["burger", "sandwich"], (94, 74), False),
    ("sandwich", "Sandwich", ["burger", "croissant"], (96, 80), False),
    ("pizza_box", "Pizza Box", ["laptop", "sketch_frame"], (142, 118), True),
    ("notebook", "Notebook", ["textbook", "comic_book"], (96, 112), False),
    ("textbook", "Textbook", ["notebook", "comic_book"], (104, 118), False),
    ("comic_book", "Comic Book", ["notebook", "textbook"], (98, 114), False),
    ("paint_brush", "Paint Brush", ["pencil", "screwdriver"], (114, 48), False),
    ("pencil", "Pencil", ["paint_brush", "toothbrush"], (108, 42), False),
    ("paint_jar", "Paint Jar", ["ceramic_mug", "spray_can"], (72, 84), False),
    ("sketch_frame", "Art Frame", ["pizza_box", "laptop"], (138, 116), True),
    ("scissors", "Scissors", ["wrench", "screwdriver"], (106, 56), False),
    ("laptop", "Laptop", ["pizza_box", "sketch_frame"], (146, 116), True),
    ("clapperboard", "Clapperboard", ["speaker", "notebook"], (104, 92), False),
    ("cinema_glasses", "3D Glasses", ["eyeglasses"], (106, 56), False),
    ("eyeglasses", "Eyeglasses", ["cinema_glasses"], (102, 52), False),
    ("speaker", "Speaker", ["clapperboard", "toy_block"], (94, 106), False),
    ("headphones", "Headphones", ["eyeglasses", "bowling_ball"], (96, 94), False),
    ("plush_toy", "Plush Toy", ["dino_toy", "rubber_duck"], (102, 102), False),
    ("dino_toy", "Dino Toy", ["plush_toy", "rubber_duck"], (104, 98), False),
    ("bowling_ball", "Bowling Ball", ["rubber_duck", "headphones"], (96, 96), False),
    ("pillow", "Pillow", ["tshirt", "backpack"], (138, 114), True),
    ("alarm_clock", "Alarm Clock", ["headphones", "bowling_ball"], (88, 102), False),
    ("mirror", "Mirror", ["alarm_clock", "night_lamp"], (82, 118), False),
    ("night_lamp", "Night Lamp", ["mirror", "shampoo_bottle"], (84, 122), False),
    ("phone", "Phone", ["notebook", "laptop"], (70, 98), False),
    ("tissue_box", "Tissue Box", ["toy_block", "speaker"], (102, 94), False),
    ("tshirt", "T-Shirt", ["shirt", "towel"], (126, 112), True),
    ("shirt", "Shirt", ["tshirt", "dress"], (126, 114), True),
    ("pants", "Pants", ["skirt", "tshirt"], (112, 126), True),
    ("dress", "Dress", ["skirt", "shirt"], (132, 132), True),
    ("skirt", "Skirt", ["dress", "pants"], (116, 94), False),
    ("scarf", "Scarf", ["towel", "tshirt"], (106, 102), False),
    ("backpack", "Backpack", ["pillow", "tshirt"], (132, 122), True),
    ("shampoo_bottle", "Shampoo", ["bottled_drink", "spray_can"], (70, 114), False),
    ("towel", "Rolled Towel", ["tshirt", "pillow"], (106, 78), False),
    ("rubber_duck", "Rubber Duck", ["plush_toy", "dino_toy"], (84, 84), False),
    ("toothbrush", "Toothbrush", ["pencil", "screwdriver"], (106, 40), False),
    ("wrench", "Wrench", ["screwdriver", "scissors"], (118, 52), False),
    ("screwdriver", "Screwdriver", ["wrench", "paint_brush"], (114, 44), False),
    ("spray_can", "Spray Can", ["shampoo_bottle", "paint_jar"], (68, 110), False),
    ("toy_block", "Toy Block", ["speaker", "fries"], (84, 84), False),
]

CAT_MAP = {c[0]: c for c in CATEGORIES}

# Đồng bộ 1-1 với VARIANT_SIZE_OVERRIDES trong core/content_catalog.gd
VARIANT_SIZE_OVERRIDES: Dict[str, Tuple[float, float]] = {
    "bottled_drink_v4": (64.0, 120.0),
    "bottled_drink_v5": (76.0, 102.0),
    "pizza_box_v4": (148.0, 124.0),
    "pizza_box_v5": (134.0, 112.0),
    "speaker_v4": (114.0, 76.0),
    "towel_v4": (112.0, 86.0),
    "wrench_v4": (124.0, 58.0),
    "screwdriver_v4": (96.0, 48.0),
}

ITEMS_SPRITES_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "sprites",
    "items",
)


MAX_AUTO_VARIANTS = 10  # Matches ContentCatalog.


def _scan_available_variants() -> Dict[str, List[int]]:
    avail = {}
    for cid in CAT_MAP:
        variants = [
            v for v in range(1, MAX_AUTO_VARIANTS + 1)
            if os.path.isfile(os.path.join(ITEMS_SPRITES_DIR, f"{cid}_v{v}.webp"))
        ]
        # RoomGenerator sorts by item ID, so v10 precedes v6.
        avail[cid] = sorted(variants, key=str) or [1, 2, 3]
    return avail


AVAILABLE_VARIANTS: Dict[str, List[int]] = _scan_available_variants()

ROOMS = [
    ("study_desk", "Study Desk", ["notebook", "textbook", "pencil", "scissors", "coffee_cup", "eyeglasses", "laptop", "backpack", "phone", "night_lamp"]),
    ("cozy_kitchen", "Cozy Kitchen", ["ceramic_mug", "bottled_drink", "sauce_bottle", "croissant", "sandwich", "pizza_box", "coffee_cup", "burger"]),
    ("living_room", "Living Room", ["pillow", "headphones", "comic_book", "ceramic_mug", "plush_toy", "laptop", "eyeglasses", "popcorn", "scarf", "phone", "tissue_box", "night_lamp"]),
    ("mini_cafe", "Coffee Bar", ["coffee_cup", "croissant", "milkshake", "sandwich", "ceramic_mug", "bottled_drink", "burger", "fries"]),
    ("bedroom_nook", "Cozy Bedroom", ["tshirt", "pillow", "backpack", "eyeglasses", "plush_toy", "notebook", "headphones", "laptop", "shirt", "pants", "dress", "skirt", "scarf", "alarm_clock", "mirror", "night_lamp", "phone", "tissue_box"]),
    ("art_studio", "Art Studio", ["paint_brush", "paint_jar", "sketch_frame", "pencil", "scissors", "notebook", "ceramic_mug", "pillow", "backpack", "tshirt"]),
    ("cinema_lobby", "Cinema Lobby", ["bottled_drink", "onion_rings", "burger", "fries", "popcorn", "clapperboard", "cinema_glasses", "plush_toy", "dino_toy", "laptop", "speaker", "bowling_ball", "milkshake", "pizza_box", "tshirt", "pants", "pillow", "scarf"]),
    ("bathroom_vanity", "Bathroom Vanity", ["towel", "shampoo_bottle", "toothbrush", "rubber_duck", "spray_can", "ceramic_mug", "eyeglasses", "tshirt", "shirt", "pants", "mirror", "tissue_box"]),
    ("kids_playroom", "Kids Playroom", ["toy_block", "dino_toy", "plush_toy", "comic_book", "bowling_ball", "pillow", "backpack", "pencil", "rubber_duck", "headphones", "dress", "skirt"]),
    ("retro_garage", "Retro Workshop", ["wrench", "screwdriver", "spray_can", "scissors", "paint_jar", "speaker", "backpack", "bottled_drink", "pizza_box", "laptop", "tshirt", "towel", "scarf"]),
]

# The game and baker use the same ordered surface polygons and weights.
def _load_surfaces():
    path = os.path.join(os.path.dirname(OUT_DIR), "..", "core", "room_surfaces.gd")
    with open(path, encoding="utf-8") as src:
        targets, zones = src.read().split("const ZONES :=", 1)
    floor_targets = json.loads(targets.split("const FLOOR_TARGETS :=", 1)[1])
    rooms = json.loads(zones)
    return floor_targets, {
        room: ([list(zip(row[1::2], row[2::2])) for row in surfaces.values()],
               [row[0] / 100.0 for row in surfaces.values()],
               [name.startswith("drape_") for name in surfaces.keys()])
        for room, surfaces in rooms.items()
    }


FLOOR_TARGETS, ROOM_ZONES = _load_surfaces()
MAIN_FLOOR_POLY = ROOM_ZONES["study_desk"][0][0]
ACTIVE_ZONES: List[List[Tuple[float, float]]] = [MAIN_FLOOR_POLY]
ACTIVE_ZONE_WEIGHTS: List[float] = [1.0]
ACTIVE_ZONE_IS_DRAPE: List[bool] = [False]
ACTIVE_FLOOR_POLY = MAIN_FLOOR_POLY


def is_drape_zone(zone_idx: int) -> bool:
    return 0 <= zone_idx < len(ACTIVE_ZONE_IS_DRAPE) and ACTIVE_ZONE_IS_DRAPE[zone_idx]


def _load_item_hulls() -> Dict[str, List[Tuple[float, float]]]:
    """Đọc 1-1 đa giác lồi silhouette từ core/item_silhouettes.gd (Single Source of Truth)."""
    gd_path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "core", "item_silhouettes.gd")
    hulls: Dict[str, List[Tuple[float, float]]] = {}
    if not os.path.exists(gd_path):
        return hulls
    txt = open(gd_path, "r", encoding="utf-8").read()
    for m in re.finditer(r'&"([^"]+)":\s*\[([^\]]+)\]', txt):
        iid = m.group(1)
        nums = [float(v.strip()) for v in m.group(2).split(",") if v.strip()]
        pts = [(nums[i], nums[i + 1]) for i in range(0, len(nums) - 1, 2)]
        if len(pts) >= 3:
            hulls[iid] = pts
    return hulls


ITEM_HULLS: Dict[str, List[Tuple[float, float]]] = _load_item_hulls()


def point_in_poly(x: float, y: float, poly: List[Tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / ((yj - yi) + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def is_in_spawn_zones(x: float, y: float) -> bool:
    return any(point_in_poly(x, y, poly) for poly in ACTIVE_ZONES)


def is_item_in_zone(zone_idx: int, cx: float, cy: float, w: float, h: float, rot_deg: float, margin_ratio: float = -1.0) -> bool:
    if zone_idx < 0 or zone_idx >= len(ACTIVE_ZONES):
        return False
    poly = ACTIVE_ZONES[zone_idx]
    if not point_in_poly(cx, cy, poly):
        return False
    m = margin_ratio if margin_ratio >= 0.0 else (0.42 if zone_idx == 0 else (0.0 if is_drape_zone(zone_idx) else 0.10))
    if w <= 0.0 or h <= 0.0 or m <= 0.0:
        return True
    hw, hh = w * m, h * m
    rad = math.radians(rot_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    for dx, dy in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)):
        wx = cx + dx * ca - dy * sa
        wy = cy + dx * sa + dy * ca
        if not point_in_poly(wx, wy, poly):
            return False
    return True


def is_item_in_spawn_zones(cx: float, cy: float, w: float, h: float, rot_deg: float, margin_ratio: float = 0.42) -> bool:
    for zi in range(len(ACTIVE_ZONES)):
        m = margin_ratio if zi == 0 else min(margin_ratio, 0.10)
        if is_item_in_zone(zi, cx, cy, w, h, rot_deg, m):
            return True
    return False


def sample_in_zone(zone_idx: int, rng: random.Random, w: float = 0.0, h: float = 0.0, rot_deg: float = 0.0, margin_ratio: float = -1.0) -> Tuple[float, float]:
    poly = ACTIVE_ZONES[zone_idx] if 0 <= zone_idx < len(ACTIVE_ZONES) else ACTIVE_FLOOR_POLY
    min_x = min(p[0] for p in poly)
    max_x = max(p[0] for p in poly)
    min_y = min(p[1] for p in poly)
    max_y = max(p[1] for p in poly)
    drape = is_drape_zone(zone_idx)
    m = margin_ratio if margin_ratio >= 0.0 else (0.42 if zone_idx == 0 else (0.0 if drape else 0.10))
    check_fp = (w > 0.0 and h > 0.0 and m > 0.0)
    for _ in range(44):
        if zone_idx > 0 and len(poly) == 4:
            u = rng.uniform(0.08, 0.92) if drape else rng.uniform(0.06, 0.94)
            v = rng.uniform(0.20, 0.80) if drape else rng.uniform(0.06, 0.94)
            cx, cy = ((1-v)*((1-u)*a+u*b) + v*((1-u)*d+u*c) for a,b,c,d in zip(*poly))
        else:
            cx = rng.uniform(min_x, max_x)
            cy = rng.uniform(min_y, max_y)
        if check_fp:
            if is_item_in_zone(zone_idx, cx, cy, w, h, rot_deg, m):
                return (cx, cy)
        elif point_in_poly(cx, cy, poly):
            return (cx, cy)
    return ((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)


def sample_in_zones(rng: random.Random, w: float = 0.0, h: float = 0.0, rot_deg: float = 0.0) -> Tuple[float, float]:
    return sample_in_zone(0, rng, w, h, rot_deg)


def compute_item_poly(cx: float, cy: float, w: float, h: float, rot_deg: float, item_id: str = "", scale: float = 1.0) -> List[Tuple[float, float]]:
    hull = ITEM_HULLS.get(item_id) if item_id else None
    rad = math.radians(rot_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    if hull:
        return [(cx + (x * scale) * ca - (y * scale) * sa, cy + (x * scale) * sa + (y * scale) * ca) for x, y in hull]
    hw, hh = w * 0.46, h * 0.46
    corners = [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in corners]


def poly_area(poly: List[Tuple[float, float]]) -> float:
    n = len(poly)
    if n < 3:
        return 0.0
    s = 0.0
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        s += x1 * y2 - x2 * y1
    return abs(s) * 0.5


def clip_convex_polygons(subject: List[Tuple[float, float]], clip: List[Tuple[float, float]]) -> List[Tuple[float, float]]:
    """Sutherland-Hodgman clipping for convex oriented boxes (counter-clockwise or clockwise)."""
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    # Ensure positive winding for clip polygon
    signed = sum((clip[i][0] * clip[(i + 1) % len(clip)][1] - clip[(i + 1) % len(clip)][0] * clip[i][1]) for i in range(len(clip)))
    if signed < 0:
        clip = list(reversed(clip))

    output = list(subject)
    for i in range(len(clip)):
        cp1 = clip[i]
        cp2 = clip[(i + 1) % len(clip)]
        inp = output
        output = []
        if not inp:
            break
        s = inp[-1]
        for e in inp:
            e_in = cross(cp1, cp2, e) >= 0
            s_in = cross(cp1, cp2, s) >= 0
            if e_in:
                if not s_in:
                    output.append(_line_intersect(s, e, cp1, cp2))
                output.append(e)
            elif s_in:
                output.append(_line_intersect(s, e, cp1, cp2))
            s = e
    return output


def _line_intersect(p1, p2, p3, p4):
    x1, y1 = p1
    x2, y2 = p2
    x3, y3 = p3
    x4, y4 = p4
    denom = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
    if abs(denom) < 1e-12:
        return p2
    t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / denom
    return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))


def overlap_area(poly_a, poly_b) -> float:
    clipped = clip_convex_polygons(poly_a, poly_b)
    return poly_area(clipped)


def poly_aabb(poly):
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    return (min(xs), min(ys), max(xs), max(ys))


def aabb_intersects(a, b) -> bool:
    return not (a[2] < b[0] or b[2] < a[0] or a[3] < b[1] or b[3] < a[1])


@dataclass
class Order:
    category_id: str
    display_name: str
    required_count: int
    wave_index: int
    is_choke_order: bool


@dataclass
class Placed:
    instance_id: int
    item_id: str
    category_id: str
    x: float
    y: float
    rotation_deg: float
    scale: float
    layer_index: int
    z_order: int
    target_wave_index: int
    w: float
    h: float


def _room_order(block: int) -> list:
    # Mirror DifficultyCalculator._room_order without using the layout RNG.
    order = list(range(10))
    start = 5 if block == 0 else 0
    state = 20261222 + block % 1000000000
    for i in range(9, start, -1):
        state = (state * 48271) % 2147483647
        j = start + state % (i - start + 1)
        order[i], order[j] = order[j], order[i]
    return order


def _room_index(lv: int) -> int:
    block, slot = divmod(lv - 1, 10)
    order = _room_order(block)
    if slot >= 8 and order[9] == _room_order(block + 1)[0]:
        slot = 17 - slot
    return order[slot]


def get_profile(lv: int) -> dict:
    if lv <= 5:
        profiles = {
            1: dict(level_number=1, tier=TIER_ONBOARDING, room_index=0, category_count=8, min_cnt=4, max_cnt=5, max_layers=1, choke_nodes=0, confusion_pairs=0, max_peak=1, tut="tap_basic"),
            2: dict(level_number=2, tier=TIER_ONBOARDING, room_index=1, category_count=12, min_cnt=5, max_cnt=5, max_layers=2, choke_nodes=1, confusion_pairs=0, max_peak=2, tut="occlusion_zoom"),
            3: dict(level_number=3, tier=TIER_ONBOARDING, room_index=2, category_count=22, min_cnt=6, max_cnt=6, max_layers=3, choke_nodes=1, confusion_pairs=1, max_peak=3, tut="tray_autotransfer"),
            4: dict(level_number=4, tier=TIER_ONBOARDING, room_index=3, category_count=24, min_cnt=6, max_cnt=7, max_layers=3, choke_nodes=1, confusion_pairs=1, max_peak=3, tut="boosters_intro"),
            5: dict(level_number=5, tier=TIER_ONBOARDING, room_index=4, category_count=25, min_cnt=6, max_cnt=7, max_layers=3, choke_nodes=2, confusion_pairs=2, max_peak=3, tut="graduation"),
        }
        return profiles[lv]
    offset = lv - 6
    cycle = offset // 10
    pos = offset % 10
    tier = SAWTOOTH_CYCLE[pos]
    prog = min(1.0, math.log(cycle + 1) / math.log(12.0))
    room_idx = _room_index(lv)

    if tier == TIER_NORMAL:
        ramp = 1 if pos in (2, 6) else 0
        return dict(level_number=lv, tier=tier, room_index=room_idx, category_count=25 + ramp * 2 + round(prog * 4), min_cnt=6, max_cnt=7, max_layers=3 + ramp, choke_nodes=2 + ramp, confusion_pairs=1 + ramp + round(prog * 2), max_peak=4, tut="")
    elif tier == TIER_HARD:
        return dict(level_number=lv, tier=tier, room_index=room_idx, category_count=30 + round(prog * 5), min_cnt=6, max_cnt=8, max_layers=5, choke_nodes=4, confusion_pairs=3 + round(prog * 2), max_peak=4, tut="")
    elif tier == TIER_SUPER_HARD:
        return dict(level_number=lv, tier=tier, room_index=room_idx, category_count=34 + round(prog * 6), min_cnt=7, max_cnt=8, max_layers=6, choke_nodes=5, confusion_pairs=5 + round(prog * 2), max_peak=4, tut="")
    else:
        return dict(level_number=lv, tier=TIER_RELIEF, room_index=room_idx, category_count=22 + round(prog * 3), min_cnt=6, max_cnt=6, max_layers=2, choke_nodes=1, confusion_pairs=0, max_peak=2, tut="")


def build_occlusion(placed: List[Placed]):
    ordered = sorted(placed, key=lambda p: p.z_order)
    polys = {}
    areas = {}
    aabbs = {}
    blocked_by = {p.instance_id: [] for p in ordered}
    blocking = {p.instance_id: [] for p in ordered}
    for p in ordered:
        poly = compute_item_poly(p.x, p.y, p.w * p.scale, p.h * p.scale, p.rotation_deg, p.item_id, p.scale)
        polys[p.instance_id] = poly
        areas[p.instance_id] = max(1.0, poly_area(poly))
        aabbs[p.instance_id] = poly_aabb(poly)

    n = len(ordered)
    for i in range(n):
        li = ordered[i]
        la = aabbs[li.instance_id]
        lp = polys[li.instance_id]
        larea = areas[li.instance_id]
        for j in range(i + 1, n):
            ui = ordered[j]
            if ui.z_order <= li.z_order:
                continue
            if not aabb_intersects(la, aabbs[ui.instance_id]):
                continue
            ov = overlap_area(lp, polys[ui.instance_id])
            if ov / larea >= OCCLUSION_THRESHOLD:
                blocked_by[li.instance_id].append(ui.instance_id)
                blocking[ui.instance_id].append(li.instance_id)
    return blocked_by, blocking


def solve_level(orders: List[Order], placed: List[Placed], base_tray: int = 5):
    blocked_by, blocking = build_occlusion(placed)
    # Match OcclusionGraph insertion order for equal solver scores.
    active = dict.fromkeys(blocked_by, True)
    by_id = {p.instance_id: p for p in placed}

    queue_idx = 0
    slots = [None, None]
    collected = [0, 0]
    for s in range(2):
        if queue_idx < len(orders):
            slots[s] = orders[queue_idx]
            queue_idx += 1

    tray: List[str] = []
    peak_tray = 0
    peak_culprits: List[int] = []
    # Khớp 100% Runtime: tray chạm base_tray (5/5) là THUA ngay, nên giới hạn sống tối đa là base_tray - 1 (= 4)
    max_live_tray = max(1, base_tray - 1)

    def all_done():
        return queue_idx >= len(orders) and all(slots[s] is None or collected[s] >= slots[s].required_count for s in range(2))

    def open_cats():
        return [slots[s].category_id for s in range(2) if slots[s] is not None and collected[s] < slots[s].required_count]

    def upcoming_rank(cat_id: str) -> int:
        if cat_id in open_cats():
            return 0
        for idx in range(queue_idx, len(orders)):
            if orders[idx].category_id == cat_id:
                return (idx - queue_idx) + 1
        return 999

    def remove_from_graph(iid: int):
        active[iid] = False
        for child in list(blocking[iid]):
            if active[child] and iid in blocked_by[child]:
                blocked_by[child].remove(iid)

    steps = 0
    limit = len(placed) * 3 + 20
    while not all_done() and steps < limit:
        # 1. Auto-Transfer from Tray
        moved_tray = False
        keep = True
        while keep:
            keep = False
            for s in range(2):
                if slots[s] is None or collected[s] >= slots[s].required_count:
                    continue
                cat = slots[s].category_id
                while cat in tray and collected[s] < slots[s].required_count:
                    tray.remove(cat)
                    collected[s] += 1
                    moved_tray = True
                    keep = True
                if collected[s] >= slots[s].required_count:
                    if queue_idx < len(orders):
                        slots[s] = orders[queue_idx]
                        collected[s] = 0
                        queue_idx += 1
                    else:
                        slots[s] = None
                        collected[s] = 0
        if moved_tray:
            continue

        free_ids = [iid for iid, is_act in active.items() if is_act and len(blocked_by[iid]) == 0]
        oc = open_cats()

        # 2. Direct matching free pick
        best_direct = -1
        best_score = -1e9
        for iid in free_ids:
            cat = by_id[iid].category_id
            slot_match = -1
            rem_best = 999
            for s in range(2):
                if slots[s] is not None and slots[s].category_id == cat and collected[s] < slots[s].required_count:
                    rem = slots[s].required_count - collected[s]
                    if rem < rem_best:
                        rem_best = rem
                        slot_match = s
            if slot_match != -1:
                sc = (10 - rem_best) * 20.0 + len(blocking[iid]) * 5.0
                if sc > best_score:
                    best_score = sc
                    best_direct = iid

        if best_direct != -1:
            cat = by_id[best_direct].category_id
            for s in range(2):
                if slots[s] is not None and slots[s].category_id == cat and collected[s] < slots[s].required_count:
                    collected[s] += 1
                    if collected[s] >= slots[s].required_count:
                        if queue_idx < len(orders):
                            slots[s] = orders[queue_idx]
                            collected[s] = 0
                            queue_idx += 1
                        else:
                            slots[s] = None
                            collected[s] = 0
                    break
            remove_from_graph(best_direct)
            steps += 1
            continue

        # 3. Pick blocker into tray (thất bại nếu thêm vào sẽ chạm ngưỡng đầy khay 5/5)
        if len(tray) >= max_live_tray:
            culprits = [iid for iid, is_act in active.items() if is_act and by_id[iid].category_id in oc and len(blocked_by[iid]) > 0]
            return False, peak_tray, culprits, peak_culprits

        # Reverse BFS for needed ancestors
        dist = {}
        q = []
        for iid, is_act in active.items():
            if is_act and by_id[iid].category_id in oc:
                for b in blocked_by[iid]:
                    if b not in dist:
                        dist[b] = 1
                        q.append(b)
        head = 0
        while head < len(q):
            cur = q[head]
            head += 1
            if dist[cur] >= 5:
                continue
            for up in blocked_by[cur]:
                if up not in dist:
                    dist[up] = dist[cur] + 1
                    q.append(up)

        best_blocker = -1
        best_bscore = -1e9
        for iid in free_ids:
            sc = 0.0
            for ch in blocking[iid]:
                if active[ch] and by_id[ch].category_id in oc:
                    sc += 10.0 + (120.0 if len(blocked_by[ch]) == 1 else 45.0)
            if iid in dist:
                sc += max(10.0, 80.0 - dist[iid] * 18.0)
            rk = upcoming_rank(by_id[iid].category_id)
            if rk <= 2:
                sc += 35.0 / max(1, rk)
            elif rk <= 4:
                sc += 12.0
            sc += len(blocking[iid]) * 3.0
            if sc > best_bscore:
                best_bscore = sc
                best_blocker = iid

        if best_blocker == -1:
            return False, peak_tray, [], peak_culprits
        tray.append(by_id[best_blocker].category_id)
        if len(tray) > peak_tray:
            peak_tray = len(tray)
            peak_culprits = [iid for iid, is_act in active.items() if is_act and by_id[iid].category_id in oc and len(blocked_by[iid]) > 0]
        remove_from_graph(best_blocker)
        steps += 1

    return all_done(), peak_tray, [], peak_culprits


def _generate_attempt(prof: dict, room_id: str, room_title: str, pref_cats: List[str], seed: int):
    rng = random.Random(seed)

    # Select categories
    target_cnt = min(prof["category_count"], len(CATEGORIES))
    chosen: List[str] = []
    pref_copy = list(pref_cats)
    rng.shuffle(pref_copy)
    for c in pref_copy:
        if len(chosen) >= target_cnt:
            break
        if c in CAT_MAP and c not in chosen:
            chosen.append(c)

    pairs_added = 0
    for c in list(chosen):
        if pairs_added >= prof["confusion_pairs"] or len(chosen) >= target_cnt:
            break
        for partner in CAT_MAP[c][2]:
            if partner in CAT_MAP and partner not in chosen and len(chosen) < target_cnt:
                chosen.append(partner)
                pairs_added += 1
                break

    all_cids = [c[0] for c in CATEGORIES]
    rng.shuffle(all_cids)
    for c in all_cids:
        if len(chosen) >= target_cnt:
            break
        if c not in chosen:
            chosen.append(c)
    rng.shuffle(chosen)

    # Choke waves
    choke_set = set()
    if prof["choke_nodes"] > 0 and len(chosen) > 3:
        span = max(1, (len(chosen) - 2) - 2 + 1)
        step = max(2.0, span / float(prof["choke_nodes"]))
        cur = 2.0
        for _ in range(prof["choke_nodes"]):
            choke_set.add(max(2, min(len(chosen) - 2, round(cur))))
            cur += step

    orders: List[Order] = []
    for w, cid in enumerate(chosen):
        orders.append(Order(
            category_id=cid,
            display_name=CAT_MAP[cid][1],
            required_count=rng.randint(prof["min_cnt"], prof["max_cnt"]),
            wave_index=w,
            is_choke_order=(w in choke_set),
        ))

    max_layers = max(1, prof["max_layers"])
    max_lidx = max_layers - 1
    raw_items: List[Placed] = []
    buried_targets: Dict[int, List[Placed]] = {}
    iid = 1
    # Ràng buộc trần toàn màn: mỗi biến thể item_id chỉ xuất hiện tối đa MAX_SAME_ITEM_PER_LEVEL lần
    remaining_budget_by_cat: Dict[str, int] = {
        cid: len(AVAILABLE_VARIANTS.get(cid, [1, 2, 3])) * MAX_SAME_ITEM_PER_LEVEL
        for cid in CAT_MAP
    }
    for o in orders:
        cap = remaining_budget_by_cat.get(o.category_id, 0)
        if o.required_count > cap:
            o.required_count = cap
        remaining_budget_by_cat[o.category_id] = max(0, cap - o.required_count)

    total_planned = sum(o.required_count for o in orders)
    density_scale = 1.0 if prof["level_number"] <= 2 else min(1.30, 1.23 * math.sqrt(160.0 / total_planned))

    item_usage_counts: Dict[str, int] = {}
    for o in orders:
        w = o.wave_index
        is_canopy = CAT_MAP[o.category_id][4]
        avail_variants = AVAILABLE_VARIANTS.get(o.category_id, [1, 2, 3])
        bag: List[int] = []
        last_picked_v: Optional[int] = None
        spawned_for_order = 0
        for k in range(o.required_count):
            if not bag:
                min_used = min(
                    (item_usage_counts.get(f"{o.category_id}_v{vv}", 0) for vv in avail_variants),
                    default=MAX_SAME_ITEM_PER_LEVEL,
                )
                if min_used >= MAX_SAME_ITEM_PER_LEVEL:
                    break
                bag = [
                    vv for vv in avail_variants
                    if item_usage_counts.get(f"{o.category_id}_v{vv}", 0) == min_used
                ]
                rng.shuffle(bag)
                if len(bag) >= 2 and bag[0] == last_picked_v:
                    bag[0], bag[-1] = bag[-1], bag[0]
            v = bag.pop(0)
            last_picked_v = v
            item_id = f"{o.category_id}_v{v}"
            item_usage_counts[item_id] = item_usage_counts.get(item_id, 0) + 1
            spawned_for_order += 1
            cat_w, cat_h = VARIANT_SIZE_OVERRIDES.get(item_id, CAT_MAP[o.category_id][3])
            max_rot = 8.0 if o.category_id in UPRIGHT_CATEGORIES else 24.0
            rot = round(rng.uniform(-max_rot, max_rot), 1)
            sc = round(rng.uniform(0.95, 1.05) * density_scale, 3)
            is_choke_buried = False
            if max_layers == 1:
                lidx = 0
            elif w <= 1:
                lidx = max_lidx
            elif o.is_choke_order and k == o.required_count - 1:
                lidx = 0
                is_choke_buried = True
            elif o.is_choke_order and k == o.required_count - 2 and max_layers >= 3:
                lidx = min(1, max_lidx - 1)
                is_choke_buried = True
            else:
                wp = float(w) / float(max(1, len(orders) - 1))
                dl = round((1.0 - wp * 0.72) * max_lidx)
                lidx = max(0, min(max_lidx, dl + rng.randint(-1, 1)))
                if is_canopy:
                    lidx = max(0, lidx - 1)

            p = Placed(
                instance_id=iid,
                item_id=item_id,
                category_id=o.category_id,
                x=0.0,
                y=0.0,
                rotation_deg=rot,
                scale=sc,
                layer_index=lidx,
                z_order=0,
                target_wave_index=w,
                w=cat_w,
                h=cat_h,
            )
            iid += 1
            raw_items.append(p)
            if is_choke_buried and w + 1 < len(orders):
                buried_targets.setdefault(w + 1, []).append(p)
        o.required_count = spawned_for_order

    zone_count = max(1, len(ACTIVE_ZONES))
    edge_gaps = _build_edge_gaps(ACTIVE_FLOOR_POLY, rng)
    pile_centers_by_zone = {
        zi: _build_pile_centers_for_zone(zi, total_planned, rng, room_id)
        for zi in range(zone_count)
    }
    zone_areas = [poly_area(z) for z in ACTIVE_ZONES]
    fallback_zones = sorted(range(zone_count), key=zone_areas.__getitem__, reverse=True)
    zone_counts = [0] * zone_count
    item_zone_map: Dict[int, int] = {}
    item_pile_map: Dict[int, int] = {}

    # Weighted fair distribution keeps narrow shelves populated even on short levels.
    drape_zone_count = sum(1 for zi in range(zone_count) if is_drape_zone(zi))
    non_drape_items = [it for it in raw_items if it.category_id not in DRAPE_CATEGORIES]
    drape_items = [it for it in raw_items if it.category_id in DRAPE_CATEGORIES]
    rng.shuffle(non_drape_items)
    rng.shuffle(drape_items)
    strict_drape = drape_zone_count > 0 and len(drape_items) >= drape_zone_count * 2
    assignment = non_drape_items + drape_items
    for it in assignment:
        is_large = CAT_MAP[it.category_id][4]
        is_drape_item = it.category_id in DRAPE_CATEGORIES
        eligible = []
        for zi in range(zone_count):
            if is_drape_zone(zi):
                if strict_drape and not is_drape_item:
                    continue
            elif zi > 0 and is_large and zone_areas[zi] < LARGE_ITEM_SURFACE_AREA:
                continue
            eligible.append(zi)
        chosen_z = min(
            eligible or [0],
            key=lambda zi: (zone_counts[zi] + 0.5) / ACTIVE_ZONE_WEIGHTS[zi],
        )
        if is_drape_zone(chosen_z):
            it.rotation_deg = max(-14.0, min(14.0, it.rotation_deg))
        item_zone_map[it.instance_id] = chosen_z
        z_piles = pile_centers_by_zone[chosen_z]
        item_pile_map[it.instance_id] = zone_counts[chosen_z] % max(1, len(z_piles))
        zone_counts[chosen_z] += 1

    raw_items.sort(key=lambda it: (it.layer_index, 0 if CAT_MAP[it.category_id][4] else 1, it.target_wave_index))
    by_layer: Dict[int, List[Placed]] = {l: [] for l in range(max_layers)}
    placed_polys: Dict[int, List[Tuple[float, float]]] = {}
    placed_areas: Dict[int, float] = {}
    placed_aabbs: Dict[int, Tuple[float, float, float, float]] = {}
    covered_ratio: Dict[int, float] = {}
    positions_by_name: Dict[str, List[Tuple[float, float]]] = {}

    for p in raw_items:
        same_l = by_layer[p.layer_index]
        low_l = by_layer[p.layer_index - 1] if p.layer_index > 0 else []
        all_low = [it for prev_l in range(p.layer_index) for it in by_layer[prev_l]]
        anchor = None
        if p.layer_index > 0 and buried_targets.get(p.target_wave_index):
            tlist = buried_targets[p.target_wave_index]
            for t_idx, cand_t in enumerate(tlist):
                if (cand_t.layer_index < p.layer_index and cand_t.instance_id in placed_polys
                        and item_zone_map[cand_t.instance_id] == item_zone_map[p.instance_id]):
                    anchor = tlist.pop(t_idx)
                    break
        target_zone = item_zone_map[p.instance_id]
        same_name = positions_by_name.setdefault(CAT_MAP[p.category_id][1], [])
        base_scale = p.scale
        # Retry on the largest surfaces first, including the kitchen counter.
        for zone in [target_zone, *fallback_zones]:
            drape_z = is_drape_zone(zone)
            if drape_z and strict_drape and p.category_id not in DRAPE_CATEGORIES:
                continue
            small_surface = zone > 0 and not drape_z and zone_areas[zone] < LARGE_ITEM_SURFACE_AREA
            surface_scale = 0.94 if drape_z else (0.90 if small_surface and prof["level_number"] >= 3 else 1.0)
            if small_surface and CAT_MAP[p.category_id][4] and zone_areas[zone] < LARGE_ITEM_SURFACE_AREA * surface_scale**2:
                continue
            p.scale = round(base_scale * surface_scale, 3)
            z_piles = pile_centers_by_zone[zone]
            pile_center = z_piles[item_pile_map[p.instance_id] % len(z_piles)]
            pos = _place_item(
                p, zone, pile_center, same_name, same_l, low_l, all_low, anchor,
                item_zone_map, placed_polys, placed_areas, placed_aabbs, covered_ratio, edge_gaps, rng,
                use_floor_targets=zone == 0 and room_id in FLOOR_TARGETS,
            )
            if pos is not None:
                item_zone_map[p.instance_id] = zone
                break
            anchor = None
        else:
            return None
        p.x, p.y = pos
        same_name.append(pos)
        my_poly = compute_item_poly(p.x, p.y, p.w * p.scale, p.h * p.scale, p.rotation_deg, p.item_id, p.scale)
        my_aabb = poly_aabb(my_poly)
        placed_polys[p.instance_id] = my_poly
        placed_areas[p.instance_id] = max(1.0, poly_area(my_poly))
        placed_aabbs[p.instance_id] = my_aabb
        covered_ratio[p.instance_id] = 0.0

        for lw in all_low:
            if not aabb_intersects(my_aabb, placed_aabbs[lw.instance_id]):
                continue
            ov = overlap_area(placed_polys[lw.instance_id], my_poly) / placed_areas[lw.instance_id]
            if ov > 0.02:
                covered_ratio[lw.instance_id] = covered_ratio.get(lw.instance_id, 0.0) + ov

        same_l.append(p)

    # Painter's Algorithm chuẩn 2.5D: trong cùng tầng xếp theo Y tăng dần (gần mắt vẽ đè xa mắt)
    for l in range(max_layers):
        by_layer[l].sort(key=lambda it: (it.y, it.x))
        for idx_l, it in enumerate(by_layer[l]):
            it.z_order = l * 1000 + 10 + idx_l

    # Auto-repair loop (nhắm trúng culprits kẹt hoặc peak_culprits gây tràn khay)
    max_z = max(p.z_order for p in raw_items)
    max_allowed_peak = min(4, prof["max_peak"])
    for _repair in range(48):
        if _repair in (4, 8):
            group_size = 5 if _repair == 4 else 2
            ordered = sorted(raw_items, key=lambda p: (-(p.target_wave_index // group_size), p.z_order))
            for max_z, p in enumerate(ordered, 1):
                p.z_order = max_z
        solvable, peak_tray, culprits, peak_culprits = solve_level(orders, raw_items, 5)
        if solvable and peak_tray <= max_allowed_peak:
            bb, _ = build_occlusion(raw_items)
            buried_ratio = sum(1 for v in bb.values() if len(v) > 0) / float(len(raw_items))
            di = compute_di(orders, raw_items, buried_ratio, peak_tray)
            return {
                "profile": prof,
                "room_id": room_id,
                "room_title": room_title,
                "seed": seed,
                "orders": orders,
                "placed": raw_items,
                "peak_tray": peak_tray,
                "burial_ratio": round(buried_ratio, 2),
                "difficulty_index": di,
            }
        target_culprits = culprits if culprits else peak_culprits
        promoted = False
        for cid in target_culprits[:2]:
            for p in raw_items:
                if p.instance_id == cid:
                    max_z += 15
                    p.z_order = max_z
                    p.layer_index = max_lidx
                    promoted = True
                    break
        if not promoted:
            bb, _ = build_occlusion(raw_items)
            buried_early = sorted([p for p in raw_items if len(bb[p.instance_id]) > 0], key=lambda x: x.target_wave_index)
            for p in buried_early[:2]:
                max_z += 15
                p.z_order = max_z
                p.layer_index = max_lidx
    return None


def generate_level(lv: int):
    global ACTIVE_FLOOR_POLY, ACTIVE_ZONES, ACTIVE_ZONE_WEIGHTS, ACTIVE_ZONE_IS_DRAPE
    prof = get_profile(lv)
    base_seed = ((MASTER_SEED * 1664525 + lv * 1013904223 + 374761393) & 0x7FFFFFFF)
    room_id, room_title, pref_cats = ROOMS[prof["room_index"] % len(ROOMS)]
    z_polys, z_weights, z_drapes = ROOM_ZONES[room_id]
    ACTIVE_ZONES = z_polys
    ACTIVE_ZONE_WEIGHTS = z_weights
    ACTIVE_ZONE_IS_DRAPE = z_drapes
    ACTIVE_FLOOR_POLY = z_polys[0]

    for attempt in range(10):
        seed = ((base_seed * 1664525 + attempt * 9973 + 17) & 0x7FFFFFFF)
        res = _generate_attempt(prof, room_id, room_title, pref_cats, seed)
        if res is not None:
            return res

    # Fallback nấc 1: giảm max_layers xuống 2
    safe_prof = dict(prof)
    safe_prof["max_layers"] = min(2, prof["max_layers"])
    safe_prof["choke_nodes"] = min(1, prof["choke_nodes"])
    for f_try in range(4):
        seed = ((base_seed * 1664525 + (77777 + f_try * 131)) & 0x7FFFFFFF)
        res = _generate_attempt(safe_prof, room_id, room_title, pref_cats, seed)
        if res is not None:
            return res

    # Fallback nấc 2 tuyệt đối: 1 lớp phẳng
    safe_prof["max_layers"] = 1
    safe_prof["choke_nodes"] = 0
    res = _generate_attempt(safe_prof, room_id, room_title, pref_cats, (base_seed + 99991) & 0x7FFFFFFF)
    if res is not None:
        return res
    raise RuntimeError(f"Failed to generate solvable level {lv}")


def _build_edge_gaps(poly, rng: random.Random) -> List[Tuple[float, float, float]]:
    gaps = []
    for i, (ex, ey) in enumerate(poly):
        sx, sy = poly[i - 1]
        length = math.hypot(ex - sx, ey - sy)
        offset = rng.uniform(265.0, 385.0)
        while offset < length - 250.0:
            t = offset / length
            gaps.append((sx + (ex - sx) * t, sy + (ey - sy) * t, rng.uniform(100.0, 130.0)))
            offset += rng.uniform(340.0, 530.0)
    return gaps


def _in_edge_gap(x: float, y: float, gaps: List[Tuple[float, float, float]]) -> bool:
    return any((x - gx)**2 + (y - gy)**2 < radius**2 for gx, gy, radius in gaps)


def _build_pile_centers_for_zone(zone_idx: int, total_items: int, rng: random.Random, room_id: str) -> List[Tuple[float, float]]:
    poly = ACTIVE_ZONES[zone_idx] if 0 <= zone_idx < len(ACTIVE_ZONES) else ACTIVE_FLOOR_POLY
    min_x = min(pt[0] for pt in poly)
    max_x = max(pt[0] for pt in poly)
    min_y = min(pt[1] for pt in poly)
    max_y = max(pt[1] for pt in poly)
    cx, cy = (min_x + max_x) * 0.5, (min_y + max_y) * 0.5
    out = []
    if zone_idx == 0 and room_id in FLOOR_TARGETS:
        for x, y in FLOOR_TARGETS[room_id]:
            px, py = x + rng.uniform(-42.0, 42.0), y + rng.uniform(-32.0, 32.0)
            out.append((px, py) if point_in_poly(px, py, poly) else (x, y))
        return out
    if zone_idx == 0 and len(poly) >= 6:
        count = 9 if total_items > 75 else 5
        for i in range(count):
            v_idx = i * len(poly) // count
            vx, vy = poly[v_idx]
            px = cx + (vx - cx) * 0.78 + rng.uniform(-28.0, 28.0)
            py = cy + (vy - cy) * 0.78 + rng.uniform(-24.0, 24.0)
            if not point_in_poly(px, py, poly):
                px = cx + (vx - cx) * 0.52
                py = cy + (vy - cy) * 0.52
            out.append((px, py))
        if point_in_poly(cx, cy, poly):
            out.append((cx, cy))
        return out
    if len(poly) == 4:
        len_01 = math.hypot(poly[1][0] - poly[0][0], poly[1][1] - poly[0][1])
        len_12 = math.hypot(poly[2][0] - poly[1][0], poly[2][1] - poly[1][1])
        if len_01 >= len_12:
            ea = ((poly[0][0] + poly[3][0]) * 0.5, (poly[0][1] + poly[3][1]) * 0.5)
            eb = ((poly[1][0] + poly[2][0]) * 0.5, (poly[1][1] + poly[2][1]) * 0.5)
        else:
            ea = ((poly[0][0] + poly[1][0]) * 0.5, (poly[0][1] + poly[1][1]) * 0.5)
            eb = ((poly[2][0] + poly[3][0]) * 0.5, (poly[2][1] + poly[3][1]) * 0.5)
        for t in (0.22, 0.50, 0.78):
            px = ea[0] + (eb[0] - ea[0]) * t
            py = ea[1] + (eb[1] - ea[1]) * t
            if point_in_poly(px, py, poly):
                out.append((px, py))
        if out:
            return out
    return [(cx, cy)]


def _has_name_spacing(x: float, y: float, same_name: List[Tuple[float, float]]) -> bool:
    return all((x - px)**2 + (y - py)**2 >= MIN_SAME_NAME_DISTANCE**2 for px, py in same_name)


def _place_item(
    p: Placed,
    target_zone: int,
    pile_center: Tuple[float, float],
    same_name: List[Tuple[float, float]],
    same_l: List[Placed],
    low_l: List[Placed],
    all_low: List[Placed],
    anchor: Optional[Placed],
    item_zone_map: Dict[int, int],
    placed_polys: Dict[int, List[Tuple[float, float]]],
    placed_areas: Dict[int, float],
    placed_aabbs: Dict[int, Tuple[float, float, float, float]],
    covered_ratio: Dict[int, float],
    edge_gaps: List[Tuple[float, float, float]],
    rng: random.Random,
    use_floor_targets: bool,
):
    pw, ph = p.w * p.scale, p.h * p.scale
    if anchor is not None:
        anchor_zone = item_zone_map.get(anchor.instance_id, 0)
        anchor_margin = 0.42 if anchor_zone == 0 else (0.0 if is_drape_zone(anchor_zone) else 0.10)
        tpoly = placed_polys[anchor.instance_id]
        tarea = max(1.0, placed_areas[anchor.instance_id])
        rad = (math.hypot(pw, ph) + math.hypot(anchor.w * anchor.scale, anchor.h * anchor.scale)) * 0.24
        best_choke = (anchor.x, anchor.y)
        best_choke_pen = 1e9
        for _ in range(24):
            ang = rng.uniform(0.0, math.tau)
            dist = rng.uniform(rad * 0.35, rad * 0.85)
            cx = round(anchor.x + math.cos(ang) * dist, 1)
            cy = round(anchor.y + math.sin(ang) * dist, 1)
            if not _has_name_spacing(cx, cy, same_name) or (anchor_zone == 0 and _in_edge_gap(cx, cy, edge_gaps)):
                continue
            if not is_item_in_zone(anchor_zone, cx, cy, pw, ph, p.rotation_deg, anchor_margin):
                continue
            cpoly = compute_item_poly(cx, cy, pw, ph, p.rotation_deg, p.item_id, p.scale)
            ratio = overlap_area(tpoly, cpoly) / tarea
            if ratio < 0.22 or ratio > 0.50 or ratio + covered_ratio.get(anchor.instance_id, 0.0) > MAX_TOTAL_COVER_RATIO:
                continue
            carea = max(1.0, poly_area(cpoly))
            caabb = poly_aabb(cpoly)
            pen = abs(ratio - 0.34) * 80.0
            for o in same_l:
                if not aabb_intersects(caabb, placed_aabbs[o.instance_id]):
                    continue
                ov_s = overlap_area(cpoly, placed_polys[o.instance_id])
                r_s = max(ov_s / carea, ov_s / placed_areas[o.instance_id])
                if r_s > SAME_LAYER_MAX_OVERLAP:
                    pen += (r_s - SAME_LAYER_MAX_OVERLAP) * 1200.0
            for lw in all_low:
                if lw is anchor or not aabb_intersects(caabb, placed_aabbs[lw.instance_id]):
                    continue
                added = overlap_area(placed_polys[lw.instance_id], cpoly) / placed_areas[lw.instance_id]
                if added > 0.01 and covered_ratio[lw.instance_id] + added > MAX_TOTAL_COVER_RATIO:
                    pen += 180.0
                    break
            if pen < best_choke_pen:
                best_choke_pen = pen
                best_choke = (cx, cy)
                if pen < 12.0:
                    return best_choke
        if best_choke_pen < 100.0:
            return best_choke

    zone_margin = 0.42 if target_zone == 0 else (0.0 if is_drape_zone(target_zone) else 0.10)
    best_pos = None
    best_pen = 1e9
    is_ground_layer = (len(low_l) == 0)
    min_dist = max(pw, ph) * (0.94 if is_ground_layer else 0.78)
    pile_rad = 205.0 if target_zone == 0 else 95.0
    stack_anchors = [lw for lw in low_l if item_zone_map.get(lw.instance_id, 0) == target_zone and covered_ratio.get(lw.instance_id, 0.0) < 0.36]

    for attempt in range(18):
        valid = False
        cx, cy = 0.0, 0.0
        if stack_anchors and attempt < 9:
            lw = stack_anchors[rng.randint(0, len(stack_anchors) - 1)]
            rad = (math.hypot(pw, ph) + math.hypot(lw.w * lw.scale, lw.h * lw.scale)) * 0.27
            ang = rng.uniform(0.0, math.tau)
            dist = rng.uniform(rad * 0.38, rad * 0.94)
            cx = lw.x + math.cos(ang) * dist
            cy = lw.y + math.sin(ang) * dist
            valid = is_item_in_zone(target_zone, cx, cy, pw, ph, p.rotation_deg, zone_margin)
        elif attempt < (10 if is_ground_layer else 14):
            ang2 = rng.uniform(0.0, math.tau)
            dist2 = rng.uniform(0.0, pile_rad)
            cx = pile_center[0] + math.cos(ang2) * dist2
            cy = pile_center[1] + math.sin(ang2) * dist2 * 0.82
            valid = is_item_in_zone(target_zone, cx, cy, pw, ph, p.rotation_deg, zone_margin)
        if not valid:
            cx, cy = sample_in_zone(target_zone, rng, pw, ph, p.rotation_deg, zone_margin)
        # Validate the coordinates that will actually be serialized.
        cx, cy = round(cx, 1), round(cy, 1)
        if not _has_name_spacing(cx, cy, same_name) or (target_zone == 0 and _in_edge_gap(cx, cy, edge_gaps)):
            continue

        cpoly = compute_item_poly(cx, cy, pw, ph, p.rotation_deg, p.item_id, p.scale)
        carea = max(1.0, poly_area(cpoly))
        caabb = poly_aabb(cpoly)
        pen = math.hypot(cx - pile_center[0], cy - pile_center[1]) * (0.24 if use_floor_targets else 0.055)

        for o in same_l:
            d = math.hypot(cx - o.x, cy - o.y)
            if d < min_dist:
                pen += (min_dist - d) * 2.5
            if aabb_intersects(caabb, placed_aabbs[o.instance_id]):
                ov_s = overlap_area(cpoly, placed_polys[o.instance_id])
                if ov_s > 0.0:
                    r_s = max(ov_s / carea, ov_s / placed_areas[o.instance_id])
                    if r_s > SAME_LAYER_MAX_OVERLAP:
                        pen += (r_s - SAME_LAYER_MAX_OVERLAP) * 1500.0 + 180.0
                    elif r_s > 0.06:
                        pen += r_s * 120.0

        if all_low:
            clean_stack = False
            for lw in all_low:
                if not aabb_intersects(caabb, placed_aabbs[lw.instance_id]):
                    continue
                ratio = overlap_area(placed_polys[lw.instance_id], cpoly) / placed_areas[lw.instance_id]
                if ratio <= 0.01:
                    continue
                total_cov = covered_ratio.get(lw.instance_id, 0.0) + ratio
                if total_cov > MAX_TOTAL_COVER_RATIO:
                    pen += (total_cov - MAX_TOTAL_COVER_RATIO) * 1100.0 + 180.0
                if ratio > OVERLAP_MAX:
                    pen += (ratio - OVERLAP_MAX) * 650.0
                elif ratio >= OVERLAP_MIN:
                    clean_stack = True
                elif ratio > 0.07:
                    pen += 75.0
            if clean_stack:
                pen -= 36.0

        if pen < best_pen:
            best_pen = pen
            best_pos = (cx, cy)
            if pen <= -25.0:
                break
    return best_pos


def compute_di(orders: List[Order], placed: List[Placed], burial_ratio: float, peak_tray: int) -> float:
    n_score = min(1.0, len(placed) / 280.0) * 100.0
    b_score = min(1.0, burial_ratio / 0.75) * 100.0
    present = {o.category_id for o in orders}
    pair_hits = sum(1 for cid in present for partner in CAT_MAP[cid][2] if partner in present)
    s_score = min(1.0, (pair_hits * 0.5) / 6.0) * 100.0
    p_score = min(1.0, peak_tray / 5.0) * 100.0
    return round(0.25 * n_score + 0.25 * b_score + 0.20 * s_score + 0.30 * p_score, 1)


def write_tres(level_dict: dict, out_path: str) -> None:
    prof = level_dict["profile"]
    orders: List[Order] = level_dict["orders"]
    placed: List[Placed] = level_dict["placed"]
    load_steps = 1 + 3 + len(orders) + len(placed)

    lines = [
        f'[gd_resource type="Resource" script_class="LevelData" load_steps={load_steps} format=3]',
        "",
        '[ext_resource type="Script" path="res://data/schemas/level_data.gd" id="1_level"]',
        '[ext_resource type="Script" path="res://data/schemas/basket_order_data.gd" id="2_order"]',
        '[ext_resource type="Script" path="res://data/schemas/placed_item_data.gd" id="3_placed"]',
        "",
    ]

    order_refs = []
    for i, o in enumerate(orders):
        oid = f"BasketOrderData_{i}"
        order_refs.append(f'SubResource("{oid}")')
        lines += [
            f'[sub_resource type="Resource" id="{oid}"]',
            'script = ExtResource("2_order")',
            f'category_id = &"{o.category_id}"',
            f'display_name = "{o.display_name}"',
            f"required_count = {o.required_count}",
            f"wave_index = {o.wave_index}",
            f'is_choke_order = {"true" if o.is_choke_order else "false"}',
            "",
        ]

    placed_refs = []
    for p in placed:
        pid = f"PlacedItemData_{p.instance_id}"
        placed_refs.append(f'SubResource("{pid}")')
        lines += [
            f'[sub_resource type="Resource" id="{pid}"]',
            'script = ExtResource("3_placed")',
            f"instance_id = {p.instance_id}",
            f'item_id = &"{p.item_id}"',
            f'category_id = &"{p.category_id}"',
            f"position = Vector2({p.x}, {p.y})",
            f"rotation_deg = {p.rotation_deg}",
            f"scale = Vector2({p.scale}, {p.scale})",
            f"layer_index = {p.layer_index}",
            f"z_order = {p.z_order}",
            f"target_wave_index = {p.target_wave_index}",
            "",
        ]

    lines += [
        "[resource]",
        'script = ExtResource("1_level")',
        f'level_number = {prof["level_number"]}',
        f'difficulty_tier = {prof["tier"]}',
        f'room_blueprint_id = &"{level_dict["room_id"]}"',
        f'room_title = "{level_dict["room_title"]}"',
        f'generation_seed = {level_dict["seed"]}',
        "base_tray_slots = 5",
        "max_tray_slots = 7",
        "initial_open_baskets = 2",
        "max_baskets = 3",
        f'tutorial_step_type = "{prof["tut"]}"',
        f'basket_queue = Array[ExtResource("2_order")]([{", ".join(order_refs)}])',
        f'placed_items = Array[ExtResource("3_placed")]([{", ".join(placed_refs)}])',
        "solver_verified = true",
        f'solver_peak_tray = {level_dict["peak_tray"]}',
        f'difficulty_index = {level_dict["difficulty_index"]}',
        f'burial_ratio = {level_dict["burial_ratio"]}',
        f'max_layer_depth = {prof["max_layers"]}',
        "",
    ]

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    print(f"{'Lv':>3} | {'Tier':<10} | {'Room':<15} | {'Items':>5} | {'Cats':>4} | {'Lay':>3} | {'Burial':>6} | {'Peak':>4} | {'DI':>5} | Status")
    print("-" * 82)
    for lv in range(1, 31):
        data = generate_level(lv)
        out_path = os.path.join(OUT_DIR, f"level_{lv:03d}.tres")
        write_tres(data, out_path)
        prof = data["profile"]
        print(
            f"{lv:>3} | {TIER_NAMES[prof['tier']]:<10} | {data['room_title']:<15} | "
            f"{len(data['placed']):>5} | {len(data['orders']):>4} | {prof['max_layers']:>3} | "
            f"{data['burial_ratio']*100:>5.1f}% | {data['peak_tray']:>4} | {data['difficulty_index']:>5.1f} | SOLVABLE"
        )


if __name__ == "__main__":
    main()
