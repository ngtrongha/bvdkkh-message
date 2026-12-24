# BVDKKH Message — Ứng dụng Nhắn tin & Gọi nội bộ Bệnh viện

Ứng dụng nhắn tin và gọi nội bộ dành cho ~2.000 nhân viên bệnh viện, vận hành **cách ly internet 100% (Air-Gapped LAN)** trên server **Linux (Docker)**, sử dụng **Flutter + Rust**.

## Kiến trúc & Công nghệ chính
- **Client (`apps/client`)**: Flutter (`hooks_riverpod` v3, `flutter_hooks`, `freezed`, `drift` + SQLite FTS5, `hive_ce`, `flutter_secure_storage`, `go_router`). Ưu tiên Windows Desktop trước, sẵn sàng mở rộng Android/iOS.
- **Rust Client Core (`crates/client_core`)**: Engine hiệu năng cao sẵn sàng nối qua `flutter_rust_bridge` v2 (AES-256-GCM envelope crypto, SHA-256 streaming cho file lớn, lập kế hoạch upload chia mảnh, cấu hình TLS pinning nội bộ).
- **Shared Protocol (`crates/shared_protocol`)**: DTOs, sự kiện WebSocket, phân quyền và chuẩn hóa tiếng Việt dùng chung giữa Server và Client.
- **Backend (`services/server`)**: Rust Modular Monolith (`axum` 0.8, `tokio`, `sqlx` 0.8 + PostgreSQL 17, Argon2id, Ed25519 JWT, Envelope Encryption, kiểm tra Magic Bytes).
- **Triển khai (`deploy/`)**: Docker Compose air-gapped gồm `caddy` (Internal TLS), `server`, `postgres`, `valkey`, `minio`, `livekit`, `coturn`, `clamav`.

## Cấp phát tài khoản & Bảo mật (Mức 1)
- **Không dùng Google OAuth, không tự đăng ký tự do** (do mạng cách ly internet 100% và yêu cầu bảo mật bệnh viện).
- **Admin cấp phát tài khoản tập trung** theo Mã nhân viên + Mã kích hoạt dùng 1 lần.
- **Bảo mật nhiều lớp**: TLS 1.3 nội bộ + Pinning, Argon2id, Ed25519 Access Token (15 phút), Refresh Token xoay vòng theo thiết bị, AES-256-GCM envelope encryption cho tin nhắn trên server, Audit Log bất biến, chặn file thực thi + kiểm tra magic bytes + ClamAV offline.

## Hướng dẫn nhanh (Môi trường phát triển Windows)

### 1. Rust Workspace
```powershell
cargo check --workspace
cargo test --workspace
cargo clippy --workspace --all-targets -- -D warnings
```

### 2. Flutter Client
```powershell
cd apps/client
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d windows
```

### 3. Sinh bindings `flutter_rust_bridge` (khi đã cài `flutter_rust_bridge_codegen`)
```powershell
cd apps/client
flutter_rust_bridge_codegen generate
```

### 4. Triển khai Linux Air-Gapped (Docker)
1. Trên máy có mạng: chạy `deploy/scripts/export-offline-images.sh` để đóng gói image thành file `.tar`.
2. Trên server bệnh viện (không internet):
   - Chạy `deploy/scripts/generate-internal-ca.sh` để tạo chứng chỉ Root CA & TLS nội bộ.
   - Chép `deploy/.env.example` thành `deploy/.env` và sinh toàn bộ mật khẩu/khóa mạnh.
   - Chạy `deploy/scripts/import-offline-images.sh`.
   - Khởi động: `docker compose -f deploy/docker-compose.yml up -d`.
3. Thiết lập cron chạy `deploy/scripts/backup-hospital-data.sh` hàng ngày.

### 5. Phát hành Windows Release (GitHub Actions) & Tự động cập nhật
- **CI tự động**: `.github/workflows/ci.yml` chạy `cargo check/test/clippy` và `flutter analyze/test` mỗi khi push/PR vào `main`/`master`.
- **Build & Publish Release (`.exe`, `.msi`, `.zip`, `latest.json`, `SHA256SUMS.txt`)**:
  - Đẩy tag phiên bản: `git tag v0.2.0 && git push origin v0.2.0`
  - Hoặc chạy thủ công workflow `Release Windows (EXE, MSI, ZIP)` trong tab **Actions** trên GitHub.
- **Đóng gói cục bộ trên Windows**:
  ```powershell
  .\packaging\windows\package-release.ps1 -Version "0.2.0" -BuildNumber 1
  ```
- **Triển khai cập nhật tự động trên mạng LAN cách ly 100%**:
  - Sao chép `latest.json`, `SHA256SUMS.txt` và các tệp `.exe` / `.msi` / `.zip` vào thư mục `deploy/releases/` trên máy chủ.
  - Server tự phục vụ manifest qua `GET /api/v1/releases/latest` (tự động chuyển URL sang `/api/v1/releases/download/<filename>`) và tải file qua `GET /api/v1/releases/download/{filename}`.
- **Cài đặt máy trạm**: Trong **Cài đặt → Hệ thống & Cập nhật**, mặc định đã bật **Chạy nền (khay hệ thống)** và **Khởi động cùng Windows** (tự mở ẩn dưới khay hệ thống). Người dùng có thể chọn nguồn cập nhật `Tự động (LAN → GitHub)`, `Máy chủ LAN` hoặc `GitHub Releases`.

Xem chi tiết kiến trúc và lộ trình tại [hospital-chat-scaffold.md](hospital-chat-scaffold.md).
