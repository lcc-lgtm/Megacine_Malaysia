# Megacine Malaysia - A multi-cinema seat reservation, E-Ticketing and venue operations platform

[![Architecture](https://img.shields.io/badge/Architecture-Three--Tier%20Cloud--Native-10B981?style=flat-square)](#4-system-architecture)
[![Backend](https://img.shields.io/badge/Backend-FastAPI%20%7C%20Python%203.11+-0EA5E9?style=flat-square)](#4-system-architecture)
[![Database](https://img.shields.io/badge/Database-Supabase%20PostgreSQL%2015+%20(3NF)-3ECF8E?style=flat-square)](#6-relational-database-design-and-concurrency-control)
[![Client](https://img.shields.io/badge/Client-Flutter%20Cross--Platform-38BDF8?style=flat-square)](#51-customer-cross-platform-application-mobile-app)
[![Admin](https://img.shields.io/badge/Admin%20Console-HTML5%20%7C%20CSS3%20%7C%20Vanilla%20JS-F59E0B?style=flat-square)](#52-cinema-and-platform-administration-console-admin-web)
[![Specification](https://img.shields.io/badge/Specification-AMCS2194%20Mini%20Project-6366F1?style=flat-square)](#2-traceability-to-project-documentation)

---

## 1. Abstract

**Megacine Malaysia** is a cloud-native, multi-cinema seat reservation, digital ticketing, AI-assisted film discovery, and theatrical operations management system designed for the Malaysian cinema ecosystem. Developed in strict accordance with the **AMCS2194 Mini Project** software engineering specification, the system implements a decoupled **Three-Tier Architecture** comprising:

1. **Presentation Tier**: A cross-platform **Flutter** customer application (Android, Windows, Web) and a zero-dependency **HTML5 / CSS3 / Vanilla JavaScript** administrative console unified under the *PulseGate Deep Slate-Obsidian* design system.
2. **Application Logic Tier**: An asynchronous **Python FastAPI** transactional service enforcing JSON Web Token (`ES256` JWKS) authentication, cinema-scoped Role-Based Access Control (RBAC), idempotent order processing, and audit logging.
3. **Data Persistence Tier**: A strictly normalized **Third Normal Form (3NF)** relational database hosted on **Supabase PostgreSQL 15+** across 15 domain tables, protected by optimistic locking and atomic seat-hold reclamation.

---

## 2. Traceability to Project Documentation

This repository is organized to maintain direct, verifiable traceability with **`Megacine Malaysia Project Documentation.pdf`** across all four engineering lifecycle phases:

| Documentation Section | Academic Deliverable Scope | Corresponding Repository Artifacts |
|---|---|---|
| **Chapter 1: Project Ideation and Development** | Problem Identification, Solution Brainstorming, Project Objectives, Cost-Benefit Analysis, and Impact | Dual-guard concurrency engine, multi-cinema RBAC isolation, and zero-cost cloud deployment topology (Render, Supabase, UptimeRobot) |
| **Chapter 2.1 - 2.2: Requirement Specification** | Functional/Non-Functional Requirements, Context DFD, Level 0 DFD (Processes 1.0 - 6.0), Level 1 DFD, Activity Diagram, Sequence Diagram, and UML Class Diagram | `Requirement_Specification/`, `projext-spec/`, and `docs/` (Mermaid `.mmd` definitions and rendered `.svg` specification diagrams) |
| **Chapter 2.3: Database Design** | Entity Relationship Diagram (ERD), UNF -> 1NF -> 2NF -> 3NF Normalization Proof, and Data Dictionary | `backend/app/models/entities.py` (15 PostgreSQL 15+ tables utilizing `UUID` primary keys, `NUMERIC(10,2)` RM currency precision, and `CHECK` state constraints) |
| **Chapter 3: Project Implementation** | Development Environment, Three-Tier Architecture, Master Layout, UI Design, Input Validation, and Core Modules | `backend/` (FastAPI REST API), `mobile-app/` (Flutter Customer Client), and `admin-web/` (Operations Portal) |
| **Chapter 4: Project Testing and Validation** | Software Test Plan, Module-Categorized Test Cases (`TC-AUTH` through `TC-OPS`), Static Analysis, and Multi-Client UAT | `backend/tests/` (26 automated Pytest cases), `mobile-app/test/` (5 deterministic Flutter widget tests), and `scan_emojis.py` |

---

## 3. Problem Statement and Engineering Objectives

Conventional cinema booking platforms exhibit four critical vulnerabilities during peak theatrical releases:

1. **Concurrent Seat Overselling**: Race conditions allowing multiple patrons to lock or purchase identical seats simultaneously.
2. **Abandoned Checkout Deadlocks (Zombie Inventory)**: Unpaid seat holds remaining locked when asynchronous background schedulers experience latency or downtime.
3. **Auditorium Timetable Collisions**: Overlapping screening schedules within the same hall or destructive edits applied to showtimes with confirmed customer tickets.
4. **Cross-Venue Privilege Escalation**: Branch-level administrators viewing or mutating schedules, auditoriums, or financial ledgers belonging to unauthorized cinema locations.

**Engineering Objectives**:
* Guarantee **zero seat overselling** under concurrent load via single-statement SQL atomic updates with optimistic row versioning.
* Eliminate zombie inventory delays by combining **5-minute (`300s`) TTL holds** with read-time state projection and atomic lazy reclamation on write.
* Enforce **15-minute post-screening cleaning buffers**, non-overlapping auditorium schedules, and **60-minute pre-show refund cutoffs**.
* Isolate administrative operations strictly by role (`PLATFORM_ADMIN` vs. cinema-bound `CINEMA_ADMIN`) and record sanitized compliance events in `audit_logs`.

---

## 4. System Architecture

```mermaid
graph LR
    subgraph Presentation Tier
        A[Flutter Customer Client<br/>Mobile and Desktop]
        B[Admin Web Console<br/>HTML5 / CSS3 / Vanilla JS]
    end

    subgraph Application Logic Tier
        C[FastAPI Transactional Gateway<br/>Auth / Catalog / Orders / Admin / CineAI]
    end

    subgraph Data and Identity Tier
        D[(Supabase PostgreSQL 15+<br/>15 Normalized 3NF Tables)]
        E[Supabase Auth Service<br/>ES256 JWKS and OAuth 2.0]
        F[Scheduled Cron Monitor<br/>5-Min Keep-Alive and Hold Sweep]
    end

    A -->|HTTPS REST + Bearer JWT| C
    B -->|HTTPS REST + Bearer JWT| C
    F -->|X-Cron-Secret Header| C
    C -->|Async SQLAlchemy ACID Tx| D
    C -->|JWKS Public Key Validation| E
```

All client applications communicate exclusively with the FastAPI application tier over HTTPS REST endpoints (`/api/v1/*`). Direct client-to-database writes are prohibited, ensuring centralized validation of pricing snapshots, idempotency keys, and RBAC scopes.

---

## 5. Functional Modules and User Interface Architecture

### 5.1 Customer Cross-Platform Application (`mobile-app/`)
* **Authentication and Lazy Profile Upsert**: Supports email/password authentication and Google OAuth; first-time authenticated sessions automatically synchronize user records on the backend without email uniqueness collisions.
* **Explore Hub and Dynamic Location Filtering**: Features a Spotlight Bento hero showcase, keyword search, release lifecycle filters (`NOW_SHOWING`, `COMING_SOON`), bookmarks, and a real-time **All Locations** venue filter across 4 Malaysian flagship cinemas.
* **Participating Venues and Venue-Specific Lineups**: Displays 4 landmark venues (*Mid Valley City*, *KLCC*, *Tun Razak Exchange*, *IOI Resort City Putrajaya*); selecting any cinema navigates to `CinemaMoviesScreen` presenting its 5 configured auditoriums and exclusive screening catalog.
* **Film Metadata, Credits, and Official Trailers**: Presents Malaysian LPF classifications (`U`, `P12`, `13`, `16`, `18`), runtime, clean plot synopses, a structured **Credits & Production** card (`Director`, `Cast`, `Studio`), verified official YouTube trailers, and date-tabbed showtimes.
* **Orthogonal Straight-Grid Seat Selection**: Implements 4 real-world cinema seating templates (*Single Block 7x12*, *Three-Section IMAX/Atmos 4-10-4*, *Premiere Split 6-6 with Cross Aisle*, and *VIP Boutique 2-4-2*) enforcing a 1-to-6 seat limit and real-time **RM** tabular fare calculation.
* **Idempotent Seat Hold and Malaysian RM Checkout**: Locks selected seats for **300 seconds** using client-generated `Idempotency-Key` headers, offering *Touch 'n Go eWallet*, *FPX Online Banking*, and *Credit / Debit Card* options settled strictly in **RM**.
* **Perforated QR E-Tickets and 60-Minute Refund Cutoff**: Generates individual digital passes (`TKT-XXXXXXXX` with verifiable QR payloads) inside `PerforatedCinemaPass` and permits automated self-service refunds up to **60 minutes** before showtime start.
* **CineAI Concierge and Flush Navigation Geometry**: Provides natural-language screening recommendations with multi-model fallback, paired with a fixed `64dp` flush bottom navigation dock (`FloatingGlassDock`) and keyboard-aware input inset handling.

### 5.2 Cinema and Platform Administration Console (`admin-web/`)
* **Role-Scoped Access Gateway**: Restricts portal entry to verified `PLATFORM_ADMIN` and `CINEMA_ADMIN` identities, automatically scoping branch administrators to their assigned `cinema_id`.
* **Context-Aware Bento Telemetry and `Ctrl+K` Command Palette**: Four live top-level KPI cards (`CATALOG`, `SCHEDULE`, `OCCUPANCY`, `FINANCE`) dynamically adjust focal prominence and sub-captions per active module, complemented by a keyboard-driven `Ctrl+K` command launcher.
* **Movie Catalog and CineAI Studio Modal**: Replaces long inline forms with a centered glass modal featuring top-mounted **CineAI Auto-Fill**, live vertical poster thumbnail preview, credits management, and multi-attribute filtering.
* **Orthogonal Auditorium Workbench and Semantic Hall Chips**: Split-pane hall configurator rendering a live geometric stage preview (curved emerald-projection `SCREEN`, symmetric dual-side row labels, monospace column ruler, `1 / 0.85` chair aspect ratio, automatic smart aisles such as `4 - 8 - 4`, and Standard/VIP seat counts) alongside flex-wrap Hall Chips (`IMAX`, `Atmos`, `Premiere`, `Beanie`, `VIP`) with inline quick-edit.
* **Conflict-Guarded Showtime Publisher and Split Seat Inspector**: Compact 12-column scheduler calculating estimated clearance (`movie duration + 15m turnover buffer`) with real-time hall overlap alerts, paired with a sticky right-hand **Live Seat Inspector** featuring occupancy progress bars and sequence-guarded seat refresh.
* **Cinema-Scoped Orders Ledger and Audit Inspector**: Provides instant filtering across order numbers (`MC...`), ticket codes (`TKT-...`), venues, and status pills with live confirmed **RM** totals, non-wrapping MYT timestamps, a right-hand **Order Snapshot Inspector** evaluating 60-minute refund eligibility, and one-click navigation to the associated showtime seat map.

### 5.3 System User Interface Gallery

#### Administration Console (`admin-web/`)

| Figure 1: Orthogonal Auditorium Workbench and Semantic Hall Chips | Figure 2: Conflict-Guarded Showtimes and Sticky Live Seat Inspector |
|---|---|
| ![Figure 1 - Admin Hall Workbench](docs/screenshots/admin_hall_workbench.png) | ![Figure 2 - Admin Live Seat Inspector](docs/screenshots/admin_showtimes_inspector.png) |

#### Customer Application — Discovery, Venues, and AI Concierge (`mobile-app/`)

| Figure 3: Explore Hub and Venue Filter | Figure 4: Participating Venues and Hall Lineups | Figure 5: CineAI Movie Concierge |
|---|---|---|
| ![Figure 3 - Explore Hub](docs/screenshots/mobile_explore.png) | ![Figure 4 - Participating Venues](docs/screenshots/mobile_venues.png) | ![Figure 5 - CineAI Concierge](docs/screenshots/mobile_cineai.png) |

#### Customer Application — Booking Funnel and E-Ticket Fulfillment (`mobile-app/`)

| Figure 6: Film Credits and Showtime Selector | Figure 7: Orthogonal Straight-Grid Seat Matrix | Figure 8: RM Settlement and Perforated QR Pass |
|---|---|---|
| ![Figure 6 - Film Detail](docs/screenshots/mobile_film_detail.png) | ![Figure 7 - Seat Matrix](docs/screenshots/mobile_seat_map.png) | ![Figure 8 - QR E-Ticket](docs/screenshots/mobile_ticket_pass.png) |


---

## 6. Relational Database Design and Concurrency Control

### 6.1 Normalized 15-Table Schema (3NF)
All tables in Supabase PostgreSQL 15+ satisfy **Third Normal Form (3NF)**, separating static physical hall topology (`seats`) from per-screening inventory (`showtime_seats`) and historical financial snapshots (`order_items`):

* **Identity and Access Control**: `users`, `roles`, `user_roles`
* **Venue Topology and Film Catalog**: `cinemas`, `auditoriums`, `seats`, `movies`, `showtimes`, `showtime_seats`
* **Order Lifecycle and Fulfillment**: `orders`, `order_items`, `payments`, `tickets`, `refunds`
* **Operational Governance**: `audit_logs`

### 6.2 Dual-Guard Anti-Oversell Protocol
1. **Atomic Write-Time Lazy Reclamation**: When executing `POST /api/v1/orders`, the transaction attempts an atomic conditional update on `showtime_seats` where `status = 'AVAILABLE'` OR `(status = 'HELD' AND hold_expires_at < NOW())`, incrementing `version` and assigning a new `hold_expires_at = NOW() + INTERVAL '300 seconds'`. If the updated row count does not match the requested seat count, the database immediately rolls back and returns `HTTP 409 Conflict`.
2. **Read-Time Projection and Scheduled Sweep**: `GET /api/v1/showtimes/{id}/seats` projects expired holds as `AVAILABLE` in real time, while an authenticated operational cron endpoint (`POST /api/v1/ops/cleanup-expired-holds`) transitions stale `PENDING_PAYMENT` orders to `EXPIRED` every 5 minutes.

---

## 7. Repository Directory Structure

```text
Megacine_Malaysia/
├── Requirement_Specification/   # System DFDs (Context, L0, L1), ERD, and UML diagrams (.mmd & .svg)
├── projext-spec/                # Project specification snapshots and normalization references
├── docs/                        # Supplementary architecture notes and UI visual assets
├── backend/                     # FastAPI application tier (Python 3.11+)
│   ├── app/
│   │   ├── api/v1/              # Versioned REST routers (auth, catalog, orders, admin, ai, ops)
│   │   ├── core/                # Environment settings, ES256 JWKS verifier, async DB session
│   │   ├── models/              # SQLAlchemy 2.0 ORM models (15 normalized 3NF tables)
│   │   ├── schemas/             # Pydantic v2 request/response DTO contracts
│   │   ├── services/            # ACID booking, refund, schedule overlap, and RBAC services
│   │   └── main.py              # Application entrypoint, CORS policy, and /admin static mount
│   ├── scripts/                 # Administrative role promotion and seeding utilities
│   └── tests/                   # Module-categorized Pytest suite (26 test cases)
├── admin-web/                   # Cinema & Platform Admin Web Console
│   ├── index.html               # Split-pane layout, centered studio modal, and command dialog
│   ├── styles.css               # PulseGate Deep Slate-Obsidian stylesheet
│   ├── app.js                   # State management, smart-aisle renderer, and REST integration
│   └── config.js                # Public runtime endpoint configuration
├── mobile-app/                  # Flutter Cross-Platform Customer Application
│   ├── lib/
│   │   ├── config/              # API base URL and client configuration
│   │   ├── models/              # Immutable domain models and JSON serializers
│   │   ├── screens/             # 13 customer workflow screens
│   │   ├── services/            # HTTP client with idempotency and OAuth helpers
│   │   ├── theme/               # PulseGate design tokens and tabular typography
│   │   └── widgets/             # FloatingGlassDock, PerforatedCinemaPass, SpotlightBentoHero
│   └── test/                    # Deterministic Flutter widget regression tests
├── scan_emojis.py               # Automated repository hygiene script enforcing zero-emoji policy
└── README.md                    # System documentation and setup guide
```

---

## 8. Environment Setup and Execution

### 8.1 Backend Service and Admin Console
```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.\.venv\Scripts\Activate.ps1
# macOS / Linux:
# source .venv/bin/activate

pip install -r requirements.txt
```

Create `backend/.env` with `DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `CRON_SECRET`, and AI provider credentials, then start the server:

```bash
uvicorn app.main:app --reload --port 8000
```

* **OpenAPI Documentation**: `http://127.0.0.1:8000/docs`
* **Admin Web Console**: `http://127.0.0.1:8000/admin/`

### 8.2 Flutter Customer Client
```bash
cd mobile-app
flutter pub get
flutter run -d windows
```

To compile a release Android package:
```bash
flutter build apk --release
```

---

## 9. Verification and Quality Gates

Run the full verification pipeline across all three tiers prior to deployment:

```bash
# 1. Zero-emoji repository hygiene check
python scan_emojis.py

# 2. Backend compilation and 26-case Pytest suite
cd backend
python -m py_compile app/main.py
pytest

# 3. Admin Web JavaScript syntax validation
node --check ../admin-web/app.js

# 4. Flutter static analyzer and widget regression suite
cd ../mobile-app
flutter analyze
flutter test
```

---

## 10. Academic Declaration

Submitted in fulfillment of the **AMCS2194 Mini Project** coursework requirements. All film titles, studio credits, and Malaysian venue names are utilized strictly for academic demonstration of enterprise three-tier software architecture and transactional database systems.
