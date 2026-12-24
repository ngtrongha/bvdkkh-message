# Project Memory — Hospital Internal Messaging (`bvdkkh-message`)

## Finalized Architecture Decisions (2026-12-24)
- **Scale**: ~2,000 hospital staff.
- **Target Platforms**: Windows Desktop first (Phase 1), structured for Android/iOS expansion later.
- **Deployment & Network**: 100% Air-Gapped LAN (no internet in production), Linux server via Docker Compose (`deploy/`).
- **Authentication**: Centralized Admin Provisioning (Employee Code + Password + One-Time Activation Codes + Windows quick lock/PIN; NO Google OAuth, NO public self-registration).
- **Security Level 1 (Healthcare Defense-in-Depth)**:
  - Transport: Internal Root CA TLS 1.3 + Certificate Pinning design.
  - Auth: Argon2id password hashing + Ed25519 (EdDSA) short-lived JWT (15m) + device-bound rotating Refresh Tokens + Token Reuse Detection + offline TOTP 2FA support.
  - Storage (Server): Envelope Encryption (AES-256-GCM) + append-only Audit Logs + optional `is_e2ee` secret rooms.
  - Storage (Client): Drift (SQLite + FTS5 Vietnamese normalized search + SQLCipher hook for `sqlite3_multiple_ciphers`) + `hive_ce` (settings/drafts) + `flutter_secure_storage` (keys/tokens).
  - File Safety: Magic Bytes validation + executable blocklist + ClamAV offline scanner container + short-lived member-authorized downloads.

## Stack Decisions
- **Client UI & State**: Flutter (`3.47.7`, Dart `3.13.5`), `hooks_riverpod` v3, `flutter_hooks`, `freezed`, `drift`, `hive_ce`, `go_router`, `flutter_rust_bridge` v2.
- **Client Core & Protocol**: Rust workspace (`crates/shared_protocol`, `crates/client_core`).
- **Backend**: Rust Modular Monolith (`services/server` — Axum 0.8, Tokio, SQLx 0.8 + PostgreSQL 17, Valkey 8, MinIO, LiveKit SFU, coturn, ClamAV, Caddy).

## Conventions
- Keep `flutter_rust_bridge` generated DTOs separate from `freezed` domain models; map in Repositories.
- Use Freezed v3/v4 syntax: `abstract class` for data classes, `sealed class` for unions, Dart 3 `switch` (no `.when()`/`.map()`).
- Use Riverpod v3 syntax: unified `Ref`, `Notifier`/`AsyncNotifier` (no legacy `StateProvider`/`StateNotifierProvider`), guard async state updates with `if (!ref.mounted) return;`.
- Zero external CDN fonts/assets (100% air-gapped safe).
- Medical-grade desktop UI palette: teal `#0F766E`, medical blue `#0369A1`, slate `#0F172A`/`#F8FAFC`, urgent red `#DC2626`. No purple/violet hex codes.
