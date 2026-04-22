# 00. Current Flutter Baseline

## Repository Shape
The repository is a single Flutter application with the following primary areas:

| Area | Observed Path | Notes |
| --- | --- | --- |
| App entry | `lib/main.dart` | Firebase init, FCM permission/bootstrap, portrait lock, SharedPreferences bootstrap, Riverpod root, router app shell. |
| Routing | `lib/routes/app_route.dart` | AutoRoute root stack plus nested tab shell. |
| Shared infrastructure | `lib/core/**` | API client, session header handling, connectivity, notifications, widget service, failures. |
| Shared UI/theme | `lib/shared/**` | Theme, semantic colors, validators, buttons, dialogs, error/loading widgets. |
| Product features | `lib/features/**` | 10 feature areas. |
| Assets | `assets/**` | Images, SVGs, audio, map art, crowns, stars. |
| Local data | `data/kamus_jawa_indo.json` | Dictionary content file. |
| Android native code | `android/app/**` | Firebase config, widget provider, update/plugin dependencies. |
| iOS runner | `ios/Runner/**` | Default Flutter runner, no Adibasa-specific native implementation. |

Feature folder counts:

| Feature | File Count |
| --- | ---: |
| `lib/features/authentication` | 22 |
| `lib/features/chatbot` | 20 |
| `lib/features/dictionary` | 14 |
| `lib/features/leaderboard` | 14 |
| `lib/features/lesson` | 57 |
| `lib/features/navigation` | 2 |
| `lib/features/onboarding` | 13 |
| `lib/features/profile` | 32 |
| `lib/features/progress` | 21 |
| `lib/features/splash` | 1 |

Additional repo counts:

| Area | File Count |
| --- | ---: |
| `lib/core` | 11 |
| `lib/shared` | 25 |
| `lib/routes` | 2 |

### Observed
- The repo is feature-organized, but not modularized as separate packages.
- `lib/features/lesson/**` is the most complex area and is split from persistence in `lib/features/progress/**`.
- The iOS directory contains only the default Flutter runner shell and assets; native iOS product logic does not exist yet.

### Proposed
- Use the feature split as the conceptual migration map for native Swift modules.
- Treat lessons/progress and auth/profile as two paired subsystems during the iOS rewrite.
- Keep the current repo structure as the analysis source of truth, but do not mirror it one-to-one in Swift file naming.

### Risks / Unknowns
- Some responsibilities are duplicated across features, especially auth state vs profile state and lesson state vs progress state.
- The repo is not package-isolated, so cross-feature imports may hide coupling that must be made explicit in the iOS version.

## Dependency And Runtime Inventory
Observed `pubspec.yaml` runtime dependencies:

| Dependency | Observed Usage |
| --- | --- |
| `firebase_core` | `lib/main.dart` initializes Firebase. |
| `firebase_auth` | Authentication and current-user state in `features/authentication/**` and `features/progress/presentation/providers/user_provider.dart`. |
| `cloud_firestore` | Lessons, users, progress, persona clothes. |
| `firebase_messaging` | Permission request, token attempt, cold-start message handling in `lib/main.dart` and `lib/core/infrastructure/notification_service.dart`. |
| `flutter_riverpod` / `riverpod` / `riverpod_annotation` | Primary state-management model throughout the app. |
| `auto_route` | Router and nested tab shell. |
| `shared_preferences` | Onboarding completion flag plus app bootstrap read. |
| `dio` | REST calls for leaderboard/chat; request interceptor injects Firebase token and session ID. |
| `connectivity_plus` | Connectivity checks and banner. |
| `cached_network_image` | Chat character images and remote persona clothing images. |
| `flutter_svg` | Persona rendering, stars, streaks, crowns, badges. |
| `audioplayers` | Challenge feedback sounds and level-complete star sounds. |
| `confetti` | Level-complete celebration. |
| `scrollable_positioned_list` | Dictionary alphabet jump behavior. |
| `popover` | Lesson start popover. |
| `loading_animation_widget` | Shared spinner and typing indicator. |
| `rxdart` | Profile repository stream composition. |
| `dartz` / `equatable` | Domain/result patterns and value equality. |
| `google_fonts` | PT Serif + Nunito theme typography. |
| `in_app_update` | Splash update check; Android oriented. |

Dependencies present but not materially used in Dart source:

| Dependency | Status |
| --- | --- |
| `google_generative_ai` | Declared, but no usage found in `lib/**`. |
| `url_launcher` | Declared, but no usage found in `lib/**`. |
| `home_widget` | Declared and Android native code extends `HomeWidgetProvider`, but Dart code uses a direct `MethodChannel` instead of the package API. |

### Observed
- The app is not backend-agnostic. It depends directly on Firebase and a production REST API base URL hardcoded in `lib/core/api/dio_provider.dart`.
- The package list overstates the live runtime surface because some dependencies appear dormant.
- Firestore is used for both content and user state, while REST is used for leaderboard/chat.

### Proposed
- The native iOS plan should only carry forward dependencies that support observed behavior.
- Treat dormant dependencies as non-scope unless backend/product evidence later proves otherwise.
- Recreate only the needed platform equivalents: Firebase SDKs, networking, image loading/caching, audio, and notification support.

