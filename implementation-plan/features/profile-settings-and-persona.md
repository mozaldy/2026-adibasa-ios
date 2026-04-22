# Feature Plan: Profile, Settings, And Persona

## Scope And Inputs
This feature covers profile display, logged-in vs anonymous presentation, learning stats, settings navigation, edit profile, change password, logout, and layered persona customization.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Profile root | distinct logged-in vs anonymous presentation | root of account-facing UX |
| Settings screen | edit profile, change password, logout | grouped settings behavior on iOS |
| Edit profile | display-name update flow | dual-write behavior matters |
| Change password | reauth then password update | logged-in only |
| Persona screen | layered avatar customization | playful but must stay maintainable |
| Profile state | profile load, updates, persona options, login state | composed from auth and progress |
| Persona renderer | shared layered avatar composition | reused outside profile |
| Progress stats | streaks, stars, learned-word count | derived from progress store |
| Logout | confirmation then auth reset / bootstrap return | should route through app-flow state |

### Observed
- Profile is the main home for identity management and also the hub for persona customization.
- Logged-out and logged-in states are intentionally distinct.
- Persona rendering is a shared visual system used outside Profile as well.

### Proposed
- Treat profile/persona as a combined native feature with a reusable shared persona renderer.
- Preserve auth gating and progress-stat display while adapting the layout to standard iOS grouped profile/settings patterns.
- Build persona rendering once and reuse it across Profile, Learn, and Leaderboard.

### Risks / Unknowns
- Persona asset layering is one of the most custom rendering surfaces in the app.
- Remote clothing options come from Firestore and may vary in format or availability.

## Current Flutter Behavior
Observed from `ProfileScreen` and providers:

| State | Current Behavior |
| --- | --- |
| Loading | shows `AppLoadingIndicator` |
| Loaded registered user | shows logged-in profile view and settings button |
| Loaded anonymous user | shows logged-out profile view |
| Error | simple text error fallback |

Observed derived stats:

| Stat | Source |
| --- | --- |
| `currentStreak` | `ProgressData.currentStreak` |
| `highestStreak` | `ProgressData.highestStreak` |
| `totalStars` | `ProgressData.totalStars` |
| `learnedWordsCount` | `ProgressData.learnedWords.length` |

Observed settings options:

| Setting | Action |
| --- | --- |
| Edit profile | push `EditProfileRoute` |
| Change password | push `ChangePasswordRoute` |
| Logout | confirm then sign out and replace stack with splash |

### Observed
- Profile relies on both auth state and progress state.
- Anonymous users are not shown the same settings surface as registered users.
- Logout returns the user to splash, which then re-enters the anonymous bootstrap path.

### Proposed
- Preserve the same high-level state split, but express the UI as a native profile summary with grouped settings rows.
- Keep stats driven from `ProgressStore`, not duplicated inside profile-specific storage.
- Make logout flow deterministic through `AppFlowStore` rather than ad hoc route replacement.

### Risks / Unknowns
- The current error handling in Profile is thin; the native app may need a clearer retry path without changing the underlying behavior.
- If product wants anonymous users to edit persona eventually, that is not clearly supported by the current auth gating model.

## Persona Customization And Rendering
Observed persona option sources in `profile_providers.dart`:

| Persona Layer | Source |
| --- | --- |
| Character base | hardcoded asset map: `Adi`, `Rasonk`, `King` |
| Shirt / `baju` | hardcoded colors merged with remote Firestore `persona/clothes.items` URLs |
| Pants / `celana` | hardcoded color map |
| Shoes / `sepatu` | hardcoded color map |

Observed customization flow:

- `PersonaNotifier` holds current editable selections.
- `ChangePersonaController` listens for update success/failure from `profileUpdateNotifierProvider`.
- Save action updates Firestore persona fields and reloads profile.
- Cancel pops immediately.

Observed rendering dependencies:

- SVG base assets are loaded once through providers for shirt/pants/shoes.
- Remote shirt options can be image URLs rather than flat colors.
- `PersonaDisplay` is reused across multiple features.

