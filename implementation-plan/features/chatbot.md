# Feature Plan: Chatbot

## Scope And Inputs
This feature covers character listing, chat session management, emotion-driven avatar rendering, auth gating, and REST session handling.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Character selection | character picker loads remote AI characters | entry point into chat |
| Chat conversation | standard message thread plus character media | main authenticated flow |
| Mini chat | alternate minimized presentation exists today | should be collapsed into one native experience |
| Feature state | selected character, current emotion, per-character sessions, loading, error | session is in-memory only |
| REST datasource | `GET /characters`, `POST /chat` | shared API client required |
| Models | character and chat response decoding | emotion handling is part of UI behavior |
| Shared session headers | `Authorization` plus `X-Session-Id` handling | centralized client responsibility |

Observed endpoints:

| Endpoint | Purpose |
| --- | --- |
| `GET /characters` | list available AI characters |
| `POST /chat` | send message payload with `character_id` and `message` |

Observed request payload:

```json
{
  "character_id": "<characterId>",
  "message": "<user text>"
}
```

### Observed
- Chat is REST-backed and session-aware through `X-Session-Id`.
- Per-character conversations are stored in memory only.
- Sending chat messages requires a registered, non-anonymous user.

### Proposed
- Preserve the REST contract, in-memory session model, and auth gating exactly.
- Merge full and mini chat into one native chat experience with an adaptive/collapsible media header.
- Keep emotion-driven character presentation as a core part of the feature identity.

### Risks / Unknowns
- The backend meaning and lifetime of `X-Session-Id` are not documented in the repo.
- Real character payload variety is unknown beyond the decoder.

## Current Flutter Behavior
Observed provider behavior in `chat_providers.dart`:

| Concern | Current Logic |
| --- | --- |
| Character selection | stored in `selectedCharacterProvider` |
| Current emotion | stored in `currentEmotionProvider`, default `neutral` |
| Sessions | map of `characterId -> [ChatMessage]` in `chatSessionsProvider` |
| Initial load | `loadCharacterSession()` restores messages and emotion |
| Initial greeting | if no session exists yet, send `"Hello"` with `isInitialGreeting = true` |
| Auth gating | anonymous user causes `UnauthorizedFailure("Masuk untuk mulai ngobrol dengan AI.")` |
| Request cancellation | uses `pendingRequestId` and character match guards |

Observed `ChatScreen` behavior:

- Character must already be selected; otherwise the screen shows a fallback state.
- Message length is limited to 250 characters.
- Leaving the screen cancels pending requests.
- AI typing indicator shows while waiting for a response.

### Observed
- Chat sessions are ephemeral and intentionally scoped to the current runtime.
- Initial greeting bootstraps a conversation automatically when a character is first opened.
- Emotion state is part of UI rendering, not just metadata.

### Proposed
- Keep conversation memory in RAM only for v1, matching the Flutter app.
- Preserve automatic initial greeting behavior and 250-character input limit.
- Keep request-cancellation safety so responses do not bleed into the wrong character session.

### Risks / Unknowns
- If the server expects session continuity across cold launches, current Flutter behavior may already be underspecified.
- The mini-chat route likely reflects a design experiment rather than an essential product contract.

## Native iOS Translation
Recommended native surfaces:

| Native Surface | Responsibility |
| --- | --- |
| Chat tab root | character picker |
| Chat detail | conversation, character media header, message composer |

Recommended adaptations:

| Current Flutter Pattern | Native Interpretation | Why |
| --- | --- | --- |
| Separate `ChatScreen` and `ChatMiniScreen` routes | Single chat detail with adaptive/collapsible header | Cleaner native hierarchy |
| Snackbar for some errors | Inline error banner / message composer error state | Better within chat context |
| Manual scroll-to-bottom timing | standard chat list behavior with keyboard-safe composer | More native ergonomics |

### Observed
- The actual business rules live in the providers, not in the route split between mini and full chat.
- Character media is prominent enough that it should remain visible in some form.

### Proposed
- Build one native chat detail screen and document the elimination of the separate mini route as an intentional HIG adaptation.
- Preserve emotion-based avatar/image swapping in the chat header and/or message context.
- Keep send state, typing indicator, and cancellation semantics identical.

### Risks / Unknowns
- If stakeholders consider the mini chat route a must-have behavior rather than a presentation choice, this adaptation will need explicit sign-off.
- Keyboard handling and auto-scroll behavior will need careful testing on iPhone.

## Implementation Checklist
- Implement `ChatRepository` with the two observed endpoints.
- Recreate shared auth/session header behavior through the native `APIClient`.
- Build a `ChatSessionStore` keyed by `characterId`.
- Implement character selection, initial greeting, message send, error handling, and pending-request cancellation.
- Preserve message length validation and anonymous-user blocking behavior.
- Build a character picker grid or list that remains visually branded but navigates natively.
- Build a chat detail screen with typing indicator, keyboard-safe input, and emotion-driven header rendering.
- Add unit tests for response decoding, unauthorized gating, initial greeting rules, and request-cancellation behavior.

### Observed
- This feature depends on the shared networking/session infrastructure more than on Firestore.
- Its in-memory state model is comparatively clean and suitable for a dedicated store.

### Proposed
- Implement chat after auth and API client infrastructure are stable.
- Validate `X-Session-Id` behavior against staging early, because that is the least-documented part of the feature.

### Risks / Unknowns
- Real backend response latency and failure shapes may influence final chat error UX.
- If the character image URLs are unstable or slow, caching policy may need refinement.

## Acceptance Criteria
- The chat tab loads characters from `GET /characters`.
- Selecting a character opens a chat detail and loads any in-memory session for that character.
- First-time entry into a character chat automatically sends the initial greeting behavior equivalent to Flutter.
- Registered users can send messages and receive responses from `POST /chat`.
- Anonymous users are blocked from sending and see the current login-required behavior.
- Message length is capped at 250 characters.
- Emotion updates from responses change the visible character presentation.
- Pending requests are cancelled or safely ignored when the user leaves the chat or switches context.
- Sessions persist while the app remains in memory and reset on cold restart, matching current behavior.

### Observed
- The feature’s parity contract is concrete and mostly provider-driven.
- UI adaptation can be native as long as message/session behavior stays intact.

### Proposed
- Use the acceptance criteria above as the parity gate and explicitly mark the mini-route removal as an intentional adaptation in `verification/parity-matrix.md`.
- Add XCUITest smoke coverage for character selection and sending a message as an authenticated user.

### Risks / Unknowns
- Without backend fixtures, emotion-image mapping should be implemented defensively and tested against real responses early.
