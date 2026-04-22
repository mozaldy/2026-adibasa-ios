# 05. Backend, Firestore, And Persistence

## Authentication And User Data Contract
Observed auth behavior from `lib/features/authentication/data/datasources/auth_remote_datasource.dart`:

| Operation | Behavior |
| --- | --- |
| Anonymous init | If no user exists, sign in anonymously and create Firestore `users/{uid}` doc with default persona fields |
| Register while anonymous | Link anonymous user with email/password credential, update display name, update existing Firestore doc |
| Register without existing user | Create email/password user, set Firestore `users/{uid}` doc |
| Login while anonymous | Delete anonymous Firestore doc if possible, delete anon user or sign out, then sign in with email/password |
| Current user load | Reads current Firebase user and corresponding Firestore `users/{uid}` doc |
| Logout | Firebase sign-out only |
| Reset password | `sendPasswordResetEmail` |
| Change password | Reauthenticate with old password, then update password |
| Display name update | Update Firebase user and Firestore `display_name` |
| Persona update | Update Firestore persona fields only |

Observed Firestore user document fields:

| Field | Source |
| --- | --- |
| `uid` | auth datasource |
| `email` | auth datasource |
| `display_name` | auth datasource |
| `is_anonymous` | auth datasource |
| `created_at` | auth datasource |
| `last_login_at` | auth datasource |
| `is_admin` | auth datasource |
| `persona_character` | auth datasource / profile usage |
| `persona_baju` | auth datasource / profile usage |
| `persona_celana` | auth datasource / profile usage |
| `persona_sepatu` | auth datasource / profile usage |
| `progress` | progress datasource writes nested object |
| `last_updated` | progress datasource writes server timestamp |
| `updated_at` | persona update writes server timestamp |

### Observed
- User identity is a blend of Firebase Auth state plus Firestore profile fields.
- Anonymous state is a first-class product state and must be preserved.
- Profile and progress both read from the same Firestore user document.

### Proposed
- In iOS, implement an `AuthService` backed by Firebase Auth and a `UserProfileService` backed by Firestore `users/{uid}`.
- Always hydrate the native current-user model from both Firebase Auth and Firestore fields.
- Keep anonymous upgrade/linking behavior identical to Flutter.

### Risks / Unknowns
- The anonymous-to-registered transition deletes the anonymous user path during login; this behavior must be replicated carefully to avoid orphaned progress/profile data.
- The backend may rely on `last_login_at` or other fields that Flutter writes only sometimes.

## Lesson Content Contract
Observed Firestore content structure from `lib/features/lesson/data/repositories/lesson_repository_impl.dart`:

| Collection / Document | Fields / Behavior |
| --- | --- |
| `sections/{sectionDoc}` | `title`, `order`, `description`, optional `background_image_path` |
| `sections/{sectionDoc}/units/{unitDoc}` | `title`, `order`, `description`, optional `review_lesson_id` |
| `sections/{sectionDoc}/units/{unitDoc}/lessons/{lessonDoc}` | `title`, `order`, `new_challenge_count`, `srs_challenge_count`, `challenges` array |

Observed logical ID rules:

| Entity | Logical ID Rule |
| --- | --- |
| Section | `section.order.toString()` |
| Unit | `unit.order.toString()` |
| Lesson | `sectionLogicalId/unitLogicalId/lesson.order` |
| Challenge | `lessonLogicalId-challenge.order` |

Observed challenge schema from `challenge_model.dart`:

| Field | Notes |
| --- | --- |
| `question` | prompt text |
| `order` | challenge order within lesson |
| `instruction` | supporting instruction text |
| `type` | maps to `multiple_choice`, `ordering`, `matching_cards` and older aliases |
| `options` | multiple-choice answers with `text` and `correct` |
| `word_to_learn` | optional learned-word payload |
| `correct_answers` | valid target strings for ordering |
| `word_bank` | ordering tokens |
| `cards` | matching-cards word/image pairs |

### Observed
- Firestore document IDs and logical IDs are not the same thing.
- Progress and review logic depend on logical IDs, not Firestore document IDs.
- Lesson challenges are embedded arrays inside lesson documents rather than separate documents.

### Proposed
- Implement content fetches using Firestore document IDs, but surface logical IDs as first-class native value types.
- Preserve the embedded challenge decoding model in iOS unless backend structure changes.
- Normalize challenge type decoding to support the same aliases Flutter already tolerates.

### Risks / Unknowns
- Live Firestore data may contain legacy shapes not visible from the codebase.
- If `review_lesson_id` in Firestore still uses document IDs in some cases, the native app must mirror Flutter’s normalization step from `unit_provider.dart`.

## Progress And SRS Contract
Observed progress persistence from `lib/features/progress/**`:

