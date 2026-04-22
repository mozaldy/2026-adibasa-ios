# Feature Plan: Authentication

## Scope And Inputs
This feature covers anonymous bootstrap, login, registration, password reset, logout, change password, and profile-backed identity updates.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Auth service behavior | Firebase Auth + Firestore user document orchestration | anonymous-first lifecycle is required |
| Auth UI state | login/register/logout/reset actions expose loading and failure states | should map cleanly to native view models |
| Splash/bootstrap auth | app startup ensures an anonymous user exists | not login-first |
| Current user read | active user is composed from Firebase user plus Firestore user document | both sources matter |
| Login UI | email/password entry with register and reset access | push-based flow on iOS |
| Register UI | email/password/display name registration | must support anonymous upgrade |
| Reset password UI | password reset email flow | success/failure messaging needed |
| Password mutation | reauthenticate, then update password | logged-in only |
| Display-name mutation | updates both auth profile and Firestore profile | profile must refresh afterward |

Auth-critical Firestore fields written by Flutter:

| Field | Purpose |
| --- | --- |
| `uid` | Firestore user document identity |
| `email` | Email for registered users |
| `display_name` | Shown in profile and leaderboard contexts |
| `is_anonymous` | Determines gated feature behavior |
| `created_at` | User document creation timestamp |
| `last_login_at` | Login/register/update timestamp |
| `is_admin` | Stored but not visibly used in app UI |
| `persona_character`, `persona_baju`, `persona_celana`, `persona_sepatu` | Default persona configuration |

### Observed
- Authentication is not a standalone login gate; the product boots anonymously first.
- Registered identity upgrades and anonymous login transitions both mutate Firestore user documents, not just Firebase Auth state.
- Profile and progress behavior depend on auth state transitions being handled correctly.

### Proposed
- Treat auth as a subsystem spanning `AuthService`, `UserProfileService`, `AuthStore`, and Profile integration rather than a few isolated forms.
- Preserve the anonymous-first model and Firestore document semantics exactly.
- Build native auth screens as standard iOS form flows rather than direct Flutter visual clones.

### Risks / Unknowns
- Anonymous-to-registered migration behavior is easy to get subtly wrong and can orphan user data if implemented casually.
- The repo does not expose all backend rules around `is_admin` or `last_login_at`.

## Observed Business Rules
Observed from `auth_remote_datasource.dart` and `auth_provider.dart`:

| Scenario | Current Flutter Behavior |
| --- | --- |
| App starts with no Firebase user | Sign in anonymously and create `users/{uid}` |
| User registers while anonymous | Link anonymous auth account to email/password, preserve document, update display name |
| User registers without any current user | Create email/password account and new Firestore document |
| User logs in while anonymous | Attempt to delete anonymous Firestore doc and anonymous auth user, then sign in with email/password |
| User logs out | Firebase sign-out only |
| User resets password | Send reset email |
| User changes password | Reauthenticate with current password first |
| User edits display name | Update Firebase user and Firestore `display_name` |

Observed gating behavior across features:

| Feature | Anonymous User Treatment |
| --- | --- |
| Learning | Allowed |
| Dictionary | Allowed |
| Leaderboard | List can load, current-user rank prompts login |
| Chat | Sending a message is blocked with unauthorized failure |
| Profile | Logged-out style profile screen with login/register entry points |

### Observed
- Anonymous use is a valid first-class state, not an error or temporary placeholder.
- Auth transitions trigger profile reloads in Riverpod.
- The product does not currently require email verification before feature access.

### Proposed
- Keep anonymous users fully supported in the native app.
- Centralize auth-state change handling in `AuthStore` and make dependent stores refresh after transitions.
- Preserve current gating semantics until product explicitly changes them.

### Risks / Unknowns
- Login while anonymous currently attempts cleanup of the anonymous account and doc; the precise error-handling fallback paths need careful test coverage in iOS.
- The repo does not define whether duplicate email handling or credential collision copy should be preserved verbatim.

## Native Screen And Flow Mapping
Recommended native flow map:

| Flutter Route / Screen | Native iOS Destination | Notes |
| --- | --- | --- |
| `LoginRoute` | pushed login screen | Usually entered from Profile/Chat/Leaderboard gating |
| `RegisterRoute` | pushed registration screen | Secondary path from login and logged-out profile |
| `ResetPasswordRoute` | pushed reset-password screen | Email-only task flow |
| `ChangePasswordRoute` | pushed settings detail screen | Logged-in only |
| profile edit | pushed form screen in Profile tab | Logged-in only |

Recommended iOS form rules:

- Use `TextField` / `SecureField` with `textContentType` and keyboard type hints.
- Use email autofill and password autofill.
- Keep one primary CTA per screen.
- Use inline validation plus a concise error banner/alert, not Flutter-style snackbars for every failure.

