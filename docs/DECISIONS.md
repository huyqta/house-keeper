# Nhật ký quyết định

Ghi mỗi quyết định kỹ thuật hoặc giả định mới theo mẫu dưới đây, mới nhất ở trên.

## Mẫu

```
## YYYY-MM-DD – Tiêu đề ngắn
- Bối cảnh: vì sao cần quyết định
- Quyết định: chọn gì
- Phương án đã cân nhắc: ...
- Hệ quả: ảnh hưởng tới phần nào
```

## 2026-12-12 – Nhiệm vụ #3: lược đồ, RLS, pgvector
- Bối cảnh: dựng 11 bảng trong DESIGN.md kèm RLS theo `household_id`.
- Quyết định:
  - Mọi bảng (kể cả bảng con `entry_assets`, `line_items`, `embeddings`, `entry_tags`) có cột `household_id`, `updated_at` (trigger tự cập nhật) và `deleted_at` (xóa mềm). Bảng con có khóa ngoại kép `(parent_id, household_id)` → không thể gắn dữ liệu sang hộ khác dù RLS cho phép ghi.
  - Policy dùng hàm `SECURITY DEFINER` trong schema `private` (không lộ qua API): `private.my_household_ids()` / `my_owned_household_ids()`, tránh đệ quy RLS trên `members` và chỉ chạy một lần mỗi câu lệnh.
  - Quyền: thành viên đọc/ghi dữ liệu hộ mình; xóa cứng chỉ Chủ hộ (thành viên xóa mềm bằng `deleted_at`); mời/xóa thành viên và đổi tên hộ chỉ Chủ hộ. Hộ được tạo qua RPC ở nhiệm vụ #4 nên chưa có policy INSERT cho `households`.
  - `households.storage_config` không cấp quyền SELECT cho client (quyền theo cột); `storage_provider` chỉ server đổi. `assets.status`/`provider_ref`, `embeddings`, `ai_usage` chỉ Edge Functions ghi.
  - Thu hồi `TRUNCATE`/`TRIGGER`/`REFERENCES` của `anon`/`authenticated` (TRUNCATE bỏ qua RLS), kể cả cho bảng tạo sau này.
  - Ràng buộc DB cho quy tắc bắt buộc: `amount >= 0` (dấu do `type`), `account_last4 ~ '^[0-9]{4}$'`, `UNIQUE(household_id, sha256)`, `entries.status` mặc định `pending_review`.
  - Thêm cột ngoài DESIGN: `categories.type` (chi/thu), `categories.position`, `assets.status` (`pending`/`ready` cho `/assets-complete`), `transactions.account_last4`, bảng `ai_usage` (AI_GUIDE "Kiểm soát chi phí"). Một tài khoản chỉ thuộc một hộ (unique index một phần trên `members.user_id`).
  - 13 danh mục mặc định tiếng Việt (Ăn uống, Đi chợ, Giáo dục, Đi lại, Điện, nước, internet, …, Lương, Thu nhập khác) được trigger tạo khi có hộ mới. Tên danh mục là dữ liệu người dùng sửa được, không phải chuỗi giao diện nên không nằm trong `.arb`.
  - `embeddings.embedding vector(768)` + index HNSW `vector_cosine_ops`; đổi chiều vector khi chốt `GEMINI_MODEL_EMBED` thì thêm migration mới.
  - Postgres 17 chưa có `uuidv7()`; mặc định `gen_random_uuid()`, app gửi UUID v7 tự sinh (nhiệm vụ #5).
- Phương án đã cân nhắc: policy gọi `exists(select … from members)` trực tiếp (đệ quy RLS, chậm hơn).
- Hệ quả: pgTAP `supabase/tests/database/rls_isolation.test.sql` (45 kiểm tra) chạy trong CI; đã thử nới một policy để xác nhận test bắt được lỗi.

## 2026-12-12 – Nhiệm vụ #2: theme, widget dùng chung, điều hướng
- Bối cảnh: dựng design system và khung điều hướng theo mockup.
- Quyết định:
  - Golden test dùng `matchesGoldenFile` có sẵn của `flutter_test` thay cho `golden_toolkit` (gói đã ngừng phát triển). `test/flutter_test_config.dart` nạp font thật từ FontManifest, làm cùng việc `loadAppFonts()` của golden_toolkit. Golden được sinh trên Linux; CI cũng chạy Ubuntu. Khi đổi UI có chủ đích: `flutter test --update-goldens`.
  - Font Be Vietnam Pro (OFL) nhúng trong `assets/fonts/` để chạy ngoại tuyến; chưa cần gói `google_fonts`.
  - Màu đi qua `ThemeExtension` `HkColors` (`context.hk`); `AppPalette` chỉ dùng trong theme. Thêm 3 token có trong mockup nhưng thiếu trong bảng AI_GUIDE: `outline` #E3E6E1 (viền thanh điều hướng), `onPrimaryMuted` #CDE7E1 (chữ trên thẻ tổng chi), `attentionBannerBorder` #F2D49A (viền banner chờ duyệt).
  - Icon dùng bộ Material Icons gần nhất với SVG trong mockup; chưa cần gói icon riêng.
  - `Money` là extension type bọc `int` (không cấp phát thêm, không nhận `double`). `MoneyFormat.parse` hiểu: nhóm nghìn bằng dấu chấm, `k`/`nghìn`/`ngàn`, `tr`/`triệu`/`củ`/`lít` (= 1 triệu), `xị` (= 100 nghìn), `trăm`, `tỷ`, `rưỡi`, đuôi số (`2tr5`, `1 triệu 2`) và số thập phân trước đơn vị (`1,5 triệu`). Dấu `.`/`,` theo sau đúng 3 chữ số luôn là dấu nhóm nghìn (`1.200k` = 1.200.000).
  - Kiểm tra tương phản bằng phép tính WCAG trên các cặp token (test `contrast_test.dart`), không dùng `textContrastGuideline` vì guideline này lấy mẫu pixel cả vùng icon nên báo sai.
  - Cỡ chữ hệ thống bị kẹp tối đa 1,3× trong `MaterialApp.builder`.
  - `riverpod_generator` + `build_runner` sẽ thêm khi có `AsyncNotifier` đầu tiên (nhiệm vụ #4/#5). `HkChatBubble`/`HkAnswerCard` làm cùng nhiệm vụ #12.
- Phương án đã cân nhắc: `alchemist` cho golden (thêm phụ thuộc ngoài danh sách, chưa cần).
- Hệ quả: golden đã đối chiếu thủ công với ảnh chụp mockup (Main, Ledger, Confirm) bằng Playwright.

## 2026-12-12 – Nhiệm vụ #1: khung monorepo và CI
- Bối cảnh: dựng repo trống thành monorepo chạy được.
- Quyết định:
  - Repo gốc chính là thư mục `housekeeper/` trong AI_GUIDE: `apps/mobile` (Flutter), `supabase/` (migrations, functions), `scripts/`.
  - Ghim Flutter 3.50.3 (stable, Dart 3.14) trong CI. Từ Flutter 3.47, Material tách thành gói `material_ui`; code import `package:material_ui/material_ui.dart` thay cho `package:flutter/material.dart` (đã deprecated).
  - Dart 3.14 dùng cú pháp constructor `new(...)` / `factory name()`; lint `unnecessary_type_name_in_constructor` của `very_good_analysis` bắt buộc cú pháp này.
  - Package/bundle id tạm thời `vn.housekeeper.housekeeper`; đổi trước khi phát hành (nhiệm vụ #16).
  - Supabase CLI 3.x sinh `supabase/config.jsonc` (không còn `config.toml`); giữ nguyên cấu hình mặc định, chưa bật chế độ "local stack" thử nghiệm.
  - Cấu hình app qua `--dart-define-from-file=env/dev.json` (chỉ `SUPABASE_URL`, `SUPABASE_ANON_KEY`); mẫu ở `apps/mobile/env/example.json`. Khởi tạo Supabase client để sang nhiệm vụ #4.
  - Bí mật server liệt kê trong `supabase/functions/.env.example`. Script `scripts/check_no_secrets.sh` chạy trong CI để chặn khóa bí mật lọt vào app (quy tắc 1).
  - File l10n sinh tự động (`app_localizations*.dart`) không commit; CI chạy `flutter gen-l10n`.
  - Edge Functions dùng chung dạng lỗi `{error:{code, message_vi}}` trong `_shared/errors.ts`.
- Phương án đã cân nhắc: Melos cho monorepo Dart (chưa cần vì chỉ có một gói Dart).
- Hệ quả: tiêu chí "`flutter run` trên Android/iOS" chưa kiểm được trong môi trường dựng (không có Android SDK/Xcode); CI build APK và IPA không ký trên nhánh `main` để kiểm chứng.

## 2026-12-12 – Lựa chọn nền tảng ban đầu
- Bối cảnh: cần app chạy cả Android và iOS, truy vấn tài chính cần SQL, cần tìm kiếm ngữ nghĩa.
- Quyết định: Flutter cho app; Supabase (Postgres + pgvector, Auth, Edge Functions) cho backend; Gemini API gọi qua backend.
- Phương án đã cân nhắc: React Native + Expo; Firebase; Cloudflare Workers + D1 + Vectorize (xem `docs/DESIGN.md`, mục Công nghệ đề xuất).
- Hệ quả: mọi khóa bí mật nằm ở Supabase; app chỉ giữ Supabase URL và anon key.
