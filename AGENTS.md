# HouseKeeper – hướng dẫn cho AI coding agent

HouseKeeper là app quản lý tài chính gia đình (Flutter, Android + iOS) với backend Supabase và Gemini AI.

## Trước mỗi nhiệm vụ

1. Đọc `docs/AI_GUIDE.md` — đây là nguồn chỉ dẫn chính (quy tắc, design system, cấu trúc code, API, thứ tự nhiệm vụ).
2. Khi cần lý do thiết kế hoặc mô hình dữ liệu đầy đủ, đọc `docs/DESIGN.md`.
3. Khi làm giao diện, mở mockup tương ứng trong `docs/mockups/` (xem bảng bên dưới) và lấy đúng màu, cỡ chữ, khoảng cách.
4. Đọc `docs/DECISIONS.md` để biết các quyết định đã có.

Nếu `docs/AI_GUIDE.md` mâu thuẫn với `docs/DESIGN.md`, `docs/AI_GUIDE.md` thắng.

## Quy tắc không được vi phạm (tóm tắt — bản đầy đủ trong AI_GUIDE)

- Không có bí mật trong app (Gemini key, R2 key, Google refresh token chỉ ở server).
- Tiền là số nguyên VND (`int` / `NUMERIC(14,0)`), không dùng `double`.
- Một kho lưu trữ, mỗi tệp một lần: kiểm tra SHA-256 qua `/assets-check` trước khi tải lên.
- Kết quả AI luôn `pending_review` cho đến khi người dùng bấm Lưu.
- AI không tự tính toán số liệu; SQL tính, AI chỉ diễn đạt.
- Mọi bảng bật RLS theo `household_id`.
- Ngoại tuyến trước: ghi SQLite + outbox, đồng bộ sau.
- Tên model Gemini nằm trong biến môi trường server.
- Xóa EXIF/GPS trước khi tải ảnh; chỉ lưu 4 số cuối tài khoản.
- Không dùng Accessibility Service hay giải mã dữ liệu Zalo.
- Chữ hiển thị là tiếng Việt, đặt trong `lib/l10n/app_vi.arb`.

## Cách làm việc

- Làm theo bảng "Thứ tự triển khai" ở cuối `docs/AI_GUIDE.md`, mỗi lần một nhiệm vụ.
- Viết test cho từng tiêu chí hoàn thành, chạy toàn bộ test trước khi báo xong.
- Không thêm thư viện ngoài danh sách cho phép nếu chưa ghi lý do vào `docs/DECISIONS.md`.
- Ghi mọi giả định mới vào `docs/DECISIONS.md`.
- Commit theo Conventional Commits, ví dụ `feat(capture): ...`.

## Mockup ↔ màn hình

| Mockup | Màn hình | Route |
| --- | --- | --- |
| `docs/mockups/Main.dc.html` | Tổng quan | `/home` |
| `docs/mockups/Capture.dc.html` | Chụp hóa đơn | `/capture` |
| `docs/mockups/Confirm.dc.html` | Xác nhận kết quả AI | `/review` |
| `docs/mockups/Ledger.dc.html` | Sổ ghi | `/ledger` |
| `docs/mockups/Voice.dc.html` | Ghi bằng giọng nói | `/voice` |
| `docs/mockups/AskAI.dc.html` | Hỏi AI | `/ask` |
| `docs/mockups/ZaloImport.dc.html` | Nhập từ Zalo | `/import/zalo` |
| `docs/mockups/Storage.dc.html` | Chọn kho lưu trữ | `/onboarding`, `/settings/storage` |

Các file mockup là HTML tham khảo (khung 390×844), dùng để đọc style; chúng không chạy độc lập trong trình duyệt.
