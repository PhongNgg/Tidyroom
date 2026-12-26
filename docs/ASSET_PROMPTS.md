# Tidy Room — Bộ Prompt Chuẩn Hóa Hình Ảnh & Animation (Asset Swap Guide)

> Toàn bộ gameplay, thuật toán Playliner, Solver và hệ thống Endless Pre-Gen đã hoàn chỉnh trên **Godot 4.7**.
> Đặt ảnh WebP vào `assets/sprites/items/` hoặc `assets/sprites/rooms/`. Giữ đúng tên ID trong catalog.

### Import cho mobile và cập nhật vùng chạm

- Với vật phẩm và nền phòng, chọn **VRAM Compressed**, tắt **High Quality** để xuất ETC2 cho Android và lưu file `.import` cùng ảnh. Giữ UI ở **Lossless**.
- Khi thêm, thay hoặc xóa ảnh vật phẩm, chạy các lệnh sau từ thư mục dự án và lưu `data/item_hit_masks.res` cùng thay đổi. Game dùng vùng chạm từ alpha của WebP gốc để tránh sai lệch ở viền khi nén.

```sh
godot --headless --import
godot --headless --script tools/bake_item_masks.gd
```

Chạy `godot --headless --script tools/bake_item_masks.gd -- --check` để đối chiếu vùng chạm với ảnh gốc mà không ghi file.

---

## 1. Master Style Token (Dán vào cuối mọi Prompt hình ảnh)
```text
Stylized 2.5D casual mobile puzzle game art, cozy hand-painted digital illustration, 45-degree oblique isometric top-down perspective, warm soft ambient lighting, crisp dark-brown subtle outlines, vibrant yet harmonious cozy color palette, distinct silhouettes readable at small mobile sizes, clean smooth shading, Circle Games / Dream Games casual puzzle aesthetic, no text, no watermark, no UI
```

---

## 2. Prompt 10 Nền Phòng Sạch (Room Backgrounds — Portrait 9:16)

1. **`study_desk` (Study Desk):**
   `An empty tidy sunlit home study corner seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, warm oak wooden floor, cream plaster walls with a bulletin board and large wooden study desk, completely empty surfaces ready for clutter, cozy morning light. [MASTER_STYLE_TOKEN]`
2. **`cozy_kitchen` (Cozy Kitchen):**
   `An empty tidy cozy home kitchen seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, warm checkered tile floor, pastel cream cabinets, wooden kitchen island counter in center, completely clear empty surfaces ready for props, warm daylight. [MASTER_STYLE_TOKEN]`
3. **`living_room` (Living Room):**
   `An empty tidy cozy living room corner seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, warm hardwood floor with a soft woven rug, plush sofa on upper-left wall, low wooden coffee table, completely empty floor and tabletop. [MASTER_STYLE_TOKEN]`
4. **`mini_cafe` (Coffee Bar):**
   `An empty tidy artisan coffee bar corner seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, warm walnut wood floor, brick accent wall, wooden espresso counter on right, empty floor and counter surfaces, warm cafe pendant glow. [MASTER_STYLE_TOKEN]`
5. **`bedroom_nook` (Cozy Bedroom):**
   `An empty tidy cozy bedroom corner seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, light wood flooring, soft dusty-rose walls, neatly made bed edge on upper-left, wooden bedside dresser, completely clear open floor. [MASTER_STYLE_TOKEN]`
6. **`art_studio` (Art Studio — Main Menu & Lv 6):**
   `An empty tidy sunlit home art studio room interior seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, honey-oak wooden floor, soft pastel lavender-pink walls, sunny window casting light beams, wooden easel left, wall pegboard, bookshelf right, small worktable bottom-left, sage armchair bottom-right, completely empty clear floor. [MASTER_STYLE_TOKEN]`
7. **`cinema_lobby` (Cinema Lobby — Lv 7):**
   `An empty tidy movie theater lobby corner seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, rich burgundy-purple patterned carpet floor, deep crimson theater walls with framed poster panels and glowing neon arrow sign, golden velvet rope stanchions, wooden concession counter on right, completely clear carpet floor. [MASTER_STYLE_TOKEN]`
