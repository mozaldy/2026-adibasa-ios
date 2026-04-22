# Source Provenance

## Purpose
This appendix is optional and human-only. It records the original Flutter repo areas that informed the implementation plan. A coding agent executing the native iOS app should not need this file.

Use this appendix only when:

- a human reviewer wants to audit how a planning decision was derived
- a later engineer regains access to the original Flutter repo and wants to verify an edge case
- an implementation question needs to be traced back to the original product behavior

### Observed
- The main planning docs are now written to stand on their own.
- Provenance is still useful for auditability, but it should not sit in the critical path of execution.

### Proposed
- Keep provenance here and keep the main docs execution-focused.
- Ignore this file during normal implementation unless a human explicitly needs it.

### Risks / Unknowns
- If this appendix drifts out of sync with the main docs, the main docs should still remain the source of truth for execution.

## High-Value Original Repo Anchors
| Area | Original Repo Anchors |
| --- | --- |
| App bootstrap and routing | `lib/main.dart`, `lib/routes/app_route.dart`, `lib/features/splash/presentation/screens/splash_screen.dart` |
| Networking and session headers | `lib/core/api/dio_provider.dart`, `lib/core/api/session_interceptor.dart` |
| Notifications and platform services | `lib/core/infrastructure/notification_service.dart`, `lib/core/infrastructure/widget_service.dart` |
| Authentication | `lib/features/authentication/data/datasources/auth_remote_datasource.dart`, `lib/features/authentication/presentation/providers/auth_provider.dart` |
| User/profile identity | `lib/features/progress/presentation/providers/user_provider.dart`, `lib/features/profile/presentation/providers/profile_providers.dart` |
| Lesson content | `lib/features/lesson/data/repositories/lesson_repository_impl.dart`, `lib/features/lesson/presentation/providers/unit_provider.dart` |
| Learn browse UI | `lib/features/lesson/presentation/screens/learning_selection_screen.dart`, `lib/features/lesson/presentation/widgets/learning_selection/**` |
| Challenge engine and UI | `lib/features/lesson/presentation/providers/challenge_game_provider.dart`, `lib/features/lesson/presentation/screens/challenge_screen.dart`, `lib/features/lesson/presentation/logic/challenge_progress_handler.dart` |
| Progress and SRS | `lib/features/progress/data/repositories/progress_repository_impl.dart`, `lib/features/progress/presentation/providers/progress_provider.dart`, `lib/features/lesson/presentation/logic/srs_calculator.dart` |
| Dictionary | `lib/features/dictionary/data/datasources/dictionary_local_datasource.dart`, `lib/features/dictionary/presentation/screens/dictionary_screen.dart` |
| Leaderboard | `lib/features/leaderboard/data/datasources/leaderboard_remote_datasource.dart`, `lib/features/leaderboard/presentation/screens/leaderboard_screen.dart` |
| Chatbot | `lib/features/chatbot/data/datasources/chat_remote_datasource.dart`, `lib/features/chatbot/presentation/providers/chat_providers.dart`, `lib/features/chatbot/presentation/screens/chat_screen.dart`, `lib/features/chatbot/presentation/screens/chat_mini_screen.dart` |
| Persona and profile UI | `lib/features/profile/presentation/screens/profile_screen.dart`, `lib/features/profile/presentation/screens/setting_screen.dart`, `lib/features/profile/presentation/screens/change_persona/**`, `lib/features/profile/presentation/widgets/persona_display.dart` |
| Assets and bundled data | `assets/**`, `data/kamus_jawa_indo.json` |
| Android-specific deferred scope | `android/app/src/main/kotlin/com/adibasa/app/**`, `android/app/google-services.json` |
| iOS gaps in original repo | `lib/firebase_options.dart`, `ios/Runner/AppDelegate.swift`, `ios/Runner/Info.plist` |

### Observed
- The original repo’s most important behavior was concentrated in a relatively small set of files.

### Proposed
- If a human needs to cross-check a behavior later, start with the anchors above instead of reading the whole original repo again.

### Risks / Unknowns
- Some behavior was distributed across providers, widgets, and repositories, so edge-case tracing may still require deeper reading.

## Feature Provenance Map
| Plan Area | Original Repo Anchors |
| --- | --- |
| Onboarding | `lib/features/onboarding/**`, `lib/features/splash/presentation/screens/splash_screen.dart`, `lib/main.dart` |
| Authentication | `lib/features/authentication/**`, `lib/features/profile/presentation/screens/change_password_screen.dart`, `lib/features/profile/presentation/screens/edit_profile_screen.dart` |
| Learning map and unit selection | `lib/features/lesson/presentation/screens/learning_selection_screen.dart`, `lib/features/lesson/presentation/widgets/learning_selection/**`, `lib/features/lesson/presentation/providers/unit_provider.dart` |
| Challenge gameplay and level completion | `lib/features/lesson/presentation/screens/challenge_screen.dart`, `lib/features/lesson/presentation/providers/challenge_game_provider.dart`, `lib/features/lesson/presentation/logic/**`, `lib/features/lesson/presentation/screens/level_complete_screen.dart` |
| Dictionary | `lib/features/dictionary/**`, `data/kamus_jawa_indo.json` |
| Leaderboard | `lib/features/leaderboard/**`, `lib/features/progress/presentation/providers/user_provider.dart`, `lib/features/progress/presentation/providers/progress_provider.dart` |
| Chatbot | `lib/features/chatbot/**`, `lib/core/api/session_interceptor.dart` |
| Profile/settings/persona | `lib/features/profile/**`, `lib/features/progress/presentation/providers/progress_provider.dart` |

### Observed
- Each feature plan in the main package was derived from a specific cluster of original repo files.

### Proposed
- Keep this feature-level mapping here rather than repeating source columns in every primary feature doc.

### Risks / Unknowns
- If the original repo changes later, this appendix may need refreshing, but the main docs should still stay execution-ready.
