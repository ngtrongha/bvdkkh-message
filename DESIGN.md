---
version: alpha
name: BVDKKH Message — Khanh Hoa General Hospital
description: Visual language and design tokens for BVDKKH Message, an air-gapped internal hospital messaging and calling desktop application inspired by the official Khanh Hoa General Hospital emblem.
colors:
  primary: "#174595"
  primary-hover: "#113575"
  primary-soft: "#EAF0FA"
  rail-navy: "#0E2346"
  rail-active: "#174595"
  leaf-green: "#4FA32E"
  leaf-green-ink: "#2B6E1A"
  leaf-green-soft: "#EDF7E8"
  leaf-green-border: "#CBE6C0"
  crimson-urgent: "#C61D23"
  crimson-soft: "#FCECEC"
  crimson-border: "#F5C2C4"
  amber-duty: "#C97A12"
  amber-duty-ink: "#9A5B0B"
  amber-soft: "#FDF3E7"
  amber-border: "#F2D5AE"
  canvas: "#F4F7FB"
  surface: "#FFFFFF"
  surface-subtle: "#EBF1F8"
  border: "#DCE4F0"
  ink-primary: "#0F172A"
  ink-secondary: "#475569"
  ink-muted: "#64748B"
  dark-canvas: "#0D1117"
  dark-surface: "#141A24"
  dark-surface-subtle: "#1C2432"
  dark-border: "#263042"
  dark-ink-primary: "#EEF2F7"
  dark-ink-secondary: "#A8B3C5"
  dark-ink-muted: "#7D8A9E"
  dark-primary: "#60A5FA"
  dark-primary-soft: "#1A2B45"
  on-primary: "#FFFFFF"
  on-rail: "#E2E8F0"
  on-rail-muted: "#94A3B8"
typography:
  display-lg:
    fontFamily: "Segoe UI"
    fontSize: 32px
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: -0.5px
  headline-lg:
    fontFamily: "Segoe UI"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: -0.5px
  headline-md:
    fontFamily: "Segoe UI"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 1.3
  title-sm:
    fontFamily: "Segoe UI"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 1.35
  body-md:
    fontFamily: "Segoe UI"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 1.45
  body-sm:
    fontFamily: "Segoe UI"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 1.4
  label-md:
    fontFamily: "Segoe UI"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 1.3
  label-xs:
    fontFamily: "Segoe UI"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 1.25
motion:
  curve: "cubic-bezier(0.22, 1, 0.36, 1)"
  fast: "160ms"
  normal: "220ms"
  entrance: "360ms"
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 20px
  2xl: 24px
  3xl: 32px
  4xl: 48px
rounded:
  xs: 4px
  sm: 6px
  md: 8px
  lg: 12px
  xl: 16px
  full: 999px
components:
  nav-rail:
    backgroundColor: "{colors.rail-navy}"
    width: 72px
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.md}"
    padding: 12px
  button-urgent:
    backgroundColor: "{colors.crimson-urgent}"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.md}"
    padding: 12px
  card-surface:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.lg}"
    padding: 16px
  urgent-message-card:
    backgroundColor: "{colors.crimson-soft}"
    textColor: "{colors.ink-primary}"
    rounded: "{rounded.lg}"
    padding: 12px
---

# BVDKKH Message — Bệnh viện Đa khoa Khánh Hòa

## Direction (Unslop 5-Line Brief)
- **Product.** Air-gapped internal messaging, calling, and staff provisioning desktop workspace for 2,000 employees of Khanh Hoa General Hospital.
- **Character.** Institutional, composed, rapid, clinically legible.
- **World.** Morning coastal hospital corridor in Nha Trang — crisp white linens, ocean royal blue glass, healing leaf green courtyard, and clear red emergency signage.
- **Moments.** The official hospital emblem/app icon carrying the three-color identity (Ocean Blue swallow, Leaf Green sail, Crimson Asclepius disc) and the Crimson Urgent Consultation (`[KHẨN]`) message alert card.
- **Signature.** Desktop keycap shortcut hints (`Ctrl+K`, `Ctrl+L`) paired with an 8px shift-presence dot (`Đang trực`, `Trực tuyến`, `Ngoại tuyến`).

## Overview
BVDKKH Message replaces noisy consumer chat apps with a calm, high-contrast clinical desktop workspace designed for doctors, nurses, and IT administrators working long shifts across hospital wards on shared Windows PCs. Chrome stays quiet and neutral so clinical alerts, urgent consultations, and patient-safety messages read instantaneously.