Progress is nested under `users/{uid}.progress` and written as one merged object.

Observed `progress` object keys from `ProgressDataModel.toJson()`:

| Key | Type |
| --- | --- |
| `current_streak` | Int |
| `highest_streak` | Int |
| `total_stars` | Int |
| `lesson_stars` | legacy optional map |
| `lesson_progress` | map keyed by `lessonLogicalId` |
| `learned_words` | string array |
| `srs_data` | map keyed by `challengeLogicalId` |
| `last_activity_date` | Firestore `Timestamp` |

Observed `lesson_progress` item shape from `LessonProgressModel.toJson()`:

| Key | Type |
| --- | --- |
| `stars` | Int |
| `completed_at` | `Timestamp` |
| `last_attempt_at` | nullable `Timestamp` |
| `attempt_count` | Int |

Observed `srs_data` item shape from `SrsDataModel.toJson()`:

| Key | Type |
| --- | --- |
| `next_review_date` | `Timestamp` |
| `interval` | Int |
| `ease_factor` | Double |
| `repetitions` | Int |

Observed batch update behavior from `ChallengeProgressHandler` and `ProgressRepositoryImpl.batchUpdateProgress()`:

1. lesson stars are calculated locally
2. all challenge results are collapsed into per-challenge incorrect counts and final correctness
3. each challenge’s SRS entry is updated
4. lesson completion info is updated
5. total stars, streaks, learned words, and timestamps are recomputed
6. one merged progress write is performed

Observed SRS algorithm from `lib/features/lesson/presentation/logic/srs_calculator.dart`:

| Outcome | Effect |
| --- | --- |
| Final attempt incorrect | repetitions reset to 0, interval to 1 day, ease factor reduced by 0.2 and clamped `1.3...2.5`, next review tomorrow |
| Final attempt correct | ease factor increases by `0.1 - incorrectAttempts*0.20`, clamped `1.3...2.5`; new interval = `round(oldInterval * newEaseFactor)` clamped `1...365`; repetitions increment; next review in new interval days |

### Observed
- Progress is the highest-risk persistence contract in the app.
- The batch update path is the true lesson-completion path; single challenge SRS update exists but is not the main challenge-flow write.
- Review challenge selection depends on `nextReviewDate` ordering and due-state logic in `reviewChallengeIdsProvider`.

### Proposed
- Implement one authoritative native progress repository that exactly mirrors the nested Firestore structure and batch update semantics.
- Preserve legacy-tolerant decoding for `lesson_progress`, `lesson_stars`, and timestamp/string parsing behavior.
- Add explicit unit tests for ID generation, batch update composition, and the SRS formula.

### Risks / Unknowns
- If the iOS app writes even slightly different keys, existing progress data may become unreadable or inconsistent.
- The repo does not include live Firestore documents to confirm whether all legacy fallback paths are still needed.

## REST APIs, Session Header, And Local Persistence
Observed REST configuration:

| Concern | Source | Behavior |
| --- | --- | --- |
| Base URL | `lib/core/api/dio_provider.dart` | hardcoded `https://api.adibasa.app` |
| Auth header | `lib/core/api/session_interceptor.dart` | bearer Firebase ID token |
| Session header | same | optional `X-Session-Id` on request |
| Session update | same | stores `x-session-id` response header for future requests |

Observed REST endpoints:

| Endpoint | Source | Purpose |
| --- | --- | --- |
| `GET /characters` | `chat_remote_datasource.dart` | fetch chat characters |
| `POST /chat` | same | send character message |
| `GET /progress/leaderboard/top_streaks` | `leaderboard_remote_datasource.dart` | leaderboard by streak |
| `GET /progress/leaderboard/top_stars` | same | leaderboard by stars |

Observed local-only persistence:

| Local Data | Source | Store |
| --- | --- | --- |
| onboarding completion flag | `onboarding_local_data_source.dart` | `SharedPreferences`, key `onboarding_complete` |
| in-memory chat sessions | `chat_providers.dart` | `StateProvider<Map<String, List<ChatMessage>>>` |

### Observed
- REST requests depend on both Firebase authentication and a backend-issued session header.
- Only onboarding is intentionally persisted locally in Flutter.
- Chat sessions are ephemeral and do not survive app restarts.

### Proposed
- Use a native `APIClient` that injects the Firebase ID token and tracks `X-Session-Id` transparently.
- Persist only the onboarding flag locally for v1 unless product direction changes.
- Keep chat session persistence in memory only to match current behavior.

### Risks / Unknowns
- The server-side meaning of `X-Session-Id` is not documented in the repo.
- If the backend assumes session continuity across cold starts, the current Flutter implementation may already be under-specifying intent.
