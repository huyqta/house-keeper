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
