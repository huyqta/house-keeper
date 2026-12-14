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

## 2026-12-14 – Cập nhật ngay trong app (Android) khi mở app
- Bối cảnh: chủ dự án muốn màn đầu tiên khi mở app báo có bản mới, hiện thông tin bản cập nhật và nút Cập nhật; không có bản mới thì vào thẳng đăng nhập hoặc màn chính.
- Quyết định:
  - `LaunchUpdateGate` bọc ngoài mọi màn hình (trong `MaterialApp.builder`, trước cổng dữ liệu/đăng nhập). Khi mở app, nó gọi `GET api.github.com/repos/huyqta/house-keeper/releases/latest` (repo công khai, không cần token; đổi được bằng `--dart-define=HK_UPDATE_REPO`). Chờ tối đa 5 giây; mất mạng, lỗi, GitHub giới hạn lượt gọi hay chạy trên iOS thì mở app bình thường. "Để sau" chỉ bỏ qua lần mở này.
  - So sánh bằng versionCode (= số lần chạy CI = phần cuối tag `v0.1.<n>`), lấy từ hệ điều hành qua MethodChannel `vn.housekeeper/app_update` trong `MainActivity`. Bỏ qua release nháp, pre-release và release không có `HouseKeeper.apk`.
  - "Có gì mới" là các dòng dưới tiêu đề `## Có gì mới` trong mô tả release. CI tự ghi danh sách tiêu đề commit kể từ release trước (bước publish trong `build.yml`); app bỏ tiền tố Conventional Commits khi hiển thị.
  - Cập nhật: tải APK bằng `dart:io` vào `<cache>/updates/` (xóa bản tải cũ), đối chiếu kích thước và SHA-256 mà GitHub báo (`digest`) rồi mới cài. Mở trình cài đặt hệ thống qua `FileProvider` riêng (`UpdateFileProvider`, chỉ chia sẻ thư mục `cache/updates`). Android chỉ cho cài đè APK ký cùng khóa, nên APK lạ không thể thay app. Lần đầu Android hỏi quyền "Cài ứng dụng không rõ nguồn gốc"; app mở trang cài đặt và tự cài tiếp khi người dùng quay lại.
  - Thêm → "Cập nhật ứng dụng" (chỉ trên Android) để kiểm tra lại bất cứ lúc nào.
  - Không thêm gói Dart nào (không dùng `package_info_plus`, `ota_update`, `url_launcher`): MethodChannel tự viết khoảng 60 dòng Kotlin. Thêm `androidx.core:core` vào Gradle (cho `FileProvider`) và quyền `REQUEST_INSTALL_PACKAGES`.
- Phương án đã cân nhắc: chỉ mở link APK bằng trình duyệt (ít mã hơn nhưng phải qua thanh thông báo tải xuống, không kiểm SHA-256); Obtainium (vẫn dùng được song song); Google Play In-App Updates (cần phát hành lên Play).
- Hệ quả:
  - Bản v0.1.8 trở về trước chưa có tính năng này: cần cài tay một lần bản đầu tiên có nó; từ đó app tự báo.
  - Google Play hạn chế quyền `REQUEST_INSTALL_PACKAGES`: khi làm nhiệm vụ #16 phải bỏ quyền này và tắt cổng cập nhật cho bản phát hành trên Play (ví dụ bằng flavor).
  - Mỗi lần mở app có một lượt gọi GitHub API không xác thực (60 lượt/giờ/IP), đủ cho một gia đình; vượt mức thì chỉ bỏ qua lần kiểm tra đó.

