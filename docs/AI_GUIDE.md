# HouseKeeper – Hướng dẫn thiết kế và kiến trúc cho AI code

12/12/2026 · Quản Trọng Anh Huy

## Cách dùng tài liệu này

Tài liệu này là bản chỉ dẫn cho trợ lý AI lập trình (Claude Code, Cursor, Copilot…) khi xây dựng HouseKeeper. Hãy đưa nguyên văn tài liệu (xuất Markdown) vào ngữ cảnh của AI, kèm hai tài liệu liên quan:

| Tài liệu | Vai trò |
| --- | --- |
| [HouseKeeper – Tài liệu thiết kế ứng dụng](https://claude.ai/artifact/2HmfmkjwMBLkf2YxNtk8jD) | Vì sao: tính năng, lựa chọn công nghệ, mô hình dữ liệu đầy đủ, rủi ro |
| [HouseKeeper – Mockup ứng dụng](https://claude.ai/artifact/KHhzYYsCERc78yfzAMX3D4) | Trông như thế nào: 8 màn hình, có thể bấm thử luồng |
| Tài liệu này | Làm thế nào: quy tắc, cấu trúc code, hợp đồng API, thứ tự làm, tiêu chí xong |

**Hướng dẫn cho AI đọc tài liệu:**

- Làm theo thứ tự ở phần "Thứ tự triển khai"; mỗi lần chỉ làm một nhiệm vụ, chạy test, rồi mới sang nhiệm vụ tiếp.
- Khi tài liệu này mâu thuẫn với tài liệu thiết kế, tài liệu này thắng. Khi thiếu thông tin, chọn phương án đơn giản nhất phù hợp "Quy tắc bắt buộc", ghi giả định vào `docs/DECISIONS.md`.
- Không tự thêm thư viện ngoài danh sách nếu chưa ghi lý do vào `docs/DECISIONS.md`.
- Toàn bộ chữ hiển thị cho người dùng là tiếng Việt, đặt trong file l10n (`lib/l10n/app_vi.arb`), không viết cứng trong widget.
- Lưu file này vào repo tại `docs/AI_GUIDE.md` và nhắc AI đọc lại trước mỗi nhiệm vụ (ví dụ qua `CLAUDE.md` hoặc `.cursorrules`).

## Quy tắc bắt buộc

Mười quy tắc dưới đây không được vi phạm trong bất kỳ nhiệm vụ nào; code review và test phải kiểm tra chúng.

1. **Không có bí mật trong app.** Gemini API key, R2 access key, refresh token Google đều chỉ nằm ở Supabase (Vault / biến môi trường của Edge Functions). App chỉ giữ Supabase URL, anon key và JWT phiên người dùng.
2. **Tiền là số nguyên VND.** Dart: `int`; Postgres: `NUMERIC(14,0)` hoặc `BIGINT`. Không dùng `double` cho tiền ở bất kỳ đâu. Hiển thị bằng `NumberFormat.decimalPattern('vi')` + " ₫".
3. **Một kho, mỗi tệp một lần.** Mọi tệp đi qua `POST /assets/check` bằng SHA-256 trước khi tải lên; bảng `assets` có `UNIQUE(household_id, sha256)`. Không tải ảnh thu nhỏ lên kho.
4. **AI đề xuất, người dùng quyết định.** Kết quả Gemini luôn tạo bản ghi `status = pending_review`; chỉ chuyển `confirmed` khi người dùng bấm Lưu.
5. **AI không làm phép tính.** Tổng, trung bình, so sánh do SQL tính; Gemini chỉ chọn công cụ và diễn đạt kết quả.
6. **Mọi truy vấn lọc theo `household_id`.** Bật Row Level Security trên mọi bảng; Edge Functions dùng JWT người dùng, chỉ dùng service role cho tác vụ nền có kiểm tra quyền rõ ràng.
7. **Ngoại tuyến trước.** Thao tác ghi vào SQLite cục bộ và hàng đợi `outbox` trước, đồng bộ sau; UI không chờ mạng để hiển thị bản ghi vừa tạo.
8. **Tên model Gemini nằm trong cấu hình server** (`GEMINI_MODEL_EXTRACT`, `GEMINI_MODEL_LITE`, `GEMINI_MODEL_EMBED`), không viết cứng trong code.
9. **Riêng tư ảnh.** Xóa metadata EXIF/GPS trước khi tải lên; chỉ lưu 4 số cuối tài khoản ngân hàng.
10. **Không đọc dữ liệu Zalo trái phép.** Không dùng Accessibility Service, không giải mã backup hay API nội bộ của Zalo; chỉ nhận dữ liệu người dùng chủ động chia sẻ hoặc chọn.

## Design system

Giao diện sáng, ấm, một màu chính xanh lục đậm; màu vàng hổ phách chỉ dùng cho "cần chú ý" (trường AI chưa chắc, bản ghi chờ duyệt). Mọi giá trị dưới đây lấy đúng từ mockup; đặt chúng trong `lib/core/theme/` và không dùng mã màu trực tiếp trong widget.

**Màu (`AppColors`):**

| Token | Hex | Dùng cho |
| --- | --- | --- |
| `primary` | #0F6B5C | Nút chính, tab đang chọn, thanh tiến độ, thẻ tổng chi |
| `primaryDark` | #0A4F44 | Chữ trên nền `primarySoft`, trạng thái nhấn |
| `primarySoft` | #E3F1EE | Nhãn "AI đã đọc xong", hộp gợi ý, nền icon danh mục |
| `attention` | #F2B544 | Số đếm chờ duyệt, thanh ngân sách, khung camera |
| `attentionSoft` | #FFF4DB | Nền trường AI chưa chắc, banner chờ duyệt |
| `attentionBorder` | #E9B44C | Viền trường AI chưa chắc |
| `attentionText` | #8A5A00 | Chữ cảnh báo trên nền trắng/vàng nhạt |
| `income` | #1E6B30 | Số tiền thu (+) |
| `background` | #F6F7F4 | Nền màn hình |
| `surface` | #FFFFFF | Thẻ, thanh điều hướng, ô nhập |
| `textPrimary` | #1B1F1D | Chữ chính, số tiền chi |
| `textSecondary` | #5B635F | Chữ phụ, nhãn, tab chưa chọn |
| `border` | #DDE1DB | Viền ô nhập, chip |
| `divider` | #EEF0EC | Đường kẻ giữa dòng, nền thanh tiến độ |
| `cameraBg` | #111413 | Nền màn camera |

Màu nền icon danh mục (nền / chữ): Ăn uống #E3F1EE / #0A4F44, Giáo dục #DCE0F5 / #2E3A7A, Đi lại #F1E4F3 / #6B2E73, Thu nhập #E1F3E4 / #1E6B30, Tiện ích #FFF4DB / #8A5A00. Chế độ tối: ngoài phạm vi MVP, nhưng mọi màu phải đi qua `ColorScheme`/`ThemeExtension` để thêm sau dễ dàng.

**Chữ:** font Be Vietnam Pro (gói `google_fonts` hoặc nhúng file vào assets để chạy ngoại tuyến).

| Style | Cỡ / đậm | Dùng cho |
| --- | --- | --- |
| `display` | 32 / 700, letterSpacing −0.5 | Số tiền lớn trên thẻ tổng chi |
| `title` | 24 / 700 | Tiêu đề màn hình |
| `heading` | 16 / 600 | Tiêu đề thẻ |
| `body` | 14–15 / 400–500 | Nội dung, ô nhập |
| `rowTitle` | 14 / 600 | Tên bản ghi trong danh sách |
| `caption` | 12–13 / 400–500 | Nhãn, dòng phụ |
| `tabLabel` | 11 / 500 | Nhãn thanh điều hướng |

**Khoảng cách và bo góc:** thang 4 – 8 – 12 – 16 – 20 – 24. Lề màn hình 16–20, khoảng giữa thẻ 12–16. Bo góc: ô nhập 10, thẻ 14–16, thẻ tổng chi 20, chip 16, nút chính 14, bottom sheet 24 (góc trên). Vùng chạm tối thiểu 44×44; nút chính cao 52.

**Thành phần dùng chung (`lib/core/widgets/`):**

| Widget | Mô tả | Có trong mockup |
| --- | --- | --- |
| `HkBottomNav` | 4 tab + nút Chụp tròn 60 px nổi lên giữa, cao 84 | 1, 4, 6 |
| `HkPrimaryButton` / `HkSecondaryButton` | Cao 52, bo 14; bản phụ viền `border` | 3, 5, 7, 8 |
| `HkMoneyText` | Nhận `int` VND, tự định dạng, màu theo loại thu/chi | Mọi màn |
| `HkEntryTile` | Icon danh mục 40×40 bo 12, tên, dòng phụ (danh mục · người · nguồn), số tiền | 4 |
| `HkAiField` | Ô nhập có nhãn; khi `confidence < 0.8` nền `attentionSoft`, viền `attentionBorder`, nhãn phải "AI chưa chắc chắn" | 3 |
| `HkFilterChip` | Chip lọc; biến thể "cần chú ý" nền vàng | 4 |
| `HkBudgetBar` | Thanh tiến độ cao 6–8, bo tròn | 1 |
| `HkPendingBanner` | Banner vàng: số bản ghi chờ duyệt, bấm để mở hàng duyệt | 1 |
| `HkChatBubble` / `HkAnswerCard` | Bong bóng hỏi và thẻ trả lời có biểu đồ mini + chip nguồn | 6 |

**Khả năng truy cập:** độ tương phản chữ ≥ 4,5:1 (các cặp màu trên đã đạt); nút chỉ có icon phải có `Semantics(label:)` tiếng Việt; hỗ trợ cỡ chữ hệ thống đến 1,3× mà không vỡ bố cục.

## Màn hình và điều hướng

Dùng `go_router` với `StatefulShellRoute` cho 4 tab; Chụp, Xác nhận, Giọng nói mở toàn màn hình phía trên shell. Số trong cột Mockup là số artboard trên canvas.

| Route | Màn hình | Mockup | Hành vi chính |
| --- | --- | --- | --- |
| `/onboarding` | Đăng nhập → tạo/tham gia hộ → chọn kho | 8 (bước 3) | Chỉ Chủ hộ thấy bước chọn kho; thành viên tham gia bằng mã mời 6 ký tự |
| `/home` | Tổng quan | 1 | Tổng chi tháng vs ngân sách, banner chờ duyệt, top danh mục, hóa đơn sắp đến hạn |
| `/ledger` | Sổ ghi | 4 | Danh sách theo ngày, đổi tháng, chip lọc (Tất cả / Chi / Thu / Chờ duyệt / Từ Zalo), tìm kiếm |
| `/ledger/:entryId` | Chi tiết bản ghi | (dùng bố cục 3) | Xem ảnh gốc phóng to, sửa, xóa |
| `/capture` | Chụp | 2 | Chế độ: Hóa đơn / Chuyển khoản / Đoạn chat / Ảnh gia đình; chụp liên tiếp thành lô; tự cắt hóa đơn bằng document scanner |
| `/review?batch=:id` | Xác nhận kết quả AI | 3 | Duyệt lần lượt từng bản ghi trong lô ("1 / 3"); Lưu và tiếp / Bỏ qua |
| `/voice` | Ghi bằng giọng nói | 5 | Bottom sheet; chữ hiện theo thời gian thực; xem trước các bản ghi AI tách được |
| `/ask` | Hỏi AI | 6 | Chat; gợi ý câu hỏi; câu trả lời có biểu đồ mini và chip nguồn mở bản ghi gốc |
| `/more` | Thêm | – | Menu: Album gia đình, Nhập từ Zalo, Danh mục & ngân sách, Thành viên, Kho lưu trữ, Xuất dữ liệu |
| `/import/zalo` | Nhập từ Zalo | 7 | Chọn album + khoảng thời gian, quét nền, thống kê phân loại, lưới ảnh chờ duyệt, duyệt hàng loạt |
| `/settings/storage` | Kho lưu trữ | 8 | Xem kho đang dùng, dung lượng, đổi kho (tác vụ di chuyển) |

**Luồng chia sẻ từ Zalo và app khác:** khi app nhận ảnh/văn bản qua share sheet, mở thẳng `/review?batch=:id` sau khi đưa vào hàng đợi phân tích. iOS cần Share Extension và App Group để chuyển tệp sang app chính; Android dùng intent-filter `ACTION_SEND` / `ACTION_SEND_MULTIPLE` cho `image/*` và `text/plain`.

**Trạng thái phải vẽ cho mọi màn:** đang tải (skeleton), rỗng (câu hướng dẫn + nút hành động), lỗi (thông điệp tiếng Việt + Thử lại), ngoại tuyến (dải báo nhỏ, dữ liệu cục bộ vẫn hiển thị).

## Kiến trúc app Flutter

Tổ chức theo tính năng (feature-first), mỗi tính năng có ba tầng: `data` (nguồn dữ liệu, DTO), `domain` (model thuần Dart, repository interface), `presentation` (widget, Riverpod provider). UI không bao giờ gọi Supabase hay SQLite trực tiếp.

```text
housekeeper/
├─ apps/mobile/                 # Flutter app
│  ├─ lib/
│  │  ├─ main.dart
│  │  ├─ app/                   # router.dart, app.dart, bootstrap (env, Supabase.init)
│  │  ├─ core/
│  │  │  ├─ theme/              # AppColors, AppTextStyles, AppTheme
│  │  │  ├─ widgets/            # HkBottomNav, HkAiField, HkMoneyText…
│  │  │  ├─ db/                 # Drift database, bảng cục bộ, outbox
│  │  │  ├─ sync/               # SyncEngine: đẩy outbox, kéo thay đổi
│  │  │  ├─ api/                # ApiClient gọi Edge Functions (JWT tự gắn)
│  │  │  └─ utils/              # money.dart, date_vi.dart, hash.dart, image_prep.dart
│  │  ├─ features/
│  │  │  ├─ auth/  onboarding/  household/
│  │  │  ├─ capture/            # camera, scanner, hàng đợi tải lên
│  │  │  ├─ review/             # thẻ xác nhận, duyệt hàng loạt
│  │  │  ├─ ledger/  dashboard/  voice/  ask/
│  │  │  ├─ zalo_import/  share_intake/
│  │  │  └─ settings/           # storage, categories, members, export
│  │  └─ l10n/app_vi.arb
│  ├─ ios/ShareExtension/
│  └─ test/  integration_test/
├─ supabase/
│  ├─ migrations/                # SQL: bảng, RLS, index, pgvector
│  ├─ functions/                 # Edge Functions (Deno/TypeScript)
│  │  ├─ _shared/                # auth.ts, storage/ (provider), gemini/, db.ts
│  │  ├─ assets-check/  assets-upload-url/  assets-complete/  assets-read-url/
│  │  ├─ extract/  parse-text/  ask/  classify-batch/  sync/
│  │  └─ storage-connect/  storage-migrate/
│  └─ seed.sql
├─ fixtures/receipts/            # ảnh mẫu + JSON kết quả mong đợi
└─ docs/  AI_GUIDE.md  DESIGN.md  DECISIONS.md
```

**Thư viện được phép:** `flutter_riverpod` + `riverpod_generator`, `go_router`, `supabase_flutter`, `drift` + `sqlite3_flutter_libs`, `freezed` + `json_serializable`, `camera`, `image_picker`, `google_mlkit_document_scanner`, `image` (nén, bỏ EXIF), `crypto` (SHA-256), `speech_to_text`, `record` (ghi âm chế độ chính xác cao), `receive_sharing_intent`, `photo_manager` (quét album Zalo), `google_sign_in`, `sign_in_with_apple`, `flutter_secure_storage`, `local_auth`, `intl`, `google_fonts`, `workmanager` (đồng bộ nền Android).

**State:** mỗi màn có một `AsyncNotifier`; repository trả `Stream` từ Drift để UI tự cập nhật khi đồng bộ xong. Không dùng `setState` cho dữ liệu nghiệp vụ.

**Ngoại tuyến và đồng bộ:**

1. Mọi thao tác ghi tạo bản ghi cục bộ với UUID v7 sinh trên máy và một dòng trong bảng `outbox(id, op, entity, payload, attempts, next_try_at)`.
2. `SyncEngine` chạy khi có mạng, khi app mở và định kỳ: xử lý outbox theo thứ tự, lùi thời gian theo cấp số nhân khi lỗi (tối đa 6 lần).
3. Tải ảnh là một mục outbox riêng (`asset_upload`), giữ tệp trong thư mục app cho đến khi server xác nhận.
4. Kéo thay đổi: `GET /sync?since=<updated_at>`; xung đột giải quyết bằng "bản ghi có `updated_at` mới hơn thắng" (đủ cho quy mô gia đình).
5. Câu hỏi AI và phân tích ảnh cần mạng; khi ngoại tuyến, ảnh vẫn được xếp hàng và phân tích khi có mạng.

**Chuẩn bị ảnh (`image_prep.dart`):** xoay theo EXIF → bỏ EXIF → cạnh dài tối đa 2048 px → JPEG chất lượng 85 → SHA-256 trên byte kết quả → pHash 64-bit. Chạy trong `Isolate` để không giật UI.

## Kiến trúc backend

Supabase cung cấp Postgres (kèm pgvector), Auth và Edge Functions viết bằng TypeScript trên Deno. CRUD đơn giản (danh mục, ngân sách, sửa bản ghi) đi thẳng qua PostgREST có RLS; mọi việc cần bí mật hoặc AI đi qua Edge Functions. Mô hình dữ liệu đầy đủ nằm trong Tài liệu thiết kế, mục "Mô hình dữ liệu"; thêm cột `updated_at` và `deleted_at` (xóa mềm) cho mọi bảng để đồng bộ.

**Edge Functions (mọi request cần header `Authorization: Bearer <JWT>`):**

| Endpoint | Vào | Ra | Ghi chú |
| --- | --- | --- | --- |
| `POST /assets-check` | `{sha256, phash}` | `{exists, assetId?, nearDuplicates:[entryId]}` | pHash khoảng cách Hamming ≤ 6 coi là gần trùng |
| `POST /assets-upload-url` | `{sha256, mime, bytes}` | `{assetId, method, url, headers, expiresAt}` | R2: presigned PUT 10 phút. Drive: URL resumable upload session do server tạo bằng token Chủ hộ |
| `POST /assets-complete` | `{assetId}` | `{asset}` | Server kiểm tra tệp tồn tại và kích thước rồi đánh dấu `ready` |
| `GET /assets-read-url?id=` | – | `{url, expiresAt}` | URL xem ảnh có thời hạn |
| `POST /extract` | `{assetIds[], kindHint, entryId?}` | `{entryId, status:'pending_review', result}` | Gọi Gemini, ghi `entries` + `transactions` + `ai_raw` |
| `POST /parse-text` | `{text, audioAssetId?, locale:'vi'}` | `{intent:'record'\|'question', drafts[]}` | Văn bản hoặc giọng nói → bản nháp bản ghi |
| `POST /ask` | `{question, conversationId?}` | `{answer, table?, sources:[entryId]}` | Function calling với các công cụ hỏi đáp |
| `POST /classify-batch` | `{items:[{sha256, thumbBase64}]}` | `{results:[{sha256, kind, keep}]}` | Dùng cho nhập Zalo; ảnh nhỏ 512 px, tối đa 20 ảnh/lần |
| `GET /sync?since=` | – | `{changes:{table:[rows]}, now}` | Chỉ dữ liệu của hộ người gọi |
| `POST /storage-connect` | `{provider, config}` | `{ok}` | Chỉ Chủ hộ; Drive: đổi auth code lấy refresh token; R2: kiểm tra quyền ghi bucket |
| `POST /storage-migrate` | `{toProvider}` | `{jobId}` | Tác vụ nền: sao chép → so SHA-256 → chuyển cờ → xóa kho cũ |

Lỗi trả về cùng một dạng: `{error: {code, message_vi}}` với mã HTTP phù hợp; app hiển thị `message_vi`.

**Giao diện kho lưu trữ** (`supabase/functions/_shared/storage/`), hai bản cài đặt `R2Provider` (dùng thư viện S3 tương thích) và `GDriveProvider` (Drive API v3, scope `drive.file`):

```ts
export interface StorageProvider {
  createUploadTarget(a: { householdId: string; sha256: string; mime: string; bytes: number }):
    Promise<{ method: 'PUT' | 'POST'; url: string; headers: Record<string, string>; providerRef: string; expiresAt: string }>;
  verify(providerRef: string, expectedBytes: number): Promise<boolean>;
  signedReadUrl(providerRef: string, ttlSeconds: number): Promise<string>;
  remove(providerRef: string): Promise<void>;
}

export function providerFor(household: Household): StorageProvider; // đọc households.storage_provider
```

Khóa R2: `hh/<household_id>/<sha256>.jpg`. Drive: thư mục `HouseKeeper/<yyyy>/<mm>/`, tên tệp `<sha256>.jpg`, `providerRef` = `fileId`.

## Tích hợp Gemini

Dùng SDK chính thức của Google cho JavaScript/TypeScript (`@google/genai`) trong Edge Functions, gọi `generateContent` với `responseMimeType: "application/json"` và `responseSchema` để kết quả luôn parse được. Kiểm tra lại kết quả bằng Zod trước khi ghi DB; nếu sai schema, thử lại 1 lần rồi trả lỗi `AI_BAD_OUTPUT`.

**Schema trích xuất (rút gọn, dùng cho `/extract`):**

```json
{
  "type": "object",
  "required": ["doc_type", "fields", "full_text"],
  "properties": {
    "doc_type": {"type": "string", "enum": ["retail_receipt", "utility_bill", "bank_transfer", "chat_screenshot", "family_photo", "other"]},
    "fields": {
      "type": "object",
      "properties": {
        "merchant":       {"$ref": "#/$defs/str"},
        "date":           {"$ref": "#/$defs/str", "description": "YYYY-MM-DD"},
        "total_vnd":      {"$ref": "#/$defs/int"},
        "payment_method": {"$ref": "#/$defs/str", "description": "cash|card|bank_transfer|ewallet|unknown"},
        "category":       {"$ref": "#/$defs/str", "description": "một tên trong danh sách danh mục được cung cấp"},
        "billing_period": {"$ref": "#/$defs/str"},
        "account_last4":  {"$ref": "#/$defs/str"}
      }
    },
    "line_items": {"type": "array", "items": {"type": "object", "properties": {
      "name": {"type": "string"}, "qty": {"type": "number"}, "unit_price_vnd": {"type": "integer"}, "total_vnd": {"type": "integer"}}}},
    "chat_records": {"type": "array", "description": "chỉ khi doc_type = chat_screenshot", "items": {"type": "object", "properties": {
      "sender": {"type": "string"}, "time": {"type": "string"}, "amount_vnd": {"type": "integer"}, "note": {"type": "string"}}}},
    "photo": {"type": "object", "properties": {"caption": {"type": "string"}, "event": {"type": "string"}}},
    "full_text": {"type": "string"}
  },
  "$defs": {
    "str": {"type": "object", "properties": {"value": {"type": "string"}, "confidence": {"type": "number"}}},
    "int": {"type": "object", "properties": {"value": {"type": "integer"}, "confidence": {"type": "number"}}}
  }
}
```

Nếu model hiện tại không hỗ trợ `$ref` trong `responseSchema`, hãy triển khai inline hai kiểu `str`/`int` cho từng trường.

**Prompt hệ thống cho `/extract` phải nêu:**

- Ảnh là chứng từ tại Việt Nam; số dùng dấu chấm phân cách hàng nghìn (1.286.000 = một triệu hai trăm tám mươi sáu nghìn); "k" = nghìn, "tr"/"triệu" = 1.000.000, "lít" = 1.000.000 (tiếng lóng), "xị" = 100.000 đơn vị khi nói "5 xị".
- Trả về tiền là số nguyên VND; không đoán khi không đọc được, để trống và đặt `confidence` thấp.
- Danh mục chỉ chọn trong danh sách được truyền vào (kèm trong prompt người dùng).
- Số tài khoản chỉ trả 4 số cuối; không mô tả hay nhận diện khuôn mặt người.
- Ngày hiện tại và múi giờ `Asia/Ho_Chi_Minh` (truyền vào) để hiểu "hôm qua", "thứ Hai tuần trước".

**Kiểm tra sau khi nhận kết quả (server):** tổng `line_items` lệch tổng tiền > 1% → hạ `confidence` của `total_vnd` xuống 0,5; ngày ở tương lai hoặc trước 2015 → hạ xuống 0,4. Ngưỡng tô vàng trên UI là 0,8.

**Công cụ cho `/ask` (function declarations):** `sum_transactions`, `list_transactions`, `search_documents`, `compare_periods`, `get_budget_status`, tham số như trong Tài liệu thiết kế. Quy tắc: server tự thêm `household_id` từ JWT, bỏ qua nếu model gửi; tối đa 4 vòng gọi công cụ mỗi câu hỏi; câu trả lời cuối phải dẫn `entryId` nguồn để app hiện chip.

**Embedding:** sau khi bản ghi được xác nhận, tạo embedding cho `title + merchant + full_text` (cắt đoạn \~1.000 ký tự), lưu vào `embeddings`, index HNSW của pgvector.

**Kiểm soát chi phí:** ảnh gửi lên Gemini đã nén 2048 px; nhập Zalo dùng model Lite để phân loại trước với ảnh 512 px; hạn mức mặc định 200 lần gọi AI mỗi hộ mỗi ngày (cấu hình được); ghi `ai_model`, số token vào bảng `ai_usage` để theo dõi.

## Quy ước code và kiểm thử

**Quy ước:**

- Dart: `flutter_lints` + `very_good_analysis`, không cảnh báo khi build; `dart format` trước mỗi commit. TypeScript: `deno fmt`, `deno lint`, `strict: true`.
- Tên code bằng tiếng Anh; chú thích ngắn, tiếng Anh hoặc tiếng Việt đều được nhưng thống nhất trong một file; chữ hiển thị luôn qua l10n.
- Model domain dùng `freezed`, bất biến; tiền là kiểu `Money` bọc `int`.
- Mỗi migration SQL một file, có kèm policy RLS; không sửa migration đã áp dụng.
- Commit theo Conventional Commits (`feat(capture): …`); mỗi nhiệm vụ một nhánh, một PR.
- Biến môi trường: app dùng `--dart-define-from-file=env/dev.json` (chỉ Supabase URL và anon key); server dùng `supabase secrets set`. Không commit file `.env` thật; cung cấp `.env.example`.

**Kiểm thử bắt buộc:**

| Loại | Phạm vi | Công cụ |
| --- | --- | --- |
| Unit | `money.dart` (định dạng, parse "350k", "2 triệu rưỡi"), `date_vi.dart`, `image_prep` (cùng ảnh → cùng SHA-256), repository, SyncEngine | `flutter_test`, `mocktail` |
| Widget / golden | `HkAiField` hai trạng thái, `HkEntryTile`, màn Tổng quan, Xác nhận — so với mockup | `golden_toolkit` |
| Edge Functions | Mỗi endpoint: thiếu JWT → 401; hộ khác → 403; `assets-check` trùng → không tạo asset mới | `deno test`, Supabase local |
| RLS | Người dùng hộ A không đọc/ghi được dòng nào của hộ B | pgTAP |
| Trích xuất AI | Bộ `fixtures/receipts/` (tối thiểu 30 ảnh thật đã che thông tin cá nhân) + JSON mong đợi; báo cáo % đúng tổng tiền và ngày. Chạy thủ công khi đổi model/prompt, không chạy trong CI | script `scripts/eval_extract.ts` |
| Tích hợp | Chụp → xác nhận → bản ghi xuất hiện trong Sổ ghi; ngoại tuyến → có mạng → đồng bộ | `integration_test` |

CI (GitHub Actions): lint + unit + widget + `deno test` trên mỗi PR; build APK và IPA không ký trên nhánh `main`.

## Thứ tự triển khai và tiêu chí hoàn thành

Mười sáu nhiệm vụ theo đúng thứ tự, giao từng cái cho AI. Một nhiệm vụ chỉ xong khi mọi tiêu chí đạt và CI xanh. Giai đoạn khớp với lộ trình trong Tài liệu thiết kế.

| # | Nhiệm vụ | Tiêu chí hoàn thành | GĐ |
| --- | --- | --- | --- |
| 1 | Dựng monorepo, Flutter app rỗng, Supabase local, CI | `flutter run` chạy trên Android và iOS; `supabase start` OK; CI chạy lint + test | 0 |
| 2 | Theme + widget dùng chung + `go_router` với 4 tab | Golden test của `HkBottomNav`, `HkAiField`, `HkEntryTile` khớp mockup; điều hướng giữa các tab | 0 |
| 3 | Migration: các bảng, RLS, pgvector, seed danh mục tiếng Việt | pgTAP: hộ A không thấy dữ liệu hộ B | 0 |
| 4 | Đăng nhập Google/Apple, tạo hộ, mã mời | Hai tài khoản vào cùng một hộ; thành viên không thấy bước chọn kho | 1 |
| 5 | Drift + outbox + SyncEngine + `/sync` | Tạo bản ghi khi tắt mạng, bật mạng → xuất hiện trên máy thành viên khác trong ≤ 30 giây | 1 |
| 6 | `StorageProvider` R2 + `/assets-*` | Tải cùng một ảnh hai lần từ hai máy → một đối tượng trong bucket, một dòng `assets` | 1 |
| 7 | `StorageProvider` Google Drive + `/storage-connect` | Chủ hộ kết nối Drive; tệp nằm trong `HouseKeeper/yyyy/mm`; thành viên tải lên được mà không cần tài khoản Google của Chủ hộ | 1 |
| 8 | Màn Chụp: camera, document scanner, lô ảnh, `image_prep` | Ảnh đã bỏ EXIF, ≤ 2048 px; cùng ảnh → cùng SHA-256 | 1 |
| 9 | `/extract` + màn Xác nhận | Eval trên fixtures: ≥ 90% đúng tổng tiền và ngày; trường confidence < 0,8 tô vàng; chỉ lưu khi bấm Lưu | 1 |
| 10 | Nhập văn bản + giọng nói (`/parse-text`, màn Giọng nói) | Câu "Hôm qua đi chợ hết 350k, đóng tiền học cho bé An 2 triệu" tạo đúng 2 bản nháp, ngày = hôm qua | 1 |
| 11 | Tổng quan + Sổ ghi | Số liệu khớp truy vấn SQL; lọc và đổi tháng hoạt động ngoại tuyến | 1 |
| 12 | `/ask` + màn Hỏi AI + embedding | 10 câu hỏi mẫu trả lời đúng số liệu và có chip nguồn; không câu nào lộ dữ liệu hộ khác | 1 |
| 13 | Nhận chia sẻ (Share Extension iOS, intent Android) | Chia sẻ 5 ảnh từ Zalo → 5 bản ghi chờ duyệt, nguồn `share` | 2 |
| 14 | Nhập hàng loạt album Zalo + `/classify-batch` + duyệt hàng loạt | Quét 1.000 ảnh chạy nền, tiếp tục được sau khi tắt app; ảnh trùng không tải lại | 2 |
| 15 | Album gia đình, ngân sách, nhắc hóa đơn định kỳ | Thông báo vượt 80% và 100% ngân sách; nhắc trước hạn 3 ngày | 2 |
| 16 | Xuất CSV/Excel, đổi kho (`/storage-migrate`), chuẩn bị phát hành | Di chuyển R2 ↔ Drive không mất tệp (so SHA-256); bản TestFlight và Play internal testing | 3 |

Mẫu câu giao việc cho AI: *"Đọc `docs/AI_GUIDE.md`. Làm nhiệm vụ #6. Tuân thủ mục Quy tắc bắt buộc. Viết test cho từng tiêu chí hoàn thành, chạy toàn bộ test, ghi giả định mới vào `docs/DECISIONS.md`."*