### Observed
- The current forms are functional but custom-styled and centered more like a Flutter marketing layout than a native settings/auth flow.
- Navigation is route-based rather than grouped into a native auth stack.

### Proposed
- Implement auth flows as normal pushed screens inside the current tab stack or a small auth coordinator owned by `AppFlowStore`.
- Keep copy and field semantics aligned with the existing product, but adapt spacing, keyboard avoidance, and CTA placement to iOS conventions.

### Risks / Unknowns
- If product wants a modal auth sheet instead of in-stack push navigation, the rule should be made explicit before implementation to avoid churn.
- Error-copy parity may require looking deeper into `Failure` mappings once the native repo is active.

## Native Architecture And Contract Mapping
Recommended native components:

| Native Type | Responsibility |
| --- | --- |
| `AuthService` | Firebase Auth create/login/link/logout/reset/change-password |
| `UserProfileService` | Firestore `users/{uid}` read/write |
| `AuthStore` | current user, anonymous state, loading, error, auth transitions |
| `AuthRepository` | high-level business operations mirroring Flutter use cases |
| `UserSession` | normalized native model built from Firebase + Firestore |

Required operations to implement:

- `ensureAnonymousUser()`
- `register(email, password, displayName)`
- `login(email, password)`
- `logout()`
- `sendPasswordReset(email)`
- `changePassword(oldPassword, newPassword)`
- `updateDisplayName(name)`

Required parity details:

- Default persona fields must be created for anonymous users exactly as Flutter does.
- Login and register must refresh profile state immediately after success.
- Anonymous users must remain available after logout only through the normal bootstrap path, not by creating a second nested session model.

### Observed
- Flutter’s auth layer is already business-rule heavy, even though the UI is small.
- The active user model is composed from both Firebase and Firestore, not one source.

### Proposed
- Write contract tests for each auth operation before or alongside implementation in the future iOS repo.
- Keep DTO field naming identical to backend expectations to avoid schema drift.
- Make auth/profile refresh dependencies explicit instead of letting screens manually reload everything.

### Risks / Unknowns
- Without live backend fixtures, some Firebase error mapping will need validation against staging.
- Password-change reauthentication UX may need iteration if iOS autofill behavior differs from Flutter form assumptions.

## Implementation Checklist
- Build `AuthStore` and Firebase Auth listener integration.
- Implement anonymous bootstrap and Firestore user-document creation.
- Implement register flow with anonymous-account linking support.
- Implement login flow with anonymous cleanup behavior matching Flutter.
- Implement logout and reset password flows.
- Implement change password with reauthentication.
- Implement display-name update and Firestore/Firebase dual-write behavior.
- Add gating helpers so Chat, Leaderboard current-user rank, and Profile react to anonymous vs registered state consistently.
- Add unit tests for anonymous bootstrap, register-link flow, login flow, logout, reset password, and password change failure cases.

### Observed
- The repo already provides a concrete behavior set; the main implementation risk is sequencing and edge-case handling, not requirements discovery.
- Auth is tightly coupled to profile and loosely coupled to leaderboard/chat gating.

### Proposed
- Implement auth and profile refresh plumbing before building all auth forms, so the forms can bind to stable services instead of temporary glue.
- Verify anonymous and registered transitions early against Firebase staging.

### Risks / Unknowns
- If Firebase project configuration for iOS is delayed, auth UI can be built but not fully verified.
- Anonymous cleanup logic may expose backend data-retention decisions that are not visible in this repo.

## Acceptance Criteria
- Cold start with no user creates or restores an anonymous Firebase user and Firestore user document.
- Registering from an anonymous state preserves the account session and results in a non-anonymous current user with updated display name.
- Logging in from an anonymous state succeeds and leaves the app in a valid registered session.
- Reset password sends the reset email and surfaces success/failure clearly.
- Changing password requires current password reauthentication and updates the password on success.
- Editing display name updates both Firebase Auth display name and Firestore `display_name`.
- Logout returns the app to an unauthenticated state and the next app bootstrap can create an anonymous user again.
- Chat/profile/leaderboard gating reflects anonymous vs registered state the same way the Flutter app does.

### Observed
- The product’s auth parity is defined more by lifecycle behavior than by how the forms look.
- The most important acceptance cases involve anonymous transitions, not just happy-path email login.

### Proposed
- Treat the acceptance list above as a release gate for auth parity.
- Add XCUITest smoke coverage for login, register, reset, logout, and change-password entry.

### Risks / Unknowns
- Exact error messaging may vary slightly once mapped to native presentation, but the underlying failure cases must still be covered.