8. **`bathroom_vanity` (Bathroom Vanity):**
   `An empty tidy pastel spa bathroom seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, mint ceramic tile floor, tiled walls, vanity counter and bathtub edge, completely empty clean floor and counter, bright airy lighting. [MASTER_STYLE_TOKEN]`
9. **`kids_playroom` (Kids Playroom):**
   `An empty tidy cheerful kids playroom seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, warm maple wood floor with colorful round play mat, low toy shelving along upper walls, completely empty clear floor, bright sunny mood. [MASTER_STYLE_TOKEN]`
10. **`retro_garage` (Retro Workshop):**
   `An empty tidy home craft workshop garage seen from a 45-degree oblique isometric top-down cutaway view, portrait 9:16, smooth slate-gray concrete floor, tool pegboard wall, sturdy timber workbench on right, completely empty floor and bench, warm overhead lamp lighting. [MASTER_STYLE_TOKEN]`

---

## 3. Prompt Template Bộ Vật Phẩm Tách Nền (40 Categories × 3 Variants = 120 Props)

```text
Single isolated 2.5D casual game prop of {ITEM_DESCRIPTION}, viewed from a strict 45-degree oblique top-down isometric angle matching a room floor, centered with generous padding on a pure solid flat white background (#FFFFFF), zero cast shadow on the white background, bold crisp silhouette readable at 96x96px mobile size, subtle warm top-left rim light, hand-painted casual puzzle game asset style, clean edges for alpha cutout, no text, no border.
```

**Danh sách 40 nhóm `{ITEM_DESCRIPTION}` khớp 1-1 với `ContentCatalog.gd`:**
- *Food & Drink (12):* `bottled_drink`, `sauce_bottle`, `onion_rings`, `burger`, `fries`, `popcorn`, `coffee_cup`, `ceramic_mug`, `milkshake`, `croissant`, `sandwich`, `pizza_box` (canopy).
- *Study & Art (8):* `notebook`, `textbook`, `comic_book`, `paint_brush`, `pencil`, `paint_jar`, `sketch_frame` (canopy), `scissors`.
- *Electronics & Cinema (6):* `laptop` (canopy), `clapperboard`, `cinema_glasses`, `eyeglasses`, `speaker`, `headphones`.
- *Toys & Bedroom (6):* `plush_toy`, `dino_toy`, `bowling_ball`, `pillow` (canopy), `tshirt` (canopy), `backpack` (canopy).
- *Bath & Workshop (8):* `shampoo_bottle`, `towel`, `rubber_duck`, `toothbrush`, `wrench`, `screwdriver`, `spray_can`, `toy_block`.

---

## 4. Prompt UI Kit & Animation Motion Specs

### UI Kit Prompt
```text
Casual mobile puzzle game UI kit spritesheet on pure solid flat white background (#FFFFFF), chunky glossy 3D-shaded tactile style, separated with wide margins: (1) open sky-blue rounded plastic storage bin front view with clean front label zone, (2) locked blue storage bin with silver padlock on lid, (3) horizontal cream-and-blue rounded 7-slot holding tray bar, (4) glowing golden overflow box icon, (5) glossy emerald-green pill CTA button, (6) glossy sky-blue pill button, (7) golden coin icon and glossy red heart icon. Crisp edges, zero text.
```

### Animation Motion Specs (Đã code sẵn trong Godot 4.7, dùng tham chiếu nếu xuất Spine/Lottie)
1. **Item Pickup Arc:** Squash `(1.14, 0.86)` `0.05s` → Quadratic Bézier arc `0.34s` (`TRANS_CUBIC`) scaling `1.22 → 0.42` + tilt `+12°`.
2. **Blocked Feedback:** Horizontal damped shake `±9px` (`0.21s`) + bold red `X` pop-in + blocker rim flash (`0.22s`).
3. **Basket Complete & Swap:** Scale punch `1.16` → snap close `0.05` → next bin elastic pop `1.0` (`TRANS_BACK`) + Auto-Transfer burst.
4. **Tray Warning:** Crimson breathing border pulse (`sin(TIME * 7.0)`) + `"One slot left!"` pill toast.
5. **Victory** — The HUD slides away as the camera pulls back. A golden sweep crosses the room, then `PERFECT` appears above the coin and reward amount. A tap after the reveal or a 1.35 s hold starts the circular wipe into the next room.