## Colors
- **Primary — Ocean Royal Blue (`#174595`):** Drawn from the gliding swallow and wave in the Khanh Hoa General Hospital seal. Used strictly for primary buttons, active rail/room selection, and outgoing message bubbles. Hover/pressed uses `#113575`; selected row tint uses `#EAF0FA`.
- **Rail Deep Navy (`#0E2346`):** Anchors the 72px left navigation rail, the lock screen backdrop, and the brand panel of the login screen.
- **Healing Leaf Green (`#4FA32E`):** Drawn from the emblem's sail. Reserved for online presence, active LAN connection status, and account activation confirmation.
- **Medical Crimson (`#C61D23`):** Drawn from the emblem's Asclepius disc. Reserved exclusively for Urgent Consultation (`[KHẨN]`) alerts, call hang-up/decline actions, and account suspension warnings.
- **On-Duty Amber (`#C97A12`):** Indicates staff currently on active ward shift (`Đang trực ca`) or offline preview mode.
- **Neutral Ramp (Light):** Cool clinical neutrals — canvas `#F4F7FB`, card surface `#FFFFFF`, subtle fill `#EBF1F8`, hairline borders `#DCE4F0`, primary ink `#0F172A`, secondary ink `#475569`, muted ink `#64748B`.
- **Neutral Ramp (Dark — Night Shift):** Calm Ink-Graphite neutrals — canvas `#0D1117`, card surface `#141A24`, subtle fill `#1C2432`, hairline borders `#263042`, primary ink `#EEF2F7`, secondary ink `#A8B3C5`, muted ink `#7D8A9E`, primary accent `#60A5FA` with `#1A2B45` soft fill. Deep Navy `#0E2346` stays reserved for the `72px` navigation rail and Login brand panel.
- **Accessible Semantic Ink:** Text labels for green/amber states use `#2B6E1A` (`leaf-green-ink`) and `#9A5B0B` (`amber-duty-ink`) on Light surfaces so contrast exceeds `4.5:1`, while `8px` dots use `#4FA32E` / `#C97A12`.

## Typography
Uses system-installed **Segoe UI** on Windows (zero external CDN font requests for 100% air-gapped reliability). Scale is locked to `11, 12, 13, 14, 16, 20, 28, 32` px. Weights stay strictly in `400` (regular), `500` (medium), and `600` (semibold). `letter-spacing: 0` on all text under `24px`; `-0.5px` only on `28px`/`32px` display titles. All employee codes, unread counts, device counters, percentages, and timestamps use `tabular-nums`. Sentence case is used across all labels and headings.

## Layout
- **4px Grid:** Every padding, gap, icon box, and height snaps to multiples of `4px`.
- **Login Screen (`1440×900`):** Asymmetric split — left institutional navy panel (`#0E2346`) holding the official hospital seal, tricolor accent rule, and air-gapped security posture; right neutral panel (`canvas`) holding the centered 440px form card with Employee Code / Activation tabs and LAN server footer.
- **Main Workspace (`1440×900`):**
  1. Left navigation rail: fixed `72px` (`#0E2346`) with app logo, 4 module tabs (`Tin nhắn`, `Danh bạ Khoa/Phòng`, `Cuộc gọi`, `Quản trị CNTT`), and bottom settings/lock/shift-logout actions.
  2. Secondary list pane (Chat & Directory): fixed `320px` (`surface`) with search bar (`Ctrl+K` keycap), `8px`-radius filter chips, uniform rows, and LAN/Rust engine status bar.
  3. Active thread: fluid center column (`canvas`) with `64px` header, scrollable message list, and `72px` composer with urgent toggle.
  4. Collapsible room details drawer: `280px` (`surface`) on wide desktop viewports showing encryption protocol, department context, and keyboard shortcuts.

## Elevation & Depth
Depth relies on tonal surface steps (`surface` cards over `canvas`) and `1px` hairlines (`border`) rather than heavy drop shadows. Only floating call overlays and dialogs use a soft neutral shadow for separation. No colored glows, no hue gradients, no radial washes.

## Shapes & Motion
- App icon & brand emblem containers: nested rounded squares (`16px` outer − `4px` pad = `12px` inner).
- Interactive buttons, inputs, and filter chips: `8px` radius.
- Metadata / status / permission tags: `6px` radius.
- Keycaps: `4px` radius.
- Cards, dialogs, and message bubbles: `12px`–`16px` radius.
- Unread numeric badges: capsule (`999px`) reserved strictly for compact counters.
- Motion: single ease-out curve `cubic-bezier(0.22, 1, 0.36, 1)` (`160ms` fast, `220ms` normal, `360ms` entrance). No pulsing halos or shimmer loops.

## Components
- **HospitalAppLogo:** Rounded-square app icon generated from the official Khanh Hoa General Hospital emblem (`assets/images/app_logo.png`).
- **HospitalOfficialSeal:** Official round hospital seal (`assets/images/hospital_emblem.png`) used strictly on the Login brand header and Admin identity card.
- **KeycapBadge:** Quiet bordered keyboard shortcut tag (`Ctrl+K`, `Ctrl+L`) in `#EBF1F8`.
- **ShiftPresenceBadge:** 8px circular dot (`#4FA32E` / `#C97A12` / `#C61D23` / `#64748B`) paired with short Vietnamese status label.
- **Urgent Consultation Card (`[KHẨN]`):** Light crimson tint (`#FCECEC`) with `3px` solid `#C61D23` left accent border and crisp `#F5C2C4` hairline outline.

## Do's and Don'ts
- **Do** keep chrome neutral so `#174595`, `#4FA32E`, and `#C61D23` retain instant clinical meaning.
- **Do** use sentence case, concise Vietnamese labels, and zero exclamation marks in UI copy.
- **Do** maintain WCAG AA contrast (`>= 4.5:1`) for all text and interactive controls.
- **Don't** use purple, violet, neon gradients, radial color blobs, or sparkle decorations.
- **Don't** use emoji as UI icons — use crisp uniform vector outline icons.
- **Don't** load external CDN fonts, Google OAuth buttons, or public registration flows.