## 2026-12-13 – Chụp hóa đơn, đọc bằng Gemini ngay trong app (khóa do người dùng nhập)
- Bối cảnh: chủ dự án muốn chụp hóa đơn trong app, để AI đọc rồi lưu vào sổ, chưa cần server. Bot Zalo bị gác lại vì cần server nhận webhook. Chủ dự án chọn: app gọi thẳng Gemini, khóa API do người dùng tự nhập (BYOK), dữ liệu lưu SQLite trên máy.
- Quyết định:
  - **Lệch quy tắc 1 ("không có bí mật trong app") có chủ đích.** Mã nguồn và bản build vẫn không chứa khóa nào; người dùng dán khóa của chính họ (aistudio.google.com/apikey) ở Thêm → Đọc hóa đơn bằng AI. Khóa nằm trong `flutter_secure_storage` (Keychain / Keystore), chỉ gửi trong header `x-goog-api-key` tới `generativelanguage.googleapis.com/v1beta`, không nằm trong URL, log, DB hay outbox. `scripts/check_no_secrets.sh` vẫn chạy trong CI.
  - **Tên model không viết cứng** (thay cho "tên model nằm trong biến môi trường server"): khi lưu khóa, app gọi `models.list`, lọc model hỗ trợ `generateContent`, chọn `gemini-<số>-flash` ổn định mới nhất; người dùng đổi được trong danh sách. Model dùng cho mỗi bản ghi lưu ở `entries.ai_model`.
  - Lời gọi giống Edge Function `/extract` trong AI_GUIDE: system prompt tiếng Việt, ảnh inline, `responseSchema` có enum danh mục của hộ, temperature 0; output hỏng thì thử lại một lần. Kiểm tra sau khi đọc: tổng dòng hàng lệch tổng tiền > 1 % → độ tin cậy 0,5; ngày ở tương lai hoặc trước 2015 → 0,4; danh mục / phương thức thanh toán lạ bị bỏ; số tài khoản chỉ giữ 4 số cuối. Trường dưới 0,8 tô vàng "AI chưa chắc chắn".
  - Kết quả AI luôn `pending_review`; chỉ nút Lưu đổi sang `confirmed`. Tổng chi/thu và chi theo danh mục trên Tổng quan giờ chỉ tính bản ghi `confirmed` (trước đây chưa có bản ghi chờ duyệt nên không cần lọc). Tổng dòng hàng do SQL tính.
  - Ảnh: `image_picker` (máy ảnh hệ thống, thư viện tối đa 10 ảnh, `requestFullMetadata: false`) → `prepareImage` trong isolate: xoay theo EXIF, xóa toàn bộ EXIF/GPS, cạnh dài ≤ 2048 px, JPEG 85, SHA-256. Lưu ở `<thư mục tài liệu app>/assets/<sha256>.jpg`. Cùng SHA-256 trong hộ → không tạo bản ghi mới, báo "ảnh này đã có".
  - Lược đồ Drift v3: `entries` thêm `ai_model`, `ai_confidence`, `ai_raw`, `ai_state` (queued/done/failed, chỉ dùng trên máy, không đưa vào outbox); bảng mới `assets`, `entry_assets`, `line_items` theo DESIGN §11. Migration v1/v2 → v3 kiểm bằng `SchemaVerifier`. Outbox ghi thêm `asset_upload` để khi có kho lưu trữ sẽ tải lên.
  - Hàng đợi phân tích chạy khi mở app, khi chụp xong và khi lưu khóa; chụp lúc không có mạng hoặc chưa có khóa thì ảnh vẫn được lưu và đọc sau. Khóa sai / hết hạn mức / mất mạng thì dừng cả hàng đợi, các lỗi khác chỉ đánh dấu ảnh đó.
  - Nút giữa thanh điều hướng mở `/capture`; nhập tay chuyển thành nút "Nhập tay" trên màn Chụp. Chạm bản ghi chờ duyệt có ảnh trong Sổ ghi mở `/review`.
  - Android Lint bị lỗi nội bộ (`NoSuchMethodError` trong trình đọc Javadoc) khi quét mã của plugin `image_picker_android` lúc build release, làm hỏng `flutter build apk`. Tắt tác vụ `lintVital*` cho các module plugin bên thứ ba trong `android/build.gradle.kts`; module `:app` vẫn chạy lint. Bỏ khi bản AGP/plugin mới sửa lỗi.
  - Thư viện thêm: `image_picker`, `image`, `crypto`, `flutter_secure_storage` (trong danh sách cho phép); `path_provider` và `path` (ngoài danh sách, chỉ để lấy thư mục tài liệu của app và nối đường dẫn; đều là gói chính thức của nhóm Flutter/Dart, `drift` đã kéo chúng vào gián tiếp). Gọi HTTP bằng `dart:io` `HttpClient`, không thêm gói `http`.
