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

## 2026-12-12 – Lựa chọn nền tảng ban đầu
- Bối cảnh: cần app chạy cả Android và iOS, truy vấn tài chính cần SQL, cần tìm kiếm ngữ nghĩa.
- Quyết định: Flutter cho app; Supabase (Postgres + pgvector, Auth, Edge Functions) cho backend; Gemini API gọi qua backend.
- Phương án đã cân nhắc: React Native + Expo; Firebase; Cloudflare Workers + D1 + Vectorize (xem `docs/DESIGN.md`, mục Công nghệ đề xuất).
- Hệ quả: mọi khóa bí mật nằm ở Supabase; app chỉ giữ Supabase URL và anon key.
