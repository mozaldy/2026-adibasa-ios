# 04. Design System, Liquid Glass, And HIG Adaptation

## Liquid Glass Baseline
Apple’s current cross-platform design language is Liquid Glass. Apple’s guidance for existing apps is to rebuild with the latest SDKs, let standard SwiftUI/UIKit/AppKit components adopt the new appearance automatically, reduce custom backgrounds in navigation and controls, and use custom glass effects sparingly.

Design rules for this iOS project:

| Rule | Implementation Direction |
| --- | --- |
| Default visual system | Use Apple’s current Liquid Glass design language on the latest iOS release |
| Navigation layer | Keep tab bars, navigation bars, toolbars, search, menus, and sheets in standard system components first |
| Content layer | Do not use Liquid Glass as a general-purpose content background |
| Custom glass usage | Only use custom `glassEffect` for high-value custom functional elements, and only sparingly |
| Fallback behavior | If accessibility settings reduce transparency/motion, rely on standard system fallback behavior; custom effects must degrade cleanly |

Key Apple guidance informing this section:

- Apple states that standard SwiftUI, UIKit, and AppKit components pick up Liquid Glass automatically on the latest platform releases when you build with the latest SDKs.
- Apple’s HIG materials guidance says Liquid Glass forms a functional layer for controls and navigation and should not be used broadly in the content layer.
- Apple’s Liquid Glass adoption guidance says to reduce custom backgrounds in controls and navigation and avoid overusing custom glass effects.

### Observed
- The existing Flutter app uses many custom-painted or custom-styled navigational surfaces that would bypass Apple’s new system appearance if recreated literally.
- The current plan previously targeted native iOS patterns, but not yet Liquid Glass explicitly.

### Proposed
- Treat Liquid Glass as the default visual system for the new app.
- Use standard SwiftUI bars, sheets, toolbars, tab bars, searchable interfaces, and forms wherever possible so the app inherits Apple’s current design language naturally.
- Reserve custom `glassEffect` usage for only a few intentionally chosen surfaces after the standard-component version already works.

### Risks / Unknowns
- Over-applying custom glass effects would create a worse result than simply using standard SwiftUI components.
- If the future iOS project lowers the deployment target below the latest release, custom fallbacks will be needed for newer Liquid Glass-only APIs.

## Visual Direction To Preserve
Observed visual identity from `lib/shared/theme/**`, `lib/shared/widgets/**`, `lib/features/lesson/**`, and `lib/features/profile/**`:

| Trait | Repo Evidence |
| --- | --- |
| Warm, earthy palette | `lib/shared/theme/color_schemes.dart` uses cream, brown, green, gold accents |
| Editorial + friendly typography | `lib/shared/theme/typography.dart` uses PT Serif + Nunito |
| Thick outlines and game-like cards | `app_button.dart`, `theme.dart`, lesson buttons, leaderboard cards |
| Character-driven illustrations | onboarding, splash, level complete, persona renderer |
| Gamified progress feedback | stars, streaks, confetti, audio feedback, status badges |

The native iOS app should preserve:

- warm and inviting learning tone
- strong product identity
- visible progression and reward feedback
- character/persona presence

The native iOS app should not preserve literally:

- Material-style custom bottom navigation
- popover-heavy lesson entry UX
- oversized manual borders/shadows where native components already communicate structure
- route-level duplication for mini/full chat

### Observed
- The current app’s look is distinctive and worth preserving at a brand level.
- Much of the current chrome is Flutter/Material-specific rather than inherently product-specific.

### Proposed
- Preserve palette, typography mood, illustrations, and gamified reward moments.
- Re-express them through native containers, spacing, navigation bars, sheets, toolbars, search, and tab bars that already participate in Liquid Glass where Apple intends them.
- Keep the brand color and illustration emphasis mostly in the content layer so navigation chrome can remain system-led and legible.

### Risks / Unknowns
- A literal port would feel foreign on iOS.
- A generic iOS restyle would dilute brand identity.

## Cross-Cutting Native UX Rules
The native app should follow these rules globally:

| Area | Native Rule |
| --- | --- |
| Information hierarchy | Favor clear page titles, grouped sections, and explicit primary actions. |
| Back navigation | Use standard iOS back behavior inside `NavigationStack`; avoid custom back controls unless necessary. |
| Modal vs push | Use sheets for task initiation/confirmation; use push for hierarchy. |
| Forms | Use `textContentType`, appropriate keyboard types, password rules, submit labels, and large controls. |
| Dynamic Type | All text and interactive layouts must scale without truncating core meaning. |
| Safe areas | Respect home indicator and notch; avoid Flutter-style manual stacks that pin actions too low. |
| Accessibility | VoiceOver labels, hit targets, color contrast, haptics only as enhancement, not sole feedback. |
| Dark mode | Support both appearances with semantic color tokens. |
| Localization readiness | Extract strings even if Indonesian is the only launch language. |
| Loading/empty/error | Prefer native inline states, pull-to-refresh, alerts, and non-blocking banners. |
| Gestures | Use standard iOS scroll, swipe-back, and bottom-sheet interactions. |
| Haptics | Add subtle success/error/selection haptics for challenge feedback and persona selection. |
| Liquid Glass | Keep Liquid Glass in the functional/navigation layer; use standard materials and semantic backgrounds in the content layer. |
| Custom backgrounds | Avoid custom bar and toolbar backgrounds that would fight system Liquid Glass. |
| Search | Use standard searchable/search toolbar APIs so search adopts current iOS behavior automatically. |

### Observed
- Flutter already uses safe areas and scroll views in many places, but not always with native ergonomics in mind.
- Dark mode and localization are not implementation-complete today.

