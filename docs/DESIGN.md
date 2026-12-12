# HouseKeeper – Tài liệu thiết kế ứng dụng

12/12/2026 · Quản Trọng Anh Huy

## Tổng quan và mục tiêu

HouseKeeper là ứng dụng mobile (Android + iOS) giúp cả gia đình ghi lại thu chi bằng cách chụp ảnh, nói hoặc gõ, rồi để Gemini AI tự trích xuất thông tin và trả lời câu hỏi bằng tiếng Việt. Mọi tệp gốc nằm trong một kho lưu trữ duy nhất do gia đình chọn (Google Drive hoặc Cloudflare R2), mỗi tệp chỉ lưu đúng một lần.

**Mục tiêu đo được cho bản đầu tiên (MVP):**

- Ghi một hóa đơn trong dưới 10 giây: chụp → AI điền sẵn → bấm Lưu.
- AI trích đúng tổng tiền và ngày trên ≥ 90% hóa đơn in rõ ràng.
- Trả lời được các câu hỏi như "Tháng 11 nhà mình tiêu bao nhiêu tiền điện?" hoặc "Tìm hóa đơn mua tủ lạnh năm ngoái".
- Không có tệp trùng lặp trong kho lưu trữ, kể cả khi hai người cùng tải lên một ảnh.

**Người dùng:** một hộ gia đình 2–6 thành viên, có vai trò Chủ hộ (quản lý cài đặt, kho lưu trữ) và Thành viên (ghi và xem).

**Ngoài phạm vi MVP:** kết nối tài khoản ngân hàng, kê khai thuế, nhiều hộ gia đình trên một tài khoản.

## Tính năng chính

Sáu nhóm tính năng, xếp theo thứ tự ưu tiên; nhóm 1–4 thuộc MVP.

| # | Nhóm | Mô tả | Giai đoạn |
| --- | --- | --- | --- |
| 1 | Chụp & phân tích | Chụp hóa đơn, biên lai, sao kê, ảnh chuyển khoản; Gemini trích người bán, ngày, tổng tiền, từng dòng hàng, danh mục. Người dùng xem lại và sửa trước khi lưu. | MVP |
| 2 | Ghi chép nhanh | Nhập khoản chi/thu bằng giọng nói ("Sáng nay đổ xăng 80 nghìn") hoặc gõ văn bản; AI tách thành bản ghi có cấu trúc. Ghi chú tự do (ví dụ: lịch đóng học phí). | MVP |
| 3 | Kho lưu trữ | Kết nối một kho duy nhất (Google Drive hoặc Cloudflare R2); chống trùng lặp bằng mã băm nội dung. | MVP |
| 4 | Hỏi đáp & tìm kiếm | Hỏi bằng tiếng Việt, AI trả lời kèm số liệu và ảnh gốc; lọc theo tháng, danh mục, thành viên. | MVP |
| 5 | Album gia đình | Lưu ảnh gia đình (không phải hóa đơn) cùng kho; AI tự gắn nhãn sự kiện, ngày để tìm lại. | Giai đoạn 2 |
| 6 | Nhập dữ liệu cũ từ Zalo | Nhận ảnh/tin nhắn chia sẻ từ Zalo, nhập hàng loạt ảnh trong thư viện, đọc ảnh chụp màn hình đoạn chat. | Giai đoạn 2 |

Tiện ích đi kèm: ngân sách theo danh mục và cảnh báo khi vượt, báo cáo tháng, nhắc hóa đơn định kỳ (điện, nước, internet), xuất CSV/Excel, dùng ngoại tuyến rồi đồng bộ khi có mạng.

## Kiến trúc tổng thể

Ba khối: app Flutter trên điện thoại, backend Supabase giữ dữ liệu và mọi khóa bí mật, và hai dịch vụ ngoài là Gemini API và một kho lưu trữ do gia đình chọn.

