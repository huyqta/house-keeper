# HouseKeeper

Ứng dụng mobile (Android + iOS) giúp gia đình quản lý thu chi: chụp hóa đơn, nhập bằng giọng nói hoặc văn bản, để Gemini AI trích xuất thông tin và trả lời câu hỏi bằng tiếng Việt. Ảnh và tệp được lưu ở một kho duy nhất do gia đình chọn (Google Drive hoặc Cloudflare R2), mỗi tệp chỉ lưu một lần.

> Trạng thái: Giai đoạn 0 xong; đã có bản chạy ngoại tuyến (nhập thu/chi, Sổ ghi, Tổng quan, ngân sách), dữ liệu lưu trên máy, đăng nhập bằng tên đăng nhập + mật khẩu lưu trên máy (chưa có Google/Apple). Chụp hóa đơn để Gemini đọc: dán khóa Gemini của bạn (lấy miễn phí ở [aistudio.google.com/apikey](https://aistudio.google.com/apikey)) vào Thêm → Đọc hóa đơn bằng AI; khóa chỉ lưu trong máy (xem `docs/DECISIONS.md`).
>
> Tải bản thử nghiệm: [Releases → bản mới nhất](../../releases/latest). Trên Android, mở `https://github.com/huyqta/house-keeper/releases/latest/download/HouseKeeper.apk` ngay trên điện thoại để cài lần đầu; từ đó mỗi lần mở app sẽ tự báo khi có bản mới và cập nhật bằng một nút bấm (hoặc dùng [Obtainium](https://github.com/ImranR98/Obtainium)). `HouseKeeper-unsigned.ipa` cho iOS cần ký lại trước khi cài.

## Tài liệu

| File | Nội dung |
| --- | --- |
| [`docs/DESIGN.md`](docs/DESIGN.md) | Tài liệu thiết kế: tính năng, kiến trúc, công nghệ, lưu trữ, pipeline AI, Zalo, mô hình dữ liệu, bảo mật, lộ trình, rủi ro |
| [`docs/AI_GUIDE.md`](docs/AI_GUIDE.md) | Hướng dẫn cho AI coding agent: quy tắc bắt buộc, design system, màn hình, cấu trúc code, API, Gemini, kiểm thử, 16 nhiệm vụ có tiêu chí hoàn thành |
| [`docs/mockups/`](docs/mockups/) | Mã nguồn HTML của 8 màn hình mockup |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Nhật ký quyết định kỹ thuật |
| [`AGENTS.md`](AGENTS.md) / [`CLAUDE.md`](CLAUDE.md) | Chỉ dẫn tự động nạp cho Claude Code, Codex, Cursor… |

## Công nghệ dự kiến

Flutter · Riverpod · Drift (SQLite) · Supabase (Postgres + pgvector, Auth, Edge Functions) · Gemini API · Google Drive API / Cloudflare R2.

## Bắt đầu với AI coding agent

Mở repo bằng Claude Code (hoặc agent khác) và giao từng nhiệm vụ, ví dụ:

> Đọc `docs/AI_GUIDE.md`. Làm nhiệm vụ #1. Tuân thủ mục Quy tắc bắt buộc. Viết test cho từng tiêu chí hoàn thành, chạy toàn bộ test, ghi giả định mới vào `docs/DECISIONS.md`.

## Chạy dự án

Yêu cầu: Flutter 3.50.3, Deno 2, Supabase CLI 3, Docker.

```bash
# Backend cục bộ
supabase start                       # Postgres, Auth, Edge Functions tại 127.0.0.1:54321
supabase test db                     # pgTAP (RLS)
(cd supabase/functions && deno test --allow-env)

# App
cd apps/mobile
cp env/example.json env/dev.json     # điền anon key từ `supabase status`
flutter pub get
flutter test
flutter run --dart-define-from-file=env/dev.json
```

Cấu trúc:

| Thư mục | Nội dung |
| --- | --- |
| `apps/mobile/` | App Flutter (feature-first: `data` / `domain` / `presentation`) |
| `supabase/migrations/` | Lược đồ SQL, RLS, pgvector |
| `supabase/functions/` | Edge Functions (Deno/TypeScript) |
| `supabase/tests/` | Test pgTAP |
| `scripts/` | Script kiểm tra dùng trong CI |
