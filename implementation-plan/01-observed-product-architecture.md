# 01. Observed Product Architecture

## App Bootstrap And Flow Gating
Observed bootstrap sequence from `lib/main.dart` and `lib/features/splash/presentation/screens/splash_screen.dart`:

1. `WidgetsFlutterBinding.ensureInitialized()`
2. `Firebase.initializeApp(...)`
3. `requestPermission()` for messaging
4. `checkInitialMessage(navigatorKey)` for cold-start notification handling
5. `FirebaseMessaging.instance.getToken()` best-effort
6. Firestore local cache enabled with unlimited cache size
7. Portrait orientation lock
8. SharedPreferences bootstrap read for `onboarding_complete`
9. App starts under `ProviderScope`
10. Splash screen runs `initializeAnonymousUserUseCase`
11. Splash checks onboarding status
12. App routes either to onboarding or the main tab shell

Observed shell routes from `lib/routes/app_route.dart`:

| Route | Path | Notes |
| --- | --- | --- |
| Splash | `/` | Initial route |
| Onboarding | `/onboarding` | First-run gate |
| Main wrapper | `/home` | Nested tab shell |
| Learning tab | `/home/units` | Initial tab |
| Dictionary tab | `/home/dictionary` | Tab |
| Leaderboard tab | `/home/leaderboard` | Tab |
| Character selection tab | `/home/chat` | Tab |
| Profile tab | `/home/profile` | Tab |
| Chat conversation | `/chat-conversation` | Standalone full-screen route |
| Chat mini | `/chat-mini` | Alternate chat presentation |
| Challenge | `/challenge` | Lesson gameplay |
| Level complete | `/level-complete` | Lesson summary |
| Login/register/reset/settings/edit/change-password/change-persona | separate top-level routes | Pushed over the main shell |

### Observed
- The app is bootstrapped around user readiness, not around direct content loading.
- Anonymous auth is a foundational product rule, not a fallback.
- The main shell is a five-tab application with many top-level pushed routes layered on top.

### Proposed
- Preserve the bootstrap semantics in iOS: initialize Firebase, ensure anonymous user, then gate onboarding.
- Translate the route graph into a `TabView` plus typed navigation destinations.
- Treat splash as bootstrap logic only; do not preserve a long blocking splash UX beyond what is needed for startup.

### Risks / Unknowns
- Current notification cold-start handling always pushes Splash rather than routing into a feature-specific destination.
- The app-level `navigatorKey` is used only for notification entry, which suggests the notification routing story is incomplete.

## Feature Architecture By Subsystem
Observed feature responsibilities:

| Subsystem | Main Paths | Responsibility |
| --- | --- | --- |
| Onboarding | `lib/features/onboarding/**` | Local first-run pages and completion persistence |
| Authentication | `lib/features/authentication/**` | Anonymous init, email login/register, reset password, profile mutations at auth layer |
| Lessons | `lib/features/lesson/**` | Content loading, unit/lesson browsing, challenge UI, audio, timer, star scoring |
| Progress | `lib/features/progress/**` | Firestore progress serialization, streaks, stars, learned words, SRS |
| Dictionary | `lib/features/dictionary/**` | Local bundled dictionary and learned-word filtering |
| Leaderboard | `lib/features/leaderboard/**` | REST leaderboard by streak/star |
| Chatbot | `lib/features/chatbot/**` | Character listing, AI chat, in-memory sessions, emotion display |
| Profile | `lib/features/profile/**` | Profile view, stats, settings, persona customization |
| Navigation | `lib/features/navigation/**` | Main tab wrapper and custom bottom bar |
| Splash | `lib/features/splash/**` | Startup orchestration and update check |

Observed architectural style:

| Layer | Example Paths | Notes |
| --- | --- | --- |
| Data | `data/datasources`, `data/repositories` | Not every feature has every layer, but the pattern is common. |
| Domain | `domain/entities`, `domain/usecases`, `domain/repositories` | Used heavily for auth, chatbot, dictionary, leaderboard, profile, progress. |
| Presentation | `presentation/screens`, `presentation/widgets`, `presentation/providers` | Riverpod-centric presentation state. |
| Infra/Core | `lib/core/**`, `lib/shared/**` | Cross-cutting infrastructure and UI primitives. |

### Observed
- The repo uses clean-architecture naming conventions, but implementation strictness varies by feature.
- Lessons and progress are logically one product flow but physically split across different feature directories.
- Profile depends on both auth and progress; chatbot depends on auth/user state and shared API/session handling.

### Proposed
- In the native app, keep the domain split explicit instead of allowing hidden cross-feature dependencies.
- Collapse repeated Flutter patterns into shared native abstractions where they are genuinely cross-cutting.
- Keep the feature boundaries user-outcome oriented: onboarding, auth, learning browse, challenge/progress, dictionary, leaderboard, chat, profile.