```mermaid
flowchart LR
  App["App Flutter<br/>Camera, quét hóa đơn<br/>Giọng nói và văn bản<br/>Nhận chia sẻ từ Zalo<br/>SQLite ngoại tuyến"]
  subgraph Supabase["Backend (Supabase)"]
    EF["Edge Functions<br/>API, gọi AI, cấp URL ký sẵn"]
    PG[("Postgres + pgvector")]
    AU["Auth: Google / Apple"]
    EF --> PG
  end
  GM["Gemini API<br/>Trích xuất ảnh, giọng nói<br/>Hỏi đáp, embedding"]
  ST[("Kho lưu trữ (chọn một)<br/>Google Drive hoặc Cloudflare R2")]
  App -->|API + JWT| EF
  EF --> GM
  EF --> ST
  App -.->|Tải ảnh thẳng lên kho bằng URL ký sẵn| ST
```

App không bao giờ gọi Gemini hay kho lưu trữ bằng khóa riêng: backend cấp URL ký sẵn có thời hạn để app tải ảnh lên, rồi tự gọi Gemini để phân tích.

## Công nghệ đề xuất và trade-off

Đề xuất: **Flutter** cho app, **Supabase** (Postgres + pgvector + Auth + Edge Functions) cho backend, **Gemini API** gọi qua backend. Lý do chọn và phương án thay thế:

| Tầng | Đề xuất | Phương án thay thế | Trade-off chính |
| --- | --- | --- | --- |
| App mobile | Flutter 3 (Dart) | React Native + Expo (TypeScript) | Flutter: camera, giao diện đồng nhất trên hai nền tảng, hiệu năng tốt. Expo: dễ hơn nếu đội đã quen JavaScript, cập nhật OTA. |
| Backend & DB | Supabase: Postgres, pgvector, Auth, Edge Functions | Firebase (Firestore + Cloud Functions) hoặc Cloudflare Workers + D1 + Vectorize | Truy vấn tài chính cần SQL (tổng theo tháng, nhóm theo danh mục); Postgres làm tốt và có pgvector cho tìm kiếm ngữ nghĩa trong cùng DB. Firestore yếu với phép tổng hợp. Cloudflare rẻ và đi chung R2 nhưng D1 hạn chế hơn Postgres. |
| AI | Gemini API qua Edge Function | Firebase AI Logic (gọi thẳng từ app) | Gọi qua backend giữ API key bí mật, kiểm soát chi phí, đổi model không cần phát hành lại app. |
| Model | Model Flash mới nhất cho trích xuất và hỏi đáp; bản Flash-Lite cho việc rẻ (phân loại, gắn nhãn) | Model Pro cho ảnh khó | Đặt tên model trong cấu hình phía server. Tại thời điểm viết, Google khuyến nghị Gemini 3.8 Flash và 3.5 Flash-Lite cho dự án mới ([changelog](https://ai.google.dev/gemini/docs/changelog)). |
| Giọng nói | `speech_to_text` (trên máy, vi-VN) | Gửi file âm thanh thẳng cho Gemini | Trên máy: nhanh, miễn phí, thấy chữ ngay. Gemini: chính xác hơn với giọng địa phương, tốn chi phí. |
| DB cục bộ | Drift (SQLite) + hàng đợi đồng bộ | Isar, Hive | Cần SQL để hiển thị báo cáo khi không có mạng. |
| State | Riverpod | Bloc | Riverpod gọn, dễ test. |

Các gói Flutter chính: `camera`, `image_picker`, `google_mlkit_document_scanner` (cắt và làm phẳng hóa đơn), `receive_sharing_intent` (nhận chia sẻ từ Zalo), `google_sign_in`, `flutter_secure_storage`, `drift`, `speech_to_text`.

## Lưu trữ: một kho, mỗi tệp một lần

Mỗi hộ gia đình chọn đúng một kho khi thiết lập; mọi ảnh và tệp đều được định danh bằng mã băm SHA-256 nên một nội dung chỉ được tải lên một lần, dù bao nhiêu người hay bao nhiêu bản ghi dùng đến nó.

**Quy tắc "một kho":**

- Cài đặt `storage_provider` nằm ở cấp hộ gia đình (`gdrive` hoặc `r2`), chỉ Chủ hộ đổi được.
- Đổi kho là một tác vụ di chuyển: sao chép toàn bộ sang kho mới, kiểm tra mã băm, chuyển cờ, rồi xóa kho cũ. Không bao giờ có hai kho cùng hoạt động.
- Ảnh thu nhỏ chỉ được lưu đệm trên máy, không tải lên kho lần thứ hai.

**Quy tắc "một lần" (chống trùng lặp):**

1. App nén ảnh (cạnh dài tối đa 2048 px, JPEG/WebP chất lượng 85), rồi tính SHA-256 của đúng các byte sẽ tải lên.
2. App hỏi backend `POST /assets/check {sha256}`. Nếu bảng `assets` đã có `(household_id, sha256)`, backend trả về asset cũ; app chỉ tạo liên kết, không tải lên.
3. Nếu chưa có, backend cấp đích tải lên (xem bảng dưới), app tải lên, backend ghi `assets` với ràng buộc UNIQUE.
4. Thêm mã băm cảm quan (pHash) để phát hiện ảnh gần giống (cùng một hóa đơn chụp hai lần) và hỏi người dùng có muốn gộp không.

|  | Google Drive | Cloudflare R2 |
| --- | --- | --- |
| Hợp với | Gia đình muốn tự xem tệp trong Drive, dùng dung lượng sẵn có | Muốn chi phí thấp, không phụ thuộc tài khoản cá nhân |
| Xác thực | OAuth của Chủ hộ, scope `drive.file` (chỉ truy cập tệp app tạo ra) | Access key S3 lưu bí mật ở backend |
| Cách tải lên | Backend giữ refresh token (mã hóa) của Chủ hộ và tải lên hộ các thành viên, hoặc app dùng resumable upload qua URL phiên do backend tạo | Backend cấp presigned PUT URL hết hạn sau 10 phút; app tải thẳng lên R2 |
| Đường dẫn | `HouseKeeper/2026/12/<sha256>.jpg`, lưu `fileId` | Khóa `hh/<household_id>/<sha256>.jpg` (tự chống trùng theo tên) |
| Xem ảnh | Backend lấy qua Drive API rồi trả về, hoặc liên kết tạm | Presigned GET URL |
| Chi phí | Theo gói Google One của Chủ hộ | Miễn phí 10 GB/tháng; sau đó 0,015 USD/GB-tháng (0,0185 USD với gói mới từ 01/2027); không tính phí băng thông tải xuống ([giá R2](https://developers.cloudflare.com/r2/pricing/)) |
| Lưu ý | Thành viên rời nhà hoặc Chủ hộ thu hồi quyền làm gián đoạn; cần luồng kết nối lại | Phải tự lo sao lưu dự phòng nếu cần |

Cả hai đều đi qua một giao diện chung ở backend: `StorageProvider { put(sha, bytes, mime), signedReadUrl(asset), delete(asset), exists(sha) }`, nên phần còn lại của hệ thống không cần biết kho nào đang dùng.

## Pipeline phân tích ảnh bằng Gemini

Mỗi ảnh đi qua sáu bước; kiểm tra trùng nằm trước khi tải lên và trước khi tốn tiền gọi AI.

```mermaid
flowchart TD
  A["Chụp / chia sẻ ảnh"] --> B["Nén + tính SHA-256"]
  B --> C{"Đã có trong kho?"}
  C -->|rồi| D["Báo trùng, mở bản ghi cũ"]
  C -->|chưa| E["Tải lên kho"]
  E --> F["Gemini phân tích<br/>JSON theo schema"]
  F --> G["Người dùng xác nhận<br/>(sửa trường tô vàng nếu cần)"]
  G --> H["Lưu DB + embedding"]
```

Gemini được gọi với structured output (JSON schema cố định) nên kết quả luôn parse được. Prompt hệ thống yêu cầu model:

1. Xác định loại tài liệu: hóa đơn bán lẻ, hóa đơn điện/nước/internet, biên lai, ảnh chuyển khoản ngân hàng, ảnh chụp đoạn chat, ảnh gia đình, khác.
2. Trích các trường: người bán, ngày, tổng tiền, phương thức thanh toán, từng dòng hàng, kỳ hóa đơn (với hóa đơn tiện ích), mã giao dịch.
3. Gợi ý danh mục từ danh sách danh mục của hộ gia đình (gửi kèm trong prompt).
4. Trả về độ tin cậy 0–1 cho từng trường và toàn bộ văn bản đọc được (dùng để tạo embedding).
5. Với ảnh gia đình: mô tả ngắn, sự kiện, địa điểm nếu đoán được; không nhận diện khuôn mặt.

Backend kiểm tra chéo trước khi hiện thẻ xác nhận: tổng các dòng hàng có bằng tổng tiền không, ngày có nằm trong tương lai không. Phân tích chạy bất đồng: người dùng có thể chụp tiếp, kết quả đến qua thông báo và vào danh sách Chờ duyệt.

## Nhập liệu giọng nói, văn bản và hỏi đáp

Một ô nhập duy nhất (gõ hoặc giữ nút micro) dùng cho cả ghi chép lẫn đặt câu hỏi; backend phân loại ý định rồi xử lý tương ứng.

**Giọng nói:**

- Mặc định nhận dạng trên máy (`speech_to_text`, locale `vi-VN`): hiện chữ theo thời gian thực, người dùng sửa được trước khi gửi.
- Tùy chọn "Chính xác cao": ghi âm (m4a/ogg), gửi cho Gemini để vừa chép lời vừa trích xuất trong một lần gọi. File âm thanh không lưu lại, trừ khi người dùng bật "giữ ghi âm".

**Ghi chép:** câu tự nhiên được Gemini chuyển thành JSON theo schema cố định. Ví dụ "Hôm qua đi chợ hết 350k, đóng tiền học cho bé An 2 triệu" tạo hai bản ghi:

```json
[
  {"type": "expense", "amount": 350000, "currency": "VND", "category": "Thực phẩm", "date": "2026-12-11", "note": "Đi chợ"},
  {"type": "expense", "amount": 2000000, "currency": "VND", "category": "Giáo dục", "date": "2026-12-11", "member": "An", "note": "Tiền học"}
]
```

AI hiểu cách nói tiền kiểu Việt (350k, 2 triệu rưỡi, 1 lít = 1 triệu, 5 xị = 500 nghìn) và ngày tương đối (hôm qua, thứ Hai tuần trước). Mọi bản ghi đều hiện thẻ xác nhận trước khi lưu.

**Hỏi đáp:** không cho AI tự viết SQL. Gemini dùng function calling với một tập công cụ cố định, backend thực thi có lọc theo `household_id`:

| Công cụ | Dùng cho câu hỏi kiểu |
| --- | --- |
| `sum_transactions(period, category?, member?, group_by?)` | "Tháng này tiêu bao nhiêu cho ăn uống?" |
| `list_transactions(filters, limit)` | "Liệt kê các khoản trên 1 triệu trong quý 4" |
| `search_documents(query, date_range?)` | "Tìm hóa đơn bảo hành máy giặt" (tìm ngữ nghĩa bằng pgvector trên văn bản đã trích) |
| `compare_periods(a, b, category?)` | "Tiền điện tháng 7 so với tháng 6?" |
| `get_budget_status(month)` | "Còn bao nhiêu ngân sách đi chợ?" |

Câu trả lời luôn kèm danh sách bản ghi nguồn và ảnh gốc để người dùng bấm vào kiểm tra; con số do SQL tính, không do AI tự cộng.

## Lấy dữ liệu cũ từ Zalo

Zalo không có API cho phép app khác đọc tin nhắn cá nhân, nên HouseKeeper không thể tự "quét" cuộc hội thoại. Thay vào đó, app cung cấp bốn cách để người dùng đưa dữ liệu cũ vào, rồi Gemini xử lý giống như ảnh chụp mới.

**Vì sao không đọc trực tiếp được:**

- API chính thức của Zalo (Official Account, Mini App) chỉ dành cho tài khoản doanh nghiệp, không truy cập chat cá nhân.
- Tính năng Xuất dữ liệu trên Zalo PC tạo tệp backup dạng zip; theo phản ánh của người dùng trên diễn đàn ([VOZ](https://voz.vn/p/42866103/)), tệp này chỉ Zalo mở lại được. Cần thử trên bản Zalo PC hiện tại để xác nhận.
- Trên Android 11 trở lên, app khác không đọc được thư mục dữ liệu riêng của Zalo; trên iOS càng không.

**Bốn cách HouseKeeper hỗ trợ:**

| Cách | Người dùng làm gì | App xử lý | Phù hợp cho |
| --- | --- | --- | --- |
| 1. Chia sẻ từ Zalo | Chọn nhiều ảnh hoặc tin nhắn trong Zalo → Chia sẻ → HouseKeeper | Share Extension (iOS) / Share Intent (Android) nhận ảnh và văn bản, đưa vào hàng đợi phân tích | Ảnh hóa đơn, ảnh chuyển khoản người thân gửi |
| 2. Nhập hàng loạt từ thư viện | Chọn album Zalo và khoảng thời gian (ví dụ 01/2025–12/2026) | Chống trùng bằng mã băm; Flash-Lite phân loại (hóa đơn / chuyển khoản / ảnh gia đình / bỏ qua); chỉ ảnh liên quan được phân tích sâu và tải lên | Lấy lại nhiều tháng dữ liệu cũ cùng lúc |
| 3. Ảnh chụp màn hình đoạn chat | Chụp màn hình các đoạn chat có nội dung tiền bạc (ví dụ "chuyển mẹ 5 triệu nhé") | Gemini đọc người gửi, thời gian, số tiền; tạo bản ghi đề xuất để duyệt; ảnh chụp màn hình không lưu nếu người dùng không muốn | Thỏa thuận chi tiêu chỉ có trong tin nhắn chữ |
| 4. Dán văn bản | Sao chép nhiều tin nhắn trong Zalo rồi dán vào ô nhập | Giống ghi chép bằng văn bản | Nhanh cho vài tin nhắn |

Mọi bản ghi lấy từ Zalo mang `source = zalo_import` và trạng thái "Chờ duyệt"; người dùng duyệt hàng loạt trên một màn hình riêng.

**Không làm:** dùng Accessibility Service để tự đọc màn hình Zalo, hoặc giải mã tệp backup / API nội bộ của Zalo. Cách đó vi phạm điều khoản của Zalo và chính sách Google Play / App Store, có thể khiến app bị gỡ hoặc tài khoản Zalo bị khóa, và chỉ chạy được trên Android.

## Mô hình dữ liệu

Mười một bảng trên Postgres; tệp gốc (`assets`) tách khỏi bản ghi nghiệp vụ (`entries`, `transactions`) để một ảnh có thể gắn với nhiều bản ghi mà vẫn chỉ lưu một lần. Mọi bảng có `household_id` và Row Level Security của Supabase.

```sql
households   (id, name, storage_provider ENUM('gdrive','r2'), storage_config JSONB /*mã hóa*/, currency DEFAULT 'VND', created_at)
members      (id, household_id, user_id, display_name, role ENUM('owner','member'), avatar_asset_id)

assets       (id, household_id, sha256 CHAR(64), phash BIGINT, mime, bytes, width, height,
              provider, provider_ref /*fileId Drive hoặc key R2*/, uploaded_by, created_at,
              UNIQUE (household_id, sha256))

entries      (id, household_id, kind ENUM('receipt','bill','transfer','note','family_photo','chat_capture'),
              title, body_text, occurred_on DATE, source ENUM('camera','voice','text','share','zalo_import'),
              status ENUM('pending_review','confirmed'), ai_model, ai_confidence REAL,
              ai_raw JSONB, created_by, created_at)
entry_assets (entry_id, asset_id, position)          -- nhiều-nhiều

transactions (id, household_id, entry_id, type ENUM('expense','income','transfer'),
              amount NUMERIC(14,0), currency, category_id, member_id, merchant, paid_on DATE,
              payment_method, note)
line_items   (id, transaction_id, name, qty, unit_price, total)
categories   (id, household_id, name, parent_id, icon, monthly_budget NUMERIC(14,0))

embeddings   (entry_id, chunk_no, content TEXT, embedding VECTOR(768))   -- pgvector, dùng cho search_documents
tags         (id, household_id, name)  +  entry_tags (entry_id, tag_id)
```

Ghi chú thiết kế:

- `ai_raw` lưu nguyên JSON Gemini trả về để có thể phân tích lại bằng model mới mà không cần tải ảnh về.
- Tiền lưu dạng số nguyên VND (`NUMERIC(14,0)`), không dùng số thực.
- Kích thước vector (768) phụ thuộc model embedding chọn khi triển khai.

## Các màn hình chính

Năm tab ở thanh điều hướng dưới, nút Chụp nằm giữa và nổi bật vì đây là thao tác dùng nhiều nhất.

| Tab | Nội dung |
| --- | --- |
| Tổng quan | Tổng chi tháng này so với ngân sách, biểu đồ theo danh mục, hóa đơn sắp đến hạn, số bản ghi chờ duyệt |
| Sổ ghi | Dòng thời gian mọi bản ghi, lọc theo tháng / danh mục / thành viên / nguồn; bấm vào để xem ảnh gốc và chi tiết |
| Chụp (nút giữa) | Camera có khung căn hóa đơn, chụp liên tiếp nhiều tờ; giữ để ghi âm; vuốt để chọn từ thư viện |
| Hỏi AI | Khung chat hỏi đáp với gợi ý câu hỏi, kết quả kèm bảng số liệu và ảnh nguồn |
| Thêm | Album gia đình, Nhập từ Zalo, Duyệt hàng loạt, Danh mục & ngân sách, Thành viên, Kho lưu trữ, Xuất dữ liệu |

Màn hình quan trọng nhất là **Thẻ xác nhận** sau khi AI phân tích: ảnh ở trên, các trường đã điền sẵn ở dưới, trường AI không chắc chắn (độ tin cậy < 0,8) được tô vàng, một nút Lưu lớn. Luồng thiết lập lần đầu gồm ba bước: đăng nhập Google/Apple → tạo hoặc tham gia hộ gia đình bằng mã mời → Chủ hộ chọn kho lưu trữ.

## Bảo mật và quyền riêng tư

Không có khóa bí mật nào nằm trong app: Gemini API key, R2 access key và refresh token Google Drive đều chỉ nằm ở backend, được mã hóa.

- **Xác thực:** đăng nhập Google / Apple qua Supabase Auth; mở app bằng vân tay / Face ID (tùy chọn).
- **Phân quyền:** Row Level Security theo `household_id`; chỉ Chủ hộ đổi kho lưu trữ, mời/xóa thành viên, xóa dữ liệu.
- **Bí mật:** `storage_config` mã hóa bằng khóa trong Supabase Vault; URL tải lên/xem ảnh hết hạn sau 10 phút; Drive dùng scope hẹp `drive.file`.
- **AI:** dùng Gemini API bản trả phí để dữ liệu không bị dùng huấn luyện model (cần kiểm tra lại điều khoản Gemini API tại thời điểm triển khai); xóa metadata GPS trong ảnh trước khi gửi; giới hạn số lần gọi AI mỗi hộ mỗi ngày để kiểm soát chi phí.
- **Dữ liệu nhạy cảm:** ảnh sao kê / chuyển khoản có thể chứa số tài khoản; Gemini được yêu cầu chỉ trích 4 số cuối, không lưu số đầy đủ vào DB.
- **Pháp lý:** Việt Nam có quy định về bảo vệ dữ liệu cá nhân; nếu phát hành công khai, cần chính sách quyền riêng tư, điều khoản đồng ý và chức năng xuất / xóa toàn bộ dữ liệu. Nếu chỉ dùng nội bộ gia đình thì đơn giản hơn nhiều.
- **Sao lưu:** sao lưu Postgres hằng ngày; tệp gốc đã nằm trong kho của gia đình nên có thể dựng lại toàn bộ từ `ai_raw` + ảnh.

## Lộ trình triển khai

Bốn giai đoạn, khoảng 14 tuần với một lập trình viên full-stack; thời lượng là ước tính, cần chỉnh theo nguồn lực thực tế.

```mermaid
flowchart LR
  P0["GĐ0 · Nền tảng (~1 tuần)<br/>Dự án Flutter, Supabase + schema,<br/>Đăng nhập, CI build 2 nền tảng"]
  P1["GĐ1 · MVP (~6 tuần)<br/>Chụp + Gemini, Thẻ xác nhận,<br/>Giọng nói/văn bản, Kho + chống trùng,<br/>Hỏi đáp cơ bản"]
  G{{"Cổng MVP: gia đình dùng thật 2 tuần,<br/>≥ 90% hóa đơn đọc đúng tổng tiền"}}
  P2["GĐ2 · Mở rộng (~4 tuần)<br/>Nhập từ Zalo, Album gia đình,<br/>Ngân sách, nhắc hạn, Ngoại tuyến + đồng bộ"]
  P3["GĐ3 · Phát hành (~3 tuần)<br/>Báo cáo, xuất Excel, Chuyển đổi kho,<br/>Kiểm thử beta, Lên App Store / Play"]
  P0 --> P1 --> G --> P2 --> P3
```

Chỉ bắt đầu giai đoạn 2 khi qua được cổng MVP: nếu độ chính xác thấp hơn mục tiêu, dành thêm thời gian chỉnh prompt và bước quét tài liệu trước khi mở rộng tính năng.

## Rủi ro và câu hỏi mở

| Rủi ro | Ảnh hưởng | Cách giảm |
| --- | --- | --- |
| AI đọc sai số tiền (hóa đơn viết tay, mờ, dấu chấm/phẩy kiểu Việt) | Báo cáo sai | Bắt buộc xác nhận trước khi lưu; tô vàng trường độ tin cậy thấp; kiểm tra tổng dòng hàng = tổng tiền |
| Không đọc trực tiếp được Zalo | Nhập dữ liệu cũ tốn công | Nhập hàng loạt từ album Zalo + phân loại tự động; duyệt hàng loạt |
| Chi phí Gemini tăng khi nhập hàng nghìn ảnh cũ | Hóa đơn API cao | Phân loại bằng Flash-Lite trước, chỉ phân tích sâu ảnh liên quan; Batch API cho nhập hàng loạt; hạn mức ngày |
| Google đổi hoặc ngừng model | Pipeline hỏng | Tên model trong cấu hình server; bộ ảnh mẫu để kiểm thử lại khi đổi model |
| Chủ hộ thu hồi quyền Drive | Không tải lên / xem ảnh được | Phát hiện lỗi 401, thông báo và luồng kết nối lại; hàng đợi giữ ảnh trên máy |

**Câu hỏi mở cần chốt:**

- [ ] App chỉ dùng cho gia đình mình hay sẽ phát hành công khai trên store? (ảnh hưởng pháp lý, kiến trúc multi-tenant, xác minh OAuth của Google)
- [ ] Đội phát triển quen Dart (Flutter) hay TypeScript (React Native)?
- [ ] Có cần đa tiền tệ (du lịch, mua hàng nước ngoài) không?
- [ ] Ngân sách AI hằng tháng chấp nhận được là bao nhiêu?
- [ ] Xác nhận lại tệp xuất dữ liệu của Zalo PC bản hiện tại có đọc được hay không.

## Nguồn tham khảo

- [Gemini API changelog](https://ai.google.dev/gemini/docs/changelog): model khuyến nghị cho dự án mới.
- [Cloudflare R2 pricing](https://developers.cloudflare.com/r2/pricing/): giá lưu trữ, gói miễn phí, phí băng thông.
- [VOZ: mở file backup Zalo](https://voz.vn/p/42866103/): phản ánh của người dùng về định dạng tệp xuất dữ liệu Zalo PC.