### Proposed
- Treat these as required capabilities for the iOS rewrite, not optional polish.
- Build the design system on semantic tokens rather than hardcoded palette references.
- Build the navigation and control layer around standard SwiftUI components first, then add only minimal custom glass treatment where the standard system appearance is not enough.

### Risks / Unknowns
- Some custom art-heavy screens may need layout simplification to stay accessible at large text sizes.
- The current asset set may not support all dark-mode needs without subtle overlays or tint strategies.

## Liquid Glass Adoption Rules By Surface
Use the following rules during implementation:

| Surface | Rule |
| --- | --- |
| `TabView`, navigation bars, toolbars, sheets, popovers, menus | Use standard system components and avoid custom backgrounds so Liquid Glass appears automatically |
| Forms and input controls | Prefer standard SwiftUI forms, text fields, pickers, toggles, segmented controls, and buttons |
| Content backgrounds | Use standard materials, gradients, images, and semantic surfaces instead of glassifying the whole screen |
| Rich media overlays | If a custom floating control needs to sit over art or media, prefer clear/regular Liquid Glass only after testing legibility |
| Custom functional clusters | If custom glass is needed, use it sparingly and group related elements rather than glassifying many separate controls |

### Observed
- The Adibasa app has visually rich content backgrounds in Learn, onboarding, chat character media, and level complete.
- Those are the exact places where overusing glass effects could make the UI noisier instead of more native.

### Proposed
- Keep the focus on readable content plus clean functional chrome.
- Use standard system glass for bars and controls first, then selectively evaluate custom glass only for a small number of floating functional surfaces.

### Risks / Unknowns
- Chat media and Learn art may tempt excessive glass overlays that reduce clarity.
- Accessibility settings that reduce transparency will expose weak custom designs quickly.

## HIG Adaptation By Major Pattern
Use the following translations:

| Current Pattern | iOS Interpretation |
| --- | --- |
| Custom bottom nav with selected capsule | Standard `TabView` with system tab bar; do not restyle away from Liquid Glass |
| Splash screen as long bootstrap surface | Standard launch screen + lightweight bootstrap screen |
| Popover lesson start card | Bottom sheet or confirmation card before challenge start |
| Horizontal swipe map paging | Preserve section browsing but make page changes explicit and discoverable; horizontal paging is acceptable if it feels native |
| Sliding lesson overlay over map | Push or animate within Learn tab, but keep clear navigation affordances |
| Draggable correctness result panel | Native bottom-aligned feedback tray/sheet with accessible action button; only use custom glass here if it materially improves the functional layer |
| Alphabet sidebar for dictionary | Prefer searchable list with indexed navigation if data grouping supports it |
| Full/mini chat route swap | Single chat detail with adaptive collapsible media header |
| Bottom-sheet style custom dialog | Use native confirmation dialog/sheet patterns where appropriate |

### Observed
- The learning and chat flows contain the most obvious Flutter-specific interaction patterns.
- Several surfaces are more “custom game UI” than “native app UI.”

### Proposed
- Keep the delight and progression feedback, but route the interaction mechanics through native patterns.
- Document each intentional adaptation in the parity matrix so it is not mistaken for a regression.
- Prefer the system’s current bar, toolbar, sheet, menu, search, and control appearances instead of reproducing pre-Liquid-Glass custom chrome.

### Risks / Unknowns
- Some stakeholders may expect the lesson path and challenge result interactions to feel identical.
- Indexed dictionary navigation may need design iteration depending on how Indonesian/Javanese sorting should behave on iOS.

## Screen-Level Adaptation Guidance
Apply the following guidance while implementing each feature:

| Screen / Flow | Native Guidance |
| --- | --- |
| Onboarding | Keep art and copy, but use native paging, clearer skip/continue placement, and improved permission timing; keep glass effects out of the content-heavy onboarding pages unless a functional control specifically needs it. |
| Login / Register / Reset Password | Center the form less aggressively; use grouped form sections and keyboard-safe submit behavior. |
| Learn browse | Keep the sense of progress and map-based advancement, but ensure navigation state is obvious and back behavior is standard; let tab and toolbar surfaces stay system-led while the map art lives in the content layer. |
| Challenge gameplay | Focus on clarity, one primary action, legible answer states, haptics, and large tappable answer cards; if any custom glass is introduced, keep it limited to a small functional feedback/control surface. |
| Level complete | Keep celebration, but use native spacing and hierarchy rather than a fully custom overlay feel. |
| Dictionary | Make search primary, browsing secondary; use native list affordances, searchable APIs, and empty states. |
| Leaderboard | Use segmented control for metric tabs and native pull-to-refresh; rely on standard bars and controls for the functional layer. |
| Chat | Use standard chat layout, adaptive text input, keyboard avoidance, and a cleaner media header treatment; keep glass treatment in the functional overlay layer, not over every message bubble. |
| Profile / Settings | Use grouped settings/profile layouts; persona editor can be playful but should still feel navigable and accessible. |

### Observed
- The current Flutter screens often prioritize custom composition over native hierarchy.
- The forms and chat input are functional, but not optimized for iOS keyboard/autofill ergonomics.

### Proposed
- Use this table as the design approval baseline during implementation.
- Let user outcomes remain constant while changing the presentation mechanics as needed for iOS.
- Consider Liquid Glass adoption successful when the app feels current on the latest iOS release without looking like a custom translucent skin layered over everything.

### Risks / Unknowns
- The persona and lesson visuals may tempt overly custom solutions; keep native readability and accessibility as guardrails.
- Some screen art may need new crops or layout treatments in the native project.
