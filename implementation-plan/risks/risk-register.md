# Risk Register

## Severity Scale
| Severity | Meaning |
| --- | --- |
| High | Can block implementation or cause major parity/data loss issues |
| Medium | Can delay delivery or create visible feature regressions |
| Low | Important but unlikely to block core parity |

### Observed
- The repo contains enough information to identify the main risk clusters even before implementation starts.

### Proposed
- Use this register during implementation planning and milestone reviews.

### Risks / Unknowns
- Severity may change once live backend artifacts and the separate iOS boilerplate constraints are known.

## Active Risks
| ID | Severity | Risk | Evidence | Mitigation |
| --- | --- | --- | --- | --- |
| R1 | High | iOS Firebase configuration is missing from the repo | `lib/firebase_options.dart`, `ios/Runner/AppDelegate.swift`, no `GoogleService-Info.plist` | Gather iOS Firebase app config before execution; validate bootstrap first |
| R2 | High | Anonymous auth lifecycle can corrupt or orphan user data if implemented incorrectly | `auth_remote_datasource.dart` | Write auth contract tests; validate register/login flows against staging |
| R3 | High | Lesson/progress logical ID mismatch can break unlocks, SRS, and saved progress | lesson/progress repositories and models | Create strong typed native ID helpers; add tests for ID generation and lookup |
| R4 | High | Batch progress update is easy to diverge from Flutter semantics | `challenge_progress_handler.dart`, `progress_repository_impl.dart` | Keep one authoritative native completion path; test payload composition thoroughly |
| R5 | High | Live Firestore document shapes are not available in the repo | lesson/progress/persona code paths | Use tolerant decoders and obtain staging document samples early |
| R6 | Medium | REST `X-Session-Id` behavior is underspecified | `session_interceptor.dart` | Validate chat/leaderboard against staging early and keep header handling centralized |
| R7 | Medium | Persona rendering may be visually inconsistent across features | `persona_display.dart`, remote shirt options | Build one shared renderer and validate it in multiple contexts |
| R8 | Medium | Notification behavior lacks payload/schema documentation | notification service and missing iOS setup | Scope notifications conservatively and require backend payload samples |
| R9 | Medium | HIG adaptations may be challenged as parity regressions | custom nav, popover, mini chat routes | Keep parity matrix current and mark intentional adaptations explicitly |
| R10 | Low | Dormant dependencies or dead code may hide previously planned features | `pubspec.yaml`, unused Dart sources | Treat dormant code as non-scope unless backend/product confirms otherwise |

### Observed
- The highest-severity risks are backend contract and auth/progress risks, not general SwiftUI implementation complexity.

### Proposed
- Burn down high-severity risks in Phases 1 through 3 before over-investing in polish.
- Review this register at each milestone boundary.

### Risks / Unknowns
- New risks may emerge when the separate iOS boilerplate project imposes architecture or deployment constraints not visible here.

## Risk Ownership Recommendations
| Risk Cluster | Suggested Owner During Execution |
| --- | --- |
| Firebase/auth bootstrap | platform/infrastructure lead |
| Firestore content/progress contracts | backend-integrated feature lead |
| Challenge engine/SRS | core product logic lead |
| Persona rendering | UI/visual systems lead |
| Notifications/session header behavior | integration lead |

### Observed
- Several risks cross feature boundaries and will not be resolved effectively if everyone assumes someone else owns them.

### Proposed
- Assign explicit owners once the work is moved into the new iOS repo.

### Risks / Unknowns
- Small teams may collapse these roles, but ownership still needs to be explicit.

## Risk Review Triggers
Re-review this register when any of the following happen:

- Firebase project/app configuration changes
- Backend team shares real Firestore or REST samples
- Product reopens widget/update scope for iOS v1
- Design asks for closer Flutter visual cloning on navigation or chat flows
- New lesson/challenge content types are discovered in staging

### Observed
- Several risks depend on external inputs that are absent from the repo today.

### Proposed
- Treat those inputs as decision triggers, not passive context.

### Risks / Unknowns
- If trigger events are missed, outdated planning assumptions can remain in force too long.