### Observed
- Persona is not one image; it is a layered composition of character base plus clothing options.
- Shirt options are the most dynamic part because they can come from Firestore URLs.
- Persona customization has real cross-feature implications because the avatar appears in Learn and Leaderboard contexts too.

### Proposed
- Build a shared native `PersonaRenderer` abstraction early, with support for:
  - local base character assets
  - colorized local vector/raster clothing layers
  - remote shirt/clothing image overlays
- Build the persona editor as a native, scrollable settings-style configurator with preview at top and horizontally scrollable selectors or grouped pickers.

### Risks / Unknowns
- SVG tinting and layering behavior may require a specific rendering strategy once in SwiftUI.
- Remote clothing assets might have inconsistent sizes or transparency assumptions not visible from the codebase.

## Native iOS Translation
Recommended native surfaces:

| Native Surface | Responsibility |
| --- | --- |
| Profile root | summary card, stats, persona preview, entry actions |
| Settings | grouped list of account actions |
| Edit profile | simple name-edit form |
| Change password | secure form with current/new password |
| Persona editor | preview + option selectors + save/cancel |

Recommended adaptations:

| Current Flutter Pattern | Native Interpretation | Why |
| --- | --- | --- |
| Custom settings page layout | grouped iOS settings-style list | Familiar information hierarchy |
| Full custom persona screen actions | keep playful preview, but use clearer grouped sections and safe-area bottom actions | Better ergonomics |
| Route replacement to splash after logout | drive through app-flow/auth state | More deterministic |

### Observed
- This feature can feel highly native without changing the product’s business rules.
- The persona editor is the main place where playful custom UI should remain visible.

### Proposed
- Use the native large-title/grouped-settings language for profile/settings.
- Keep persona editing visually distinct, but still navigable and accessible on iPhone-first layouts.
- Add subtle haptics when selecting persona options or saving changes.

### Risks / Unknowns
- If the design drifts too far toward generic settings UI, the product may lose some of its character.
- If it stays too custom, accessibility and Dynamic Type support may suffer.

## Implementation Checklist
- Build a `ProfileRepository` that composes auth/user and progress data into the profile view model.
- Implement logged-in and anonymous profile states.
- Implement edit-profile display-name update flow.
- Implement change-password flow using the auth service.
- Implement logout confirmation and app-flow transition.
- Build shared `PersonaRenderer` used by Profile and other features.
- Implement persona option loading, including Firestore remote shirt options.
- Build persona editor with preview, option selectors, save, and cancel.
- Add unit tests for profile composition, logged-in gating, and persona option loading behavior.

### Observed
- Persona rendering and auth/profile mutation are separable concerns and should not live in the same giant view model.
- Progress stats are already shared data and should remain so.

### Proposed
- Implement profile summary first, then settings/account mutations, then persona editor polish.
- Reuse shared persona rendering everywhere to prevent diverging avatar logic between features.

### Risks / Unknowns
- Firebase/Firestore availability on iOS is a prerequisite for live persona option verification.
- If profile update success/failure handling is not centralized, screens may drift into inconsistent feedback patterns.

## Acceptance Criteria
- Anonymous users see the logged-out profile state and can navigate to auth entry points.
- Registered users see profile summary, stats, persona preview, and settings access.
- Edit profile updates display name successfully and refreshes profile UI.
- Change password reauthenticates and updates password successfully.
- Logout confirms intent, signs the user out, and returns the app to the correct post-logout state.
- Persona editor loads available character/clothing options, including remote shirt options when available.
- Saving persona updates Firestore persona fields and refreshes the shared persona display across the app.
- Persona rendering remains visually consistent anywhere it appears in the native app.

### Observed
- The feature mixes account management and playful customization, so both utility and delight matter.
- Shared persona consistency is part of parity, not optional polish.

### Proposed
- Use the acceptance criteria above as the implementation gate for the profile subsystem.
- Add manual QA that changes persona and then verifies updated avatar appearance in Profile, Learn, and Leaderboard contexts.

### Risks / Unknowns
- Remote clothing availability and rendering quality remain one of the largest unresolved visual integration risks.
