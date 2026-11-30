# Megacine Malaysia

![Architecture](https://img.shields.io/badge/Architecture-Three--Tier%20Cloud--Native-10B981?style=flat-square)
![Backend](https://img.shields.io/badge/Backend-FastAPI%20%7C%20Python%203.11+-0EA5E9?style=flat-square)
![Database](https://img.shields.io/badge/Database-Supabase%20PostgreSQL%2015+%20(3NF)-3ECF8E?style=flat-square)
![Client](https://img.shields.io/badge/Client-Flutter%20(Mobile%20%26%20Desktop)-38BDF8?style=flat-square)
![Admin](https://img.shields.io/badge/Admin%20Portal-HTML5%20%7C%20CSS3%20%7C%20Vanilla%20JS-F59E0B?style=flat-square)
![Course](https://img.shields.io/badge/Course-AMCS2194%20Mini%20Project-6366F1?style=flat-square)

**Megacine Malaysia** is an enterprise-grade, multi-cinema seat reservation, e-ticketing, AI movie concierge, and venue operations platform engineered for the Malaysian theatrical market. Built under the **PulseGate Deep Slate-Obsidian** design system, the monorepo unifies a **Flutter cross-platform customer client**, a **split-pane Admin Web console**, an **asynchronous FastAPI transactional gateway**, and a strictly normalized **15-table 3NF PostgreSQL schema** on Supabase.

---

## 📚 Alignment with AMCS2194 Project Documentation

This repository is structured to align directly with the **AMCS2194 Mini Project Specification (`Megacine Malaysia Project Documentation.pdf`)**, bridging theoretical system modeling with production full-stack implementation:

| Documentation Chapter | Specification Scope | Repository Artifact / Implementation |
|---|---|---|
| **Chapter 1: Project Ideation & Development** | Problem Identification, Solution Brainstorming, Objectives, Cost-Benefit & Impact | Dual-guard anti-oversell engine, multi-cinema RBAC isolation, zero-cost cloud deployment tier (Render + Supabase + UptimeRobot) |
| **Chapter 2.1–2.2: Requirement Specification** | Functional/Non-Functional Reqs, DFD (Context, Level 0, Level 1), UML Activity & Class Diagrams | `Requirement_Specification/` (Mermaid sources & rendered SVGs covering Processes 1.0–6.0 and 15 domain classes) |
| **Chapter 2.3: Database Design** | System ERD, UNF → 1NF → 2NF → 3NF Normalization Proof, Full Data Dictionary | 15 normalized PostgreSQL 15+ tables (`UUID` PKs, `NUMERIC(10,2)` RM monetary constraints, optimistic `version` locking) |
| **Chapter 3: Project Implementation** | Development Environment, **Three-Tier Architecture**, UI Design, Input Validations & Modules | `backend/` (FastAPI), `mobile-app/` (Flutter), `admin-web/` (Static JS Console) |
| **Chapter 4: Software Testing & Validation** | Module-Categorized Software Test Plan, Automated Unit/Integration Tests & Multi-Client UAT | 26 backend `pytest` test cases (`TC-AUTH`, `TC-ADM`, `TC-SEAT`, `TC-PAY`, `TC-REF`, `TC-OPS`) + 5 deterministic Flutter widget tests |

---

## 🎯 Problem Statement & Engineering Objectives

Peak-hour cinema ticketing systems frequently suffer from four structural failures:
1. **Concurrent Seat Overselling**: Double-booking when multiple patrons select the same seat simultaneously.
2. **Zombie Seat Inventory**: Abandoned checkouts locking seats indefinitely when background cron jobs lag.
3. **Auditorium Schedule Collisions**: Overlapping screenings or destructive edits on showtimes that already have paid tickets.
4. **Cross-Branch Data Leakage**: Branch managers inadvertently viewing or modifying schedules/orders belonging to other cinema locations.

**Megacine Malaysia** resolves all four challenges by enforcing **strict three-tier separation** (zero direct client-to-database mutations), **SQL atomic lazy seat-hold reclamation**, **idempotent order creation**, and **cinema-scoped RBAC**.

---

## 🏗️ Three-Tier System Architecture

```mermaid
graph LR
    subgraph Presentation Tier
        A[Flutter Customer App<br/>Android / Windows / Web]
        B[Admin Web Console<br/>HTML5 / CSS3 / Vanilla JS]
    end

    subgraph Application Logic Tier
        C[FastAPI Async Gateway<br/>Auth · Catalog · Booking · RBAC · CineAI]
    end

    subgraph Data & Identity Tier
        D[(Supabase PostgreSQL 15+<br/>15 Tables in 3NF)]
        E[Supabase Auth<br/>ES256 JWKS / OAuth]
        F[UptimeRobot Cron<br/>5-Min Keep-Alive & Hold Cleanup]
    end

    A -->|HTTPS REST + Bearer JWT| C
    B -->|HTTPS REST + Bearer JWT| C
    F -->|X-Cron-Secret| C
    C -->|Async SQLAlchemy + ACID Tx| D
    C -->|JWKS Public Key Verification| E
```

* **Presentation Tier**: Cross-platform Flutter client for moviegoers + zero-dependency Vanilla JS Admin Portal hosted via static delivery.
* **Application Tier**: Python FastAPI modular service enforcing JWT verification (`ES256` via JWKS), lazy user profile upserts, atomic seat locking, idempotency keys, and audit logging.
* **Data Tier**: Supabase PostgreSQL 15+ storing 15 strictly normalized (3NF) tables with foreign-key integrity and state-machine `CHECK` constraints.

---

## ✨ Complete Feature Matrix

### 📱 1. Customer Application (`mobile-app/`)
* **Unified Authentication & Lazy Profile Sync**: Email/password sign-in, sign-up, and Google OAuth backed by Supabase JWT verification and automatic server-side profile synchronization.
* **Explore Hub & Dynamic Venue Filtering**: Spotlight Bento hero banner, search bar, release status filters (`NOW_SHOWING` / `COMING_SOON`), bookmarks, and a real-time **All Locations** selector filtering movies across 4 flagship Malaysian venues.
* **Participating Venues & Exclusive Lineups**: Dedicated cards for 4 landmark cinemas (*Mid Valley City*, *KLCC*, *Tun Razak Exchange*, *IOI Resort City Putrajaya*); tapping any venue opens its configured hall capsules and exclusive screening lineup.
* **Rich Film Details & Verified Trailers**: Displays LPF ratings (`U`, `P12`, `13`, `16`, `18`), runtime, synopsis, a **Credits & Production** card (`Director`, `Cast`, `Studio`), official YouTube trailers, and multi-date showtime selectors.
* **4 Orthogonal Straight Seat-Grid Templates**: High-precision, 100% responsive straight-grid auditorium layouts (*Single Block 7×12*, *Three-Section IMAX/Atmos 4-10-4*, *Premiere Split 6-6 with Cross Aisle*, and *VIP Boutique 2-4-2*) with live `RM` tabular pricing and 1–6 seat per-order validation.
* **5-Minute Atomic Hold & Malaysian RM Checkout**: Reserves seats with a live `05:00` tabular countdown, `Idempotency-Key` protection, localized payment method selection (*Touch 'n Go eWallet*, *FPX Online Banking*, *Credit / Debit Card*), and clean `Pay` settlement in **RM**.
* **Perforated QR E-Tickets & 60-Minute Self-Service Refunds**: Issues one-seat-one-code digital passes (`TKT-XXXXXXXX` with QR payload) and enforces automated self-service refunds up to **60 minutes** prior to screening start.
* **CineAI Movie Concierge**: Context-aware natural-language movie advisor with automatic multi-model fallback and a flush `64dp` bottom navigation bar (`FloatingGlassDock`) engineered for zero keyboard or input overlap.

### 🖥️ 2. Cinema & Platform Admin Console (`admin-web/`)
* **Multi-Cinema RBAC Gate**: Distinguishes `PLATFORM_ADMIN` (global chain visibility) from `CINEMA_ADMIN` (strictly scoped via `user_roles.cinema_id` to authorized venues only).
* **Context-Aware Bento Telemetry & `Ctrl+K` Command Palette**: Top 4 live KPI cards dynamically shift focal highlight and contextual sub-metrics per active module, paired with a global `Ctrl+K` spotlight command launcher.
* **Movies & CineAI Studio Modal**: Centered glass modal dialog featuring top-mounted **CineAI Auto-Fill** (auto-populating synopsis, director, cast, studio, LPF rating, and runtime), live vertical poster thumbnail preview, and multi-filter catalog search.
* **Orthogonal Hall Workbench & Hall Chips**: Split-pane auditorium builder featuring a real-time stage preview (curved emerald-glow `SCREEN`, symmetric dual-side row labels, column ruler, `1 / 0.85` chair aspect ratio, automatic smart aisles such as `4 - 8 - 4`, and live Standard/VIP legend) alongside flex-wrap semantic Hall Chips (`Atmos`, `IMAX`, `Premiere`, `Beanie`, `VIP`) with inline quick-edit.
* **Conflict-Guarded Showtime Dispatcher & Sticky Live Seat Inspector**: 12-column publisher computing estimated hall clearance (`runtime + 15m cleaning buffer`) with live overlap alerts, paired with a sticky split-pane **Live Seat Inspector** displaying real-time occupancy bars and anti-race seat refresh.
* **Cinema-Scoped Orders & Audit Snapshot**: Instant search across order numbers (`MC...`), ticket codes (`TKT-...`), movies, and emails, status quick-pills with live confirmed `RM` totals, no-wrap MYT timestamps, and a right-hand **Order Snapshot Inspector** with 60-minute refund eligibility status and one-click jump to the corresponding showtime seat map.

---

## 🛡️ Database Design (3NF) & Anti-Oversell Mechanics

### Core 15-Table 3NF Schema Domains
* **Identity & RBAC**: `users`, `roles`, `user_roles`
* **Venue & Catalog**: `cinemas`, `auditoriums`, `seats`, `movies`, `showtimes`, `showtime_seats`
* **Transactional & Fulfillment**: `orders`, `order_items`, `payments`, `tickets`, `refunds`
* **Compliance & Governance**: `audit_logs`

### Dual-Guard Seat Concurrency Control
1. **Primary Guard — SQL Atomic Lazy Reclamation**: During `POST /api/v1/orders`, seats are locked in a single ACID transaction only where `status = 'AVAILABLE'` **or** `(status = 'HELD' AND hold_expires_at < NOW())`, atomically incrementing `version` and setting a **300-second (5-minute)** hold window. If affected rows `< requested seats`, the transaction immediately rolls back and returns `409 Conflict`.
2. **Secondary Guard — Read-Time Projection & Cron Sweep**: `GET /api/v1/showtimes/{id}/seats` dynamically projects expired holds as selectable, while a `CRON_SECRET`-authenticated endpoint sweeps stale `PENDING_PAYMENT` orders into `EXPIRED` every 5 minutes.

---

## 📂 Repository Structure

```text
Megacine_Malaysia/
├── backend/                     # FastAPI application tier (Python 3.11+)
│   ├── app/
│   │   ├── api/v1/              # REST routers (auth, catalog, orders, admin, ai, ops)
│   │   ├── core/                # Config, JWT ES256 JWKS security, DB session
│   │   ├── models/              # SQLAlchemy ORM entities (15 tables in 3NF)
│   │   ├── schemas/             # Pydantic v2 request/response DTOs
│   │   ├── services/            # Transactional booking, refund & admin business logic
│   │   └── main.py              # FastAPI app entry, CORS & /admin static mount
│   ├── scripts/                 # Admin promotion & database utility scripts
│   └── tests/                   # Automated Pytest verification suite
├── admin-web/                   # Cinema & Platform Admin Web Console
│   ├── index.html               # Split-pane workbench, studio modal & command palette
│   ├── styles.css               # PulseGate Deep Slate-Obsidian glass stylesheet
│   ├── app.js                   # State, RBAC UI logic, smart-aisle stage & API client
│   └── config.js                # API base URL & Supabase public client config
├── mobile-app/                  # Flutter Cross-Platform Customer Client
│   ├── lib/
│   │   ├── config/              # Environment & API endpoint configuration
│   │   ├── models/              # Strongly-typed Dart domain models
│   │   ├── screens/             # 13 customer screens (Explore, Venues, SeatMap, Checkout, CineAI...)
│   │   ├── services/            # HTTP API client & OAuth helper
│   │   ├── theme/               # PulseGate color, typography & radius tokens
│   │   └── widgets/             # FloatingGlassDock, PerforatedCinemaPass, SpotlightBentoHero
│   └── test/                    # Deterministic Flutter widget regression tests
└── Requirement_Specification/   # DFD (Context, L0, L1), ERD & UML diagrams (Mermaid + SVG)
```

---

## 🚀 Getting Started

### 1. Backend API & Admin Web (`backend/` & `admin-web/`)

```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

Configure `backend/.env` with your Supabase PostgreSQL connection string (`DATABASE_URL`), `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `CRON_SECRET`, and AI API key, then launch the server:

```bash
uvicorn app.main:app --reload --port 8000
```

* **OpenAPI Swagger UI**: `http://127.0.0.1:8000/docs`
* **Admin Web Console**: `http://127.0.0.1:8000/admin/`

### 2. Flutter Customer App (`mobile-app/`)

```bash
cd mobile-app
flutter pub get
flutter run -d windows   # or -d chrome / Android emulator / physical device
```

To build a release Android APK for submission or device testing:

```bash
flutter build apk --release
```

---

## 🧪 Quality Gates & Automated Testing

```bash
# 1. Backend syntax & automated test suite (26 module-categorized cases)
cd backend
python -m py_compile app/main.py
pytest

# 2. Admin Web JavaScript syntax verification
node --check ../admin-web/app.js

# 3. Flutter static analysis & widget test suite
cd ../mobile-app
flutter analyze
flutter test
```

---

## 📄 Academic Notice

Developed for **AMCS2194 Mini Project** — demonstrating enterprise three-tier software engineering, relational 3NF schema governance, high-concurrency transactional safety, and cross-platform UI/UX craftsmanship.
