# 03. Navigation, App Shell, And State

## Bootstrap Flow
Observed startup behavior:

| Step | Current Behavior |
| --- | --- |
| Firebase boot | Initializes Firebase before app start |
| Notification permission | Requests FCM permission on launch |
| Initial message check | If a message launched the app, it pushes splash/bootstrap entry handling |
| Anonymous init | Ensures an anonymous user exists before main flow routing |
| Onboarding gate | Reads onboarding completion and routes accordingly |
| Update check | Checks Android-specific in-app update availability during splash |

Proposed iOS bootstrap state machine:

1. Launch screen completes immediately.
2. `AppBootstrapView` appears.
3. Firebase config initializes.
4. Notification service prepares APNs/FCM capability state, but does not block the UI unnecessarily.
5. Auth service ensures there is either a logged-in user or an anonymous Firebase user.
6. `OnboardingStore` reads `onboarding_complete`.
7. `AppFlowStore` routes to onboarding or the main tab shell.

Liquid Glass rule at bootstrap:

- Use standard system launch and navigation surfaces.
- Do not place custom translucent/glass chrome over the bootstrap content.
- Let any navigation bars, sheets, and tab surfaces adopt Liquid Glass automatically from system components once the main shell appears.

### Observed
- Bootstrap is synchronous enough in Flutter that Splash owns several responsibilities at once.
- Messaging permission is requested before the user has context, which is not ideal for iOS.

### Proposed
- Keep anonymous bootstrap behavior, but move notification permission to a better-timed iOS surface if product permits.
- Use an explicit `AppFlowStore` enum such as `.bootstrapping`, `.onboarding`, `.main`.
- Build with the latest SDK and avoid custom bar backgrounds so the app shell picks up Apple’s current Liquid Glass navigation treatment automatically.

### Risks / Unknowns
- If notification permission timing must remain exactly as Flutter does today, iOS UX quality will be worse.
- The current app does not distinguish launch-time notification handling from generic startup.

## Main Tab Shell
Observed tab structure from `MainWrapperScreen` and `CustomBottomNavigationBar`:

| Flutter Tab Index | Current Destination | Label |
| --- | --- | --- |
| 0 | Learning selection | `Beranda` |
| 1 | Dictionary | `Kamus` |
| 2 | Leaderboard | `Peringkat` |
| 3 | Character selection | `Chat` |
| 4 | Profile | `Profil` |

Observed quirks:

- The Flutter bottom bar hides most labels unless selected.
- The learning tab contains an internal two-state experience: section/unit map, then lesson mountain path overlay.
- Several non-tab routes are pushed above the shell.

Proposed iOS shell:

| Native Tab | Root Screen | Navigation Container |
| --- | --- | --- |
| Learn | section/unit browser | `NavigationStack` |
| Dictionary | searchable dictionary | `NavigationStack` |
| Leaderboard | segmented leaderboard | `NavigationStack` |
| Chat | character picker | `NavigationStack` |
| Profile | profile/settings | `NavigationStack` |

### Observed
- The current shell is clearly a stable five-tab product.
- The custom bottom bar is branding-heavy, but the destinations themselves are standard tab destinations.

### Proposed
- Use a standard iOS `TabView` with appropriate SF Symbols and localized titles.
- Do not recreate the custom capsule-style selected tab treatment.
- Preserve tab ordering unless product explicitly changes it.
- Let the tab bar remain a standard system bar so it participates in the topmost Liquid Glass navigation layer above content.

### Risks / Unknowns
- If brand owners strongly prefer the custom nav bar look, pressure may emerge to rebuild non-native chrome.
- Deep links into pushed flows must restore the correct tab before navigating deeper.

## Route Translation Rules
Use the following navigation mapping when implementing the native app:

| Flutter Route | Native Route Type | Notes |
| --- | --- | --- |
| Splash | bootstrap view/state | not a long-lived route |
| Onboarding | full-screen flow | presented before shell |
| Login / Register / Reset Password | pushed auth flow from profile/chat/leaderboard gating points | can live inside Auth feature coordinator |
| Settings / Edit Profile / Change Password / Change Persona | pushed from Profile tab stack | normal in-tab navigation |
| Challenge | pushed from Learn tab | full-screen focus route |
| Level Complete | pushed from Challenge flow | full-screen summary route |
| Chat conversation | pushed from Chat tab | standard chat detail |
| Chat mini | not a separate route in iOS v1 | fold into one chat experience, with optional collapsible media header behavior |

Modal vs push rules:

| Pattern | Native Rule |
| --- | --- |
| Auth entry from gated feature | push onto current tab stack unless product wants a dedicated auth sheet |
| Lesson start confirmation | bottom sheet |
| Destructive leave challenge | confirmation dialog |
| Generic error | inline error or alert/banner depending on severity |
| Persona editing | push from Profile |

Navigation-layer Liquid Glass rules:

- Keep navigation, toolbar, tab, sheet, and search surfaces in standard SwiftUI containers first.
- Avoid hard-coded bar backgrounds, overlays, and custom chrome that would interfere with system Liquid Glass behaviors.
- Let content scroll beneath navigation surfaces where standard SwiftUI behavior already supports it.

### Observed
- Flutter uses separate routes even for interactions that should likely be sheets or in-tab pushes on iOS.
- `ChatMiniRoute` exists because the Flutter facecam has a minimize button that swaps to another route.

### Proposed
- Use iOS-native presentation semantics: `sheet` for lesson start details, `alert`/confirmation dialog for destructive confirmation, `push` for hierarchical detail.
- Do not preserve `ChatMiniRoute` as a separate app-level route in v1.
- Keep the navigation layer visually distinct from content, matching Apple’s current guidance that Liquid Glass belongs in the functional layer above content.

### Risks / Unknowns
- If the team insists on literal parity for chat mini/full behavior, it may force a less native route structure.
- Some flows may need experimentation to avoid over-nesting within a tab stack.

## State Ownership And Refresh Rules
Observed shared state sources:

| Shared Concern | Flutter Owner |
| --- | --- |
| Current auth user | `authStateChangesProvider`, `userProvider`, `profileNotifierProvider` |
| Onboarding state | `onboardingProvider` + SharedPreferences |
| Progress data | `progressProvider` |
| Current profile | `currentProfileProvider` |
| Selected chat character | `selectedCharacterProvider` |
| Chat sessions | `chatSessionsProvider` |
| Current chat emotion | `currentEmotionProvider` |
| Session header | `sessionStateProvider` |

Proposed native ownership:

| Shared Concern | Native Owner | Refresh Trigger |
| --- | --- | --- |
| Auth user | `AuthStore` | Firebase auth change |
| Onboarding status | `OnboardingStore` or `AppFlowStore` | local flag change |
| Progress snapshot | `ProgressStore` | app launch, lesson completion, profile refresh, auth change |
| Profile summary | `ProfileRepository` + `ProfileViewModel` using `AuthStore` and `ProgressStore` | screen entry and successful mutations |
| Chat sessions | `ChatSessionStore` | conversation start/send/reset |
| REST session header | `APIClient` internal session state | response header updates |

### Observed
- Flutter refresh behavior is event-driven but somewhat fragmented across providers and listeners.
- Progress and profile are linked, but not through one unified source.

### Proposed
- Make auth and progress the two primary shared stores in iOS.
- Let most screens subscribe to store snapshots rather than owning duplicated loading logic.
- Refresh stores after write operations instead of hand-patching many screens.

### Risks / Unknowns
- If progress refresh is too aggressive, the app may feel chatty against Firestore.
- If refresh is too lazy, dictionary/profile/learn states may drift out of sync.
