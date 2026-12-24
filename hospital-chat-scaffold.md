# Hospital Internal Messaging & Calling Scaffold (`bvdkkh-message`)

## Overview
Internal hospital staff messaging and calling application (Zalo-like experience) built for ~2,000 staff running in a **100% air-gapped LAN** environment on a **Linux Docker** backend with a **Flutter + Rust** client targeting **Windows Desktop first** (Android/iOS ready).

## Project Type
**DESKTOP/MOBILE (Flutter + Rust Core) + BACKEND (Rust Modular Monolith + Docker)**

## Tech Stack & Rationale
- **Shared Protocol (`crates/shared_protocol`)**: Rust crate shared between server and client core for DTOs, WebSocket events, role/status enums, envelope payload structs, and Vietnamese text normalization.
- **Client Core (`crates/client_core`)**: Rust library (`cdylib`, `staticlib`, `rlib`) ready for `flutter_rust_bridge` v2 handling AES-256-GCM envelope crypto, streaming SHA-256 file hashing, resumable chunk planning, and pinned-TLS LAN transport configuration.
- **Backend (`services/server`)**: Rust Modular Monolith using `axum 0.8`, `tokio`, `sqlx 0.8` (runtime queries), PostgreSQL 17, Argon2id, Ed25519 tokens, AES-256-GCM envelope encryption, Magic Bytes file validation, and structured audit logging.
- **Flutter Client (`apps/client`)**: Flutter (`3.47.7`) + `hooks_riverpod` v3 + `flutter_hooks` + `freezed` + `drift` (SQLite + FTS5 Vietnamese search) + `hive_ce` (settings/drafts) + `flutter_secure_storage` + `go_router`.
- **Deployment (`deploy/`)**: Air-gapped Docker Compose (`caddy`, `server`, `postgres`, `valkey`, `minio`, `livekit`, `coturn`, `clamav`) with offline image export/import, Internal CA generation, and automated backup scripts.

## Security Model (Level 1 — Healthcare Defense-in-Depth)
- Centralized Admin Provisioning (Employee Code + Password + One-Time Activation Codes; **no Google OAuth**, **no open self-registration**).
- TLS 1.3 via Internal Root CA (`caddy`, `auto_https off`) + Certificate Pinning config in Rust core.
- Argon2id passwords, Ed25519 short-lived access tokens (15m), device-bound rotating refresh tokens, reuse detection design, offline TOTP 2FA column ready.
- AES-256-GCM envelope encryption for server-stored message bodies + `is_e2ee` room flag for opt-in secret chats.
- Executable blocklist + magic-bytes check + offline ClamAV container (`CLAMAV_NO_FRESHCLAMD=true`).
- Shift-change local lock/wipe design & Drift SQLCipher hook (`sqlite3_multiple_ciphers`).

## Monorepo Structure
```text
bvdkkh-message/
├── Cargo.toml
├── crates/
│   ├── shared_protocol/
│   └── client_core/
├── services/
│   └── server/
│       ├── migrations/0001_init_hospital_schema.sql
│       └── src/
├── apps/
│   └── client/
│       ├── build.yaml
│       ├── flutter_rust_bridge.yaml
│       └── lib/
│           ├── core/
│           ├── domain/models/
│           ├── data/local/
│           ├── data/remote/
│           ├── data/repositories/
│           └── features/
└── deploy/
    ├── Dockerfile.server
    ├── docker-compose.yml
    ├── .env.example
    ├── caddy/Caddyfile
    ├── livekit/livekit.yaml
    ├── coturn/turnserver.conf
    └── scripts/
```

## Core Database Schema Summary
- `departments` (hierarchical tree `parent_id`)
- `users` (employee code, Argon2id hash, normalized Vietnamese name, role, status, optional TOTP secret)
- `activation_codes` (one-time admin-issued hashed codes with expiry)
- `user_devices` (device-bound refresh token hashes, token family rotation, remote revocation)
- `conversations` (`direct`, `group`, `department`, `secret_e2ee`, `last_seq_id`)
- `conversation_members` (composite PK, role, read cursor, mute, pin)
- `messages` (UUID PK, per-room `seq_id`, idempotent `client_msg_id`, AES-256-GCM ciphertext/nonce/key_version, `search_normalized` GIN trigram index, `is_urgent`, recall support)
- `message_reactions`, `attachments` (SHA-256 dedup + ClamAV `scan_status`), `call_sessions`, `call_participants`, `audit_logs`

