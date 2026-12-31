# Changelog

All notable changes to OctetPulse will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.3] - 2026-12-31

### Added
- **Push-to-Talk (PTT) Walkie-Talkie Channel Protocol (Sprint 8)**:
  - Implemented dedicated half-duplex Push-to-Talk radio architecture (`PttChannel`, `PttFloorLock`, `PttQueueEntry`, `PttTalkSpurtLog`).
  - Built deterministic `PttArbitrator` enforcing single-speaker floor exclusivity, priority-FIFO arbitration queue ordering, max queue depth guards, 30s talk-spurt TTL auto-release, and emergency override preemption.
  - Upgraded SQLite database (`AppDatabase` v9) with `ptt_channels` and `ptt_talk_spurt_logs` tables, pre-seeded with `Gulberg Dispatch` (446.025 MHz), `DHA Operations` (446.075 MHz), and `Emergency Response` (446.150 MHz).
  - Implemented `PttBloc` with automatic floor lock release on channel switch, real-time low-latency talk-spurt waveform driver, peer TX simulation, and SQLite audit logging.
  - Integrated `PttChannelView` into `VoipHubView` (`Directory & Channels` segmented switcher) with dual tap-latch and hold-to-talk PTT button, visual talk-spurt equalizer, TTL countdown bar, arbitration queue panel, and 800x360 landscape two-pane layout.
  - Added 19 automated unit, BLoC, and widget tests covering floor locks, releases, queue arbitration, emergency preemption, channel switching, TTL expiry, and landscape overflow safety.

## [1.0.2] - 2026-12-16

### Added
- **Offline Route Optimization & Multi-Stop Dispatch Waypoints (Sprint 7)**:
  - Implemented offline Dijkstra shortest-path arterial road network solver and Nearest-Neighbor + 2-Opt TSP heuristic optimizer (`RouteOptimizer`) for multi-client field dispatch visits.
  - Added automated calculations for optimal tour distance, distance saved, transit drive time, mission duration, fuel burn estimate (L), fuel cost (USD), and per-stop cumulative predicted ETAs.
  - Added optional SLA priority tiering (`Critical` -> `High` -> `Standard`) while optimizing within priority bands.
  - Upgraded SQLite database (`AppDatabase` v8) with persistent `dispatch_waypoints` ledger and pre-seeded multi-stop routes across Lahore tech corridors.
  - Added numbered waypoint markers (`1`, `2`, `3`...), interactive completion toggles, optimized TSP/Dijkstra polylines on OpenStreetMap (`flutter_map`), and validated `AddWaypointModal` bottom sheet.
  - Added comprehensive unit, BLoC, and widget tests verifying Dijkstra optimality, TSP 2-Opt distance ordering accuracy, fuel/ETA math, and 800x360 landscape layout safety.

## [1.0.1] - 2026-11-18

### Added
- **Biometric Facial Liveness & Anti-Spoofing Verification (Sprint 6)**:
  - Interactive optical viewfinder HUD simulator with facial oval reticle and pulsing scan animation.
  - Randomized multi-step action sequence challenge (`blink`, `smile`, `nod`, `turnHead`) to prevent photo/screen replay spoofing.
  - Real-time ambient lux sensor simulation with automatic low-light detection (< 20 lux threshold).
  - Supervisor Authorization PIN fallback override (`1234`) for harsh low-light optical conditions.
  - Cryptographic SHA-256 attestation generation pairing challenge ID, employee ID, action sequence, timestamp, and salt.
  - SQLite database migration (v7) adding `livenessAttestationHash`, `isBiometricallyVerified`, and `livenessLuxLevel` to the `attendance` table.
  - Verified biometric shield badge and anti-spoofing status on shift operations cockpit.
  - Comprehensive unit and widget tests covering challenge sequences, cryptographic hashing, supervisor PIN fallback, and 800x360 landscape safety.

## [1.0.0] - 2026-11-18

### Added
- Initial enterprise workforce management release:
  - Geofenced attendance tracking with polygon campus boundaries.
  - Enterprise VoIP communication suite with encrypted recording vault.
  - Shift swap peer-to-peer exchange engine.
  - Automated payroll ledger and tax jurisdiction payslip breakdown.
  - Offline-first SQLite persistence and Material 3 adaptive UI.