### Risks / Unknowns
- Dormant dependencies may reflect partially shipped work rather than dead code.
- If the backend expects a session concept beyond what the app currently exposes, `X-Session-Id` handling must remain in scope.

## Assets, Local Data, And Generated Files
Observed asset inventory:

| Type | Count | Notes |
| --- | ---: | --- |
| `png` | 22 | Main illustrations, persona heads/bodies, launcher/icon art, map art, result art. |
| `svg` | 12 | Stars, streak icon, crowns, persona clothing bases, badges. |
| `jpg` | 3 | Map backgrounds and chat minimize icon. |
| `mp3` | 2 | Correct and wrong answer sounds. |

Observed local data:

| Path | Notes |
| --- | --- |
| `data/kamus_jawa_indo.json` | 11,330 lines; local dictionary dataset containing `word`, `definition`, `labels`, `example_sentence`. |

Observed generated files:

| Path | Generator Type |
| --- | --- |
| `lib/routes/app_route.gr.dart` | AutoRoute generated routes |
| `lib/core/providers/connectivity_provider.g.dart` | Riverpod codegen |
| `lib/features/onboarding/presentation/providers/onboarding_provider.g.dart` | Riverpod codegen |
| `lib/features/lesson/presentation/providers/matching_card_provider.g.dart` | Riverpod codegen |
| `test/**.mocks.dart` | Mockito generated mocks |

Observed likely low-trust or non-authoritative source files:

| Path | Reason |
| --- | --- |
| `lib/features/lesson/domain/models/level.dart` | Not referenced by the active lesson flow. |
| `lib/features/lesson/presentation/logic/challenge_state_manager.dart` | Defined but not used by `ChallengeScreen`. |
| `lib/features/profile/data/models/profile_model.dart` | Exists, but the active profile flow builds directly from repositories/entities. |

### Observed
- Assets are product-critical. The persona system and learning flow depend on image layering and branded illustrations.
- The dictionary is local-first and not fetched from backend APIs.
- Generated files are present but should not drive the native design directly.

### Proposed
- Preserve the local dictionary model in the native app as a bundled resource.
- Preserve the branded asset vocabulary, but use iOS-native presentation structures around it.
- Reconstruct the router, providers, and mocks conceptually; do not translate generated Dart files mechanically.

### Risks / Unknowns
- Some SVG and layered asset behavior may require careful rasterization or rendering strategy in SwiftUI.
- Remote persona clothing URLs from Firestore may not match asset assumptions in a future iOS renderer.

## Verified Commands And Current Repo Status
Verified in this repo:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found. |
| `flutter test` | All existing tests passed. |

Observed current test coverage:

| Area | Coverage Status |
| --- | --- |
| Chatbot datasource/repository/use cases | Covered |
| Dictionary datasource/repository/use cases | Covered |
| Onboarding | No tests found |
| Authentication | No tests found |
| Lessons/progress/SRS | No tests found |
| Leaderboard | No tests found |
| Profile/persona | No tests found |
| Navigation shell | No tests found |

Observed repo status after analysis:

- `git status --short` showed only `?? .codex`
- Flutter commands produced `.dart_tool` and `build` directories in the workspace during verification

### Observed
- Static analysis is currently clean, which makes the existing codebase a stable source for behavior extraction.
- The automated test baseline is narrow and does not protect the highest-risk migration areas.
- The repo itself does not provide a native iOS verification baseline because the iOS app does not exist yet.

### Proposed
- Use the passing analyzer and tests as a repository health signal only, not as proof of full product correctness.
- Build much stronger native tests around lesson/progress/auth flows than the Flutter repo currently has.
- Record the lack of deep Flutter test coverage as a migration risk, not as an excuse to weaken the iOS plan.

### Risks / Unknowns
- Analyzer cleanliness does not mean business parity is safe; critical unlock/SRS/auth behavior remains mostly untested in Flutter.
- Backend regressions may exist even if current Flutter tests remain green.

## Migration-Relevant Findings
High-signal repo facts that matter most for the iOS rewrite:

1. Bootstrap is anonymous-first, not login-first.
2. The app uses both Firebase Auth/Firestore and REST APIs.
3. The learning flow uses logical IDs (`section/unit/lesson`) and challenge IDs (`logicalLessonId-order`) that drive progress and SRS.
4. Persona rendering is a layered composition, not a single avatar image.
5. Widget/update behavior is Android-specific and should not drive iOS v1 scope.
6. The current app is materially light-theme-only, but the iOS rewrite should be dark-mode ready.
7. Notification handling is only partially implemented and currently routes to splash.

### Observed
- The most important parity logic is not in widgets; it is in repositories, providers, and helper logic under `lib/features/lesson/**`, `lib/features/progress/**`, `lib/features/authentication/**`, and `lib/core/api/**`.
- The README understates the real product complexity by describing the app as if it were mostly local and Android-only.

### Proposed
- Prioritize backend contract fidelity and progression rules over visual cloning.
- Use these findings to drive the roadmap order: bootstrap, learning/progress, auth/profile, then secondary features.

### Risks / Unknowns
- Any mismatch in logical ID generation or progress serialization will silently break parity.
- Missing iOS Firebase configuration is a hard blocker for implementation, though not for planning.