## Phased Roadmap
1. **Phase 1.1 (Scaffold)** ✅: Monorepo workspace, core schemas/migrations, crypto/auth/validation modules, air-gapped Docker stack, Flutter Windows offline-first UI shell.
2. **Phase 1.2 + Phase 2 Core (Completed)** ✅:
   - Real **`flutter_rust_bridge` 2.13.0** FFI bindings (`crates/client_core` -> `apps/client/lib/data/remote/frb/`) with LAN HTTP (Internal Root CA pinning), auto-reconnecting WebSocket stream, streaming SHA-256, AES-256-GCM, and Vietnamese search normalization, auto-built & bundled as `client_core.dll` via CMake.
   - Complete **real-time Rust Backend** (`services/server`): `RealtimeHub` multi-device WebSocket fan-out & `ForceLogout`, live presence overlay, dual storage (`Postgres` for prod + `MemoryStore` for zero-dependency dev/E2E tests), envelope-encrypted messages with idempotent retries & per-room `seq_id`, recall, reactions, accent-insensitive Vietnamese search, real HS256 **LiveKit JWT token signing**, bulk Admin Provisioning, reset activation, status suspension, and Audit Logs.
   - Complete **Flutter 4-tab Desktop Client** (`apps/client`): Live API + WebSocket sync draining Drift outbox queue, Messaging (create room, urgent toggle, recall, Vietnamese FTS5 search, draft persistence, `Ctrl+L`/`Ctrl+K`), hierarchical Hospital Org Directory, Calls + floating Incoming/Active Call overlay, and IT Admin Provisioning & Audit Log portal.
3. **Next (Phase 2.2 / Production Rollout)**: LiveKit native WebRTC media SDK rendering (`livekit_client`), MinIO chunked upload + ClamAV scan worker, Windows system tray/toast/screen-capturer/signed auto-updater, `sqlite3_multiple_ciphers` DLL swap, and Redis/Valkey multi-node Pub/Sub.
4. **Phase 3 (Mobile Expansion)**: Build Flutter + Rust core for Android/iOS with local-network / VPN notification strategy.

## Phase X: Verification Checklist
- [x] `cargo test --workspace` passes (**19/19 tests**, including full E2E HTTP + 2 WebSocket clients flow: admin login → dept → provision → single-use activation → refresh rotation → WS fan-out → Vietnamese search → recall → LiveKit HS256 JWT → `ForceLogout` → Audit Logs → refresh reuse revocation)
- [x] `cargo clippy --workspace --all-targets -- -D warnings` passes (zero warnings across `shared_protocol`, `client_core`, `hospital-chat-server`)
- [x] `flutter_rust_bridge_codegen generate` succeeds (`crates/client_core/src/frb_generated.rs` & `apps/client/lib/data/remote/frb/*`)
- [x] `dart run build_runner build` succeeds (20 outputs generated cleanly)
- [x] `flutter analyze` passes (`No issues found!`)
- [x] `flutter test --reporter expanded` passes (**5/5 tests**: Drift atomic outbox/ack/recall/FTS5/shift-logout wipe, Login without Google, 3-pane Workspace, 4-tab Admin/Org/Calls/IncomingCallOverlay)
- [x] `flutter build windows --debug` passes and bundles both `hospital_chat.exe` (`1,030,656` bytes) & `client_core.dll` (`8,747,008` bytes)
- [x] `docker compose -f deploy/docker-compose.yml config --quiet` passes (exit 0)
- [x] No purple/violet hex codes, no hardcoded production secrets, no external CDN/Google URLs

## Verification Date & Notes
- **Date**: 2026-12-24
- **Rust**: `rustc 1.100.1` (`stable-x86_64-pc-windows-msvc`) — ALL PASS
- **FRB Codegen**: `flutter_rust_bridge_codegen 2.13.0` (`C:\Users\HaNguyen\.cargo\bin\flutter_rust_bridge_codegen.exe`) — ALL PASS
- **Flutter**: `3.47.7` (`Dart 3.13.5` at `D:\flutter\bin`, added permanently to User `PATH`) — ALL PASS
- **VS Build Tools 2022**: `Microsoft.VisualStudio.Component.VC.ATL` installed — Windows `.exe` + `client_core.dll` bundle PASS
- **Dev Server Bootstrap Account** (`APP_ENV=development` without `DATABASE_URL`): `ADMIN001` / `Admin#2026!` (never seeded in production).
