---
name: tidy-room-pipeline
description: >-
  Runbook xử lý asset WebP (xóa watermark bằng PIL thuần, trim sprite), đồng bộ
  GDScript với Python baker, bake 30 màn Starter Pack và chạy bộ kiểm thử dự án
  Tidy Room (Godot 4.7). Kích hoạt khi tích hợp/cập nhật asset hoặc sau khi sửa
  room blueprints, occlusion, generator hoặc solver.
---

# Tidy Room Asset, Level Baking & Verification Pipeline

## 1. Xử Lý & Tích Hợp Asset WebP (Môi Trường Thuần PIL/Pillow)
Lưu ý: Môi trường VM có `Pillow` (`PIL`), **không** có `cv2`, `numpy` hay `scipy`. Viết script xử lý ảnh bằng Python + PIL thuần và lưu file trung gian vào thư mục `scratch/`.

1. **Ảnh nền phòng (`assets/sprites/rooms/<id>.webp`)**:
   - Kiểm tra watermark ngôi sao 4 cánh ở góc dưới phải (khoảng `x: 612–659, y: 1200–1247`).
   - Xóa watermark bằng nội suy biên Coons-patch (bilinear boundary fill) bằng PIL thuần.
   - Xuất ảnh cắt góc trước/sau vào `scratch/samples/` để kiểm tra trực quan sạch dấu vết trước khi chép vào `assets/sprites/rooms/`.
2. **Sprite vật phẩm (`assets/sprites/items/<id>.webp`)**:
   - Cắt bỏ viền trong suốt (alpha-trim bằng `getbbox()`).
   - Giữ nguyên tỷ lệ khung hình, giới hạn cạnh lớn nhất ở `256px`.
3. **Sprite UI (`assets/sprites/ui/<id>.webp`)**:
   - Chép vào `assets/sprites/ui/` và đối chiếu tên file với tham chiếu `res://` trong các scene UI.

## 2. Đồng Bộ & Bake 30 Màn Starter Pack
Thực hiện mỗi khi thay đổi `SpawnZone`, đa giác sàn từng phòng, kích thước occlusion, tham số `RoomGenerator`, hoặc luật `LevelSolver`:

1. **Kiểm tra đồng bộ 1-1** giữa:
   - `core/content_catalog.gd` ↔ `CATEGORIES` & đa giác sàn (`ACTIVE_FLOOR_POLY` / `cinema_lobby`) trong `tools/bake_starter_levels.py`.
   - `core/occlusion_graph.gd`, `core/room_generator.gd`, `core/level_solver.gd` ↔ bản mirror trong `tools/bake_starter_levels.py`.
2. **Chạy baker**:
   ```bash
   python3 /home/antigravity/tidy_room/tools/bake_starter_levels.py
   ```
   - Tiêu chí đạt: `30/30` màn `level_001.tres` .. `level_030.tres` đều báo `SOLVABLE` với peak tray hợp lệ.
   - Nếu có màn khó thất bại do diện tích sàn chật: kiểm tra `density_scale`, `MAX_REPAIR_PASSES`, `MAX_SEED_ATTEMPTS`, hoặc tinh chỉnh vùng sàn thay vì nới lỏng điều kiện giải được.

## 3. Kiểm Thử Tự Động & Kiểm Tra Trực Quan
1. **Chạy kiểm thử dự án**:
   ```bash
   python3 /home/antigravity/tidy_room/tools/verify_project.py
   ```
   - Tiêu chí đạt: `0 errors` cho cả 4 nhóm:
     1. Mọi tham chiếu `res://` tồn tại (bỏ qua chuỗi format chứa `%` như `%03d`).
     2. Quy ước GDScript 4.7 (không lẫn cú pháp Godot 3 như `export var`, `onready var`, `yield`, `tool` không có `@`; không trùng `class_name`).
     3. Toàn vẹn 30 file `.tres` (`load_steps`, Exact Conservation, `solver_verified`).
     4. Stress-test Endless Playliner Lv 31 → Lv 100 giải được 100%.
2. **Kiểm tra trực quan bố cục phòng** (khi đổi nền phòng hoặc `SpawnZone`):
   - Dựng ảnh ghép thử (composite preview) ít nhất 1 màn thường và 1 màn phòng có đa giác riêng (như `cinema_lobby`) vào `scratch/samples/` để đảm bảo vật phẩm không tràn ra ngoài vùng sàn.
3. **Lưu ý biên dịch GDScript**:
   - Nếu VM chưa cài binary `godot`, ghi chú rõ cho người dùng rằng kiểm thử Python chỉ xác minh dữ liệu/quy ước tĩnh; cần chạy `godot --headless --import` và `--check-only` trước khi phát hành.
