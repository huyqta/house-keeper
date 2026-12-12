# HouseKeeper

Ứng dụng mobile (Android + iOS) giúp gia đình quản lý thu chi: chụp hóa đơn, nhập bằng giọng nói hoặc văn bản, để Gemini AI trích xuất thông tin và trả lời câu hỏi bằng tiếng Việt. Ảnh và tệp được lưu ở một kho duy nhất do gia đình chọn (Google Drive hoặc Cloudflare R2), mỗi tệp chỉ lưu một lần.

> Trạng thái: giai đoạn thiết kế. Chưa có mã nguồn.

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