### Risks / Unknowns
- If the iOS rewrite blindly mirrors Flutter folder boundaries, it may preserve accidental coupling rather than designing intentional native seams.
- Some use-case layers in Flutter are very thin wrappers; the native rewrite should not over-engineer wrappers without value.

## Shared UI, Theming, And Error Patterns
Observed shared UI primitives under `lib/shared/**`:

| Primitive | Path | Usage |
| --- | --- | --- |
| Button | `lib/shared/widgets/app_button.dart` | Core call-to-action styling across app |
| Dialog | `lib/shared/widgets/app_dialog.dart` | Confirmation/error/info bottom-sheet-like dialog |
| Text field | `lib/shared/widgets/app_text_field.dart` | Shared form input wrapper |
| Email/password fields | `lib/shared/widgets/email_filed.dart`, `password_field.dart` | Shared auth/profile form fields |
| Error card/toast | `lib/shared/widgets/app_error_display.dart`, `lib/core/errors/error_display_service.dart` | Overlay and inline error presentation |
| Loading indicator | `lib/shared/widgets/app_loading_indicator.dart` | Shared animated spinner |
| Connectivity banner | `lib/shared/widgets/connecitvity_banner.dart` | Top overlay banner for offline state |

Observed theming model:

| Theme Element | Path | Notes |
| --- | --- | --- |
| Theme provider | `lib/shared/theme/providers.dart` | Light theme only in practice |
| Color scheme | `lib/shared/theme/color_schemes.dart` | Earthy cream/brown/green palette |
| Typography | `lib/shared/theme/typography.dart` | PT Serif + Nunito via `google_fonts` |
| Semantic colors | `lib/shared/theme/extensions.dart` | `AppColors`, `FeedbackColors`, `CustomCardThemes` |
| Context extensions | `lib/shared/theme/context_extensions.dart` | Preferred access pattern in widgets |

Observed error/failure model:

| Concern | Path | Notes |
| --- | --- | --- |
| Generic failures | `lib/core/errors/failures.dart` | Shared failure types |
| Auth-specific failures | `lib/features/authentication/domain/failures/auth_failure.dart` | Mapped from Firebase codes |
| Error UI extension | `lib/core/errors/error_display_service.dart` | Overlay toast plus success/error snackbars |

### Observed
- The visual system is customized and brand-specific, especially around card borders, thick outlines, and game-like feedback colors.
- Error handling is centralized conceptually, but actual UX varies between overlay toasts, inline cards, and snackbars.
- The theme guide in `lib/shared/theme/README.md` is stronger than the repo’s actual consistency; some widgets still access `Theme.of(context)` directly.

### Proposed
- Preserve the brand tone, color family, and gamified warmth, but implement a more native iOS component vocabulary.
- Normalize native error presentation rules per flow instead of recreating Flutter’s mixed presentation styles.
- Carry forward a semantic design-token mindset in the Swift app, not literal Material token translation.

### Risks / Unknowns
- Direct visual cloning would make the iOS app feel ported rather than native.
- Over-correcting too far toward generic iOS visuals would lose product identity.

## Shared Logic That Should Become Native Cross-Cutting Abstractions
Observed duplicated or repeated patterns:

| Pattern | Current Flutter Locations | Native Abstraction To Create |
| --- | --- | --- |
| Auth-gated feature access | Chat, leaderboard, profile | `AuthenticationGate` / feature gating helper |
| Async load + error + retry | Onboarding, dictionary, leaderboard, character selection, splash | shared `LoadableState` pattern |
| Session-authenticated API calls | `lib/core/api/dio_provider.dart`, `session_interceptor.dart` | `APIClient` with auth/session injectors |
| Persona rendering | Profile, leaderboard, lesson path | reusable native `PersonaView` renderer |
| Progress-derived stats | Progress header, profile stats, dictionary learned tab | shared `ProgressStore` read model |
| Form validation | Auth/profile shared validators | native validation helpers per field type |
| Feedback surfaces | dialogs, snackbars, challenge result, overlay errors | standardized alert/banner/toast strategy |

### Observed
- The repo repeats many patterns with small variations instead of enforcing one shared app-state abstraction.
- Persona rendering is clearly a reusable product abstraction, not just a profile widget.
- Progress data is used in several features and should not be recomputed ad hoc in each screen.

### Proposed
- Elevate these patterns into shared native layers before building feature screens.
- Treat persona, progress, auth gating, and API/session handling as first-class shared abstractions in the iOS architecture.

### Risks / Unknowns
- If native shared layers are too thin, features will diverge quickly.
- If they are too broad, feature ownership and testing will become muddy.