- Phương án đã cân nhắc: Edge Function `/extract` giữ khóa ở server (đúng quy tắc 1, nhưng cần Supabase chạy thật — để dành cho nhiệm vụ #4/#9); bot Zalo (cần server); gói `camera` + `google_mlkit_document_scanner` với khung ngắm trong app (để sau: thêm mã native và quyền, chưa cần cho bản thử); `google_generative_ai` SDK (ngừng phát triển, ngoài danh sách); pHash chống ảnh gần giống (chưa làm, chỉ chống trùng tuyệt đối bằng SHA-256).
- Hệ quả:
  - Ảnh hóa đơn được gửi tới Google theo điều khoản của khóa người dùng (bậc miễn phí có thể dùng dữ liệu để cải thiện sản phẩm); màn cài đặt ghi rõ điều này.
  - Ai cầm được máy đã mở khóa vẫn dùng được khóa qua app; khóa không xem lại được (chỉ hiện 4 ký tự cuối).
  - Khi có server (nhiệm vụ #9): chuyển lời gọi sang `/extract`, xóa khóa khỏi máy, bỏ màn cài đặt khóa; định dạng `ai_raw` và bảng đã giống DESIGN nên không cần đổi dữ liệu.

## 2026-12-13 – Khóa ký APK cố định và mỗi bản build một release
- Bối cảnh: chủ dự án muốn cài và cập nhật APK thẳng trên điện thoại. APK cũ ký bằng khóa debug do máy CI tạo mới mỗi lần, nên Android từ chối cài đè; gỡ ra cài lại thì mất dữ liệu (dữ liệu chỉ nằm trên máy). Release `dev-latest` bị tạo lại với cùng tag nên công cụ kiểm tra cập nhật không thấy bản mới.
- Quyết định:
  - Khóa phát hành RSA 4096, PKCS12, alias `housekeeper`, hạn 10.000 ngày. Lưu ngoài repo: GitHub Secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`; bản sao do chủ dự án giữ. Vân tay chứng chỉ SHA-256 (công khai) `53:61:1A:FA:A6:AB:06:CE:33:59:24:22:49:EF:C6:0A:20:F3:61:10:1D:11:43:17:32:4E:E3:11:0E:62:DA:1B`; CI dừng nếu APK ký bằng khóa khác.
  - Gradle đọc khóa từ biến môi trường `HK_KEYSTORE_PATH`, `HK_KEYSTORE_PASSWORD`, `HK_KEY_ALIAS`, `HK_KEY_PASSWORD`; không có thì dùng khóa debug (build trên máy dev). CI thiếu secret thì vẫn build nhưng báo cảnh báo.
  - Phiên bản `0.1.<số lần chạy>`, versionCode = số lần chạy. Mỗi bản build tạo release `v0.1.<n>` đánh dấu latest; giữ 5 bản gần nhất. Link cố định `releases/latest/download/HouseKeeper.apk`.
- Phương án đã cân nhắc: Firebase App Distribution (thêm tài khoản và SDK); tự kiểm tra cập nhật trong app (cần quyền REQUEST_INSTALL_PACKAGES và thư viện ngoài danh sách; có thể làm sau); Play Console kênh nội bộ (cần tài khoản nhà phát triển).
- Hệ quả: mất khóa thì không bao giờ cập nhật đè được nữa, phải giữ bản sao an toàn. Lần chuyển từ khóa debug sang khóa này cần gỡ app một lần. Khi lên Google Play (nhiệm vụ #16) có thể dùng chính khóa này làm upload key.

## 2026-12-13 – Đăng nhập bằng tên đăng nhập + mật khẩu lưu trên máy
- Bối cảnh: chủ dự án muốn có đăng nhập ngay, trước khi có OAuth (nhiệm vụ #4); tạm chấp nhận lưu tài khoản trong DB cục bộ.
- Quyết định:
  - Bảng Drift `local_accounts` (username duy nhất, viết thường, 3–32 ký tự `[a-z0-9._-]`; `member_id`; `password_hash`, `salt`, `iterations`) và `local_sessions` (tối đa một dòng = phiên được ghi nhớ). Lược đồ lên v2, migration v1→v2 chỉ tạo hai bảng; test bằng `SchemaVerifier` với lược đồ dump trong `apps/mobile/drift_schemas/`.
  - Không lưu mật khẩu. Băm PBKDF2-HMAC-SHA256, salt ngẫu nhiên 16 byte (`Random.secure`), khóa 32 byte, 100.000 vòng (~0,27 s trên x86 AOT; ước tính 0,5–1 s trên điện thoại tầm trung), chạy trong `Isolate.run`. Tự cài trên `Hmac` của gói `crypto` (đã có trong danh sách cho phép), kiểm bằng vector chuẩn PBKDF2-HMAC-SHA256 (c = 1, 2, 4096; dkLen 40). Số vòng lưu theo từng tài khoản để tăng sau này mà không làm hỏng tài khoản cũ. So sánh hash theo thời gian không đổi.
  - Không ghi sẵn tài khoản nào trong code. Lần mở đầu hiện màn "Tạo tài khoản"; tài khoản đầu tiên nhận member chủ hộ đang có (giữ nguyên dữ liệu đã nhập trước đó), tài khoản sau là member mới (`role = member`) của cùng hộ. Bản ghi mới gắn `member_id` của tài khoản đang đăng nhập.
  - Sai tên hoặc sai mật khẩu báo cùng một lỗi. Mật khẩu tối thiểu 6 ký tự.
  - go_router chuyển hướng theo `authStateProvider` qua `refreshListenable` (không dựng lại router). Đăng xuất ở màn Thêm.
- Phương án đã cân nhắc: `flutter_secure_storage` cho phiên (không cần: phiên chỉ trỏ tới tài khoản, không chứa bí mật); bcrypt/argon2 (cần thư viện ngoài danh sách hoặc mã native).
- Hệ quả:
  - Đây là khóa màn hình giữa các thành viên dùng chung máy, không phải bảo mật dữ liệu: DB SQLite chưa mã hóa, ai có quyền đọc file app vẫn đọc được sổ.
  - Chưa có giới hạn số lần thử, đổi mật khẩu hay lấy lại mật khẩu; quên mật khẩu thì phải tạo tài khoản khác (dữ liệu vẫn còn vì cùng một hộ).
  - Khi làm nhiệm vụ #4: Supabase Auth thay thế bảng này; tài khoản cục bộ sẽ được liên kết hoặc bỏ, quyết định lúc đó.

## 2026-12-13 – Bản chạy được trên máy, chưa đăng nhập (trước nhiệm vụ #4)
- Bối cảnh: chủ dự án yêu cầu có APK/IPA chạy được trước, tạm chưa cần OAuth; dữ liệu lưu trên thiết bị. Thông tin đăng nhập sẽ cung cấp sau.
- Quyết định:
  - Làm trước phần cục bộ của nhiệm vụ #5 (Drift + outbox, chưa có SyncEngine/`/sync`) và một phần nhiệm vụ #11 (Tổng quan, Sổ ghi). Lần mở đầu tiên app tự tạo một hộ cục bộ ("Nhà của tôi", thành viên "Tôi", vai trò owner) cùng 13 danh mục mặc định giống migration server. Khi có đăng nhập (#4), hộ cục bộ sẽ được gắn với hộ trên server.
  - Bảng Drift trùng tên cột với Postgres (`household_id`, `paid_on`, `deleted_at`…), tiền là `INTEGER` VND, ngày không giờ lưu dạng chuỗi `YYYY-MM-DD` để không lệch múi giờ. Mỗi lần ghi đều thêm một dòng vào `outbox` để đồng bộ sau. Xóa là xóa mềm.
  - Tổng tháng, tổng theo danh mục, ngân sách đều tính bằng SQL trong repository (quy tắc 5); UI chỉ hiển thị.
  - Bản ghi người dùng tự nhập có `status = confirmed`, `source = text`; quy tắc 4 (`pending_review`) chỉ áp dụng cho kết quả AI.
  - Nút giữa thanh điều hướng tạm đổi icon máy ảnh thành dấu "+" và mở form nhập tay (`/entry/new`) cho đến khi có camera (#8); route `/capture` sẽ được thêm lại khi đó. Các mục chưa làm trong "Thêm" hiển thị "Sắp có" và bị vô hiệu; tab "Hỏi AI" báo cần đăng nhập.
  - Thư viện thêm ngoài danh sách: `drift_flutter` (mở SQLite đúng thư mục trên Android/iOS, cùng hệ sinh thái drift; kéo theo `path_provider`), `drift_dev` + `build_runner` (sinh code drift; file `app_database.g.dart` được commit để CI và người clone không phải chạy codegen), `meta` (`@immutable` cho model domain thuần Dart). Không dùng `freezed`: cú pháp constructor `new(...)` của Dart 3.14 chưa chắc tương thích với code freezed sinh ra; model domain là class bất biến viết tay. Chưa dùng `riverpod_generator`; provider viết tay (`StreamProvider`/`Notifier`).
  - UUID v7 tự viết (`core/utils/uuid_v7.dart`, ~20 dòng) thay vì thêm gói `uuid`.
  - `sqlite3` 3.x dùng build hooks; `sqlite3_flutter_libs` chỉ còn là gói rỗng đi kèm `drift_flutter`.
  - Widget test dùng DB trong bộ nhớ với `closeStreamsSynchronously: true` và không gọi `close()` ở teardown (đóng DB từ widget test bị kẹt giữa vùng fake-async và vùng thực).
  - Icon app tạm (ngôi nhà trắng + đồng xu vàng trên nền `primary`) vẽ bằng script; thay bằng icon thiết kế chính thức trước khi phát hành.
  - Build: workflow `build.yml` chạy khi push lên `main` hoặc `claude/**`, tạo APK release ký bằng khóa debug (cài thẳng được) và IPA chưa ký, đăng lên pre-release `dev-latest`. IPA muốn cài lên iPhone phải được ký lại (Sideloadly/AltStore bằng Apple ID) hoặc chờ TestFlight (#16, cần tài khoản Apple Developer).
- Phương án đã cân nhắc: dựng Android SDK trong môi trường phát triển để build APK cục bộ. Không làm được vì mạng chặn `dl.google.com`, còn Docker Hub thì đang giới hạn lượt tải.
- Hệ quả: chưa có bước nào chạy app trên máy thật hay emulator; kiểm chứng bằng 115 test (repository, widget, luồng thêm/sửa/xóa, golden màn Tổng quan và Sổ ghi) cùng bản build trên GitHub Actions.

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
