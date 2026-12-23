---
description: Quy tắc làm việc, ràng buộc thiết kế game và chuẩn kỹ thuật Godot 4.7 cho dự án Tidy Room.
---

# Tidy Room (Godot 4.7) — Project Rules

## 1. Quy Trình Làm Việc & Giao Tiếp
- **Giao tiếp bằng tiếng Việt**, ngắn gọn, có cấu trúc rõ ràng.
- **Đề xuất trước, sửa sau**: Khi có đề xuất kiến trúc, thiết kế, review code hoặc thay đổi hành vi gameplay, luôn trình bày phương án và **chờ người dùng xác nhận** trước khi chỉnh sửa mã nguồn.

## 2. Ràng Buộc Thiết Kế Game Bất Biến
- **Engine & Màn hình**: Godot 4.7 (GDScript), dọc `1080x1920`, hỗ trợ cảm ứng Mobile và chuột PC.
- **Giữ nguyên 100% cơ chế & UI của Tidy Room! gốc**:
  - Nhãn giỏ dùng thuần chữ + bộ đếm (ví dụ `Bottled Drink 2/5`).
  - 2 giỏ mở + 1 giỏ khóa (`Unlock`), mỗi giỏ mở có nút `Fill`.
  - 5 ô Khay chờ (Tray) mở + 2 ô khóa (`Unlock`).
  - Quy tắc che khuất 15% diện tích (`OCCLUSION_THRESHOLD = 0.15`), tự chuyển từ Tray/Overflow Box lên giỏ mới, `Play On` dùng Hộp Vàng (`Overflow Box`) + `Hold to see the room`.
  - Không tự ý thêm cơ chế ngoài bản gốc nếu người dùng không yêu cầu.
- **Độ khó Playliner (Playlinear Sawtooth)**: Lv 1–5 Onboarding FTUE; từ Lv 6 lặp chu kỳ 10 màn `N, N, N, H, R, N, N, H, R, SH`.
- **Monetization**: Tạm bỏ qua Ads — booster và tiếp tục chơi dùng Coins + lượt miễn phí giới hạn.
- **Endless Pre-Generation**: 30 màn Starter Pack đóng băng sẵn (`res://data/levels/level_001.tres` .. `level_030.tres`) + bộ đệm sinh nền `WorkerThreadPool` (`LOOKAHEAD = 10`, `user://level_cache/`). Mọi màn chơi phải được `LevelSolver` xác nhận **100% giải được**.

## 3. Đồng Bộ Tuyệt Đối Giữa GDScript Và Python Baker
`tools/bake_starter_levels.py` là bản phản chiếu offline của `core/content_catalog.gd`, `core/occlusion_graph.gd`, `core/room_generator.gd`, và `core/level_solver.gd`.
- Mọi thay đổi về vùng sàn (`SpawnZone`, đa giác riêng theo phòng như `cinema_lobby`), `room_bounds`, kích thước/tỷ lệ tính che khuất, điều kiện thua Tray, hoặc tham số sinh màn **bắt buộc cập nhật đồng bộ cả GDScript lẫn `tools/bake_starter_levels.py`**.
- Sau khi sửa các phần trên, luôn chạy lại quy trình bake và kiểm thử (xem skill `tidy-room-pipeline`).

## 4. Ràng Buộc Kỹ Thuật Godot 4.7
- **Giới hạn `CanvasItem.z_index` (±4096)**: Không gán trực tiếp `z_order` thô (có thể vượt 4096 ở nhiều lớp) vào `z_index`. Duy trì thứ tự vẽ bằng thứ tự node con hoặc rank nén, và sắp xếp hit-test tap theo `placed_data.z_order`.
- **Khớp điều kiện thua Solver và Runtime**: Khi Tray đầy (`tray_count >= tray_capacity`) là thua ngay tại runtime; Solver không được phép chấp nhận trạng thái peak bằng `tray_capacity`.
- **Khớp hình học che khuất (Occlusion)**: Runtime `OcclusionGraph` và Python baker phải dùng chung một nguồn kích thước polygon (không trộn lẫn kích thước logic `size_px` với tỷ lệ texture chưa đồng bộ).
- **Chống Double-Tap Mobile & Race Condition Animation**:
  - Bỏ qua sự kiện chuột giả lập từ cảm ứng (`InputEvent.DEVICE_ID_EMULATION`) khi đã xử lý `InputEventScreenTouch`.
  - Khóa chống kích hoạt kép khi nhiều vật đang bay về cùng một giỏ sắp hoàn thành, và tính cả animation đổi giỏ vào bộ đếm bận trước khi kiểm tra thua Tray đầy.
- **Editor Plugin (`addons/tidy_room_editor/`)**: Các script `core/` và `data/schemas/` được plugin gọi trực tiếp trong Editor phải khai báo `@tool`.
- **Cache Endless Versioning**: Khi đổi thuật toán sinh màn hoặc `SpawnZone`, cần gắn/tăng version cache để tránh nạp lại màn cũ trong `user://level_cache/`.
