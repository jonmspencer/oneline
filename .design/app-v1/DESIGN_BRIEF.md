# Design Brief: One Line — v1 Core App (iOS)

## Problem

Life is short and I forget most of it. I want to journal, but every journaling attempt dies the same way: the blank page asks for too much, I skip a day, the guilt compounds, and the notebook goes in a drawer. I don't need a better writing tool — I need something that makes the bare minimum feel like enough, so momentum can build. And when I look back, I want to see not just what I wrote, but whether I was actually living a balanced life — feeding my body, mind, spirit, relationships, and work — or just letting weeks blur past.

## Solution

One Line is an archive of your life with a single, massive invitation to add to it. Open the app and you see your past — a calm timeline of every entry you've made — and one unmissable action: write today's line. Tap it and the keyboard is already up. One line is genuinely enough; the app records the date, start time, end time, and duration for you, so even a nine-word entry carries real data. If you're stuck, a "Prompt me" button asks you a randomized question (Where were you today? Who did you talk to?). When you finish, you can tag the entry to the life buckets it filled — Physical, Mental, Spiritual, Social, Professional, or your own — with one tap each, and a quiet balance view shows which parts of your life are getting attention. A single gentle notification each day, at a time you choose, keeps the thread alive. Everything syncs privately to your own iCloud; nobody else — including us — can read it.

## Experience Principles

1. **One line is enough** — Every screen, word, and animation must lower the cost of starting. No titles, no formatting, no required fields, no minimum length. The editor opens writing-ready. Anything that adds a decision before the first word is written gets cut.
2. **The archive is the reward, not the report card** — Progress is shown softly ("3 entries this week"), never as a flame or an unbroken chain to protect. Missing a day costs nothing and is never called out. The pull comes from watching your own life accumulate, not from guilt.
3. **Structure whispers** — Buckets, timestamps, durations, and prompts are captured eagerly but displayed quietly. Metadata serves future reflection; it never competes with the words. (Duration is recorded on every entry but not shown on the entry card by default.)

## Aesthetic Direction

- **Philosophy**: Calm minimal. The interface disappears so the words are everything. Cool near-neutral ground, generous whitespace, restrained type scale, one quiet accent color reserved almost exclusively for the New Entry action. Motion is sparse and physical (gentle spring on the CTA, crossfade between timeline and calendar) — never celebratory confetti.
- **Tone**: Calm, private, unhurried. The app should feel like a quiet room, not a coach.
- **Reference points**: iA Writer (typographic focus, chrome-free editing), Things 3 (whitespace, restraint, one accent color doing all the work), Apple Journal (native calm), the physical "One Line a Day" five-year journal (the spiritual ancestor).
- **Anti-references**: Duolingo (streak pressure, mascot energy), Day One's busier chrome, anything gamified, pastel-gradient wellness apps, social feeds.

## Existing Patterns

Greenfield — the `oneline` repo is empty. Conventions established here become the system:

- Typography: SF Pro (system) throughout; entry body text at a comfortable reading size (~17pt), timeline dates in caption-weight small caps or medium-weight caption. Full Dynamic Type support from day one.
- Colors: Near-white ground (light) / near-black ground (dark) via semantic system colors; ink-primary text; one accent (a deep, calm blue-teal) for the CTA and interactive elements; a muted five-hue family for core buckets (each custom bucket picks from the same muted family). All colors defined once as semantic tokens in an asset catalog.
- Spacing: 4pt base grid; screen margins 20pt; card padding 16pt.
- Components: None exist. SwiftUI, iOS 17 minimum (SwiftData + CloudKit), iPhone-only in v1.

## Component Inventory

| Component | Status | Notes |
| --------- | ------ | ----- |
| TimelineView (home) | New | Reverse-chron entry cards grouped by day → month; the archive. |
| CalendarView | New | Month grid, subtle dot on days with entries; tap day → entries. Secondary view behind a toggle. |
| ViewToggle | New | Timeline ⇄ calendar switch in the nav bar; crossfade transition. |
| NewEntryCTA | New | The massive primary button, pinned bottom, always visible over the timeline. The one loud element in the app. |
| EntryEditor | New | Full-screen, body-only plain text, keyboard auto-raised, placeholder "Just one line." Auto-captures startedAt on open, endedAt/duration on Done. |
| PromptMeButton + PromptCard | New | In-editor affordance; taps cycle randomized questions from a local pool; question inserts as quiet context above the text, not into it. |
| BucketChips | New | Post-Done one-tap tag row (skippable, auto-dismisses). Core five + user customs. |
| BucketBalanceView | New | Quiet balance summary (entries per bucket over recent weeks) reachable from the archive, not shoved at the user. |
| BucketManager | New | Settings screen: core five renamable/hideable but not deletable; add/edit custom buckets. |
| SoftProgressIndicator | New | "3 entries this week" text treatment in the timeline header. No streak counter, no flames. |
| NotificationSettings | New | Single daily reminder, user-chosen time, preview of rotating gentle copy. |
| OnboardingFlow | New | ≤3 screens: promise ("one line is enough"), notification permission ask (with the why), done. No account creation — iCloud is invisible infrastructure. |
| EntryDetailView | New | Read view for a past entry; shows date/time; duration visible here (quietly), editable text; bucket chips editable. |

## Key Interactions

- **New entry**: Tap CTA → editor slides up with keyboard already raised, cursor blinking, placeholder "Just one line." `startedAt` recorded on open. No other UI competes.
- **Finishing**: Tap Done → `endedAt` and duration recorded silently → BucketChips row appears for one-tap tagging (skippable; dismisses on tap-away or after tagging) → editor dismisses, new entry animates into the top of the timeline. That arrival animation is the reward moment — smooth, satisfying, brief.
- **Prompt me**: In the editor, a quiet "Prompt me" affordance above the keyboard. Tap → a randomized question appears above the text area; tap again → next question. The question is saved with the entry as context.
- **Empty entry abandoned**: Swipe down with no text → discard silently, no confirmation, no record. Never punish an aborted start.
- **Timeline ⇄ calendar**: Toggle in nav bar, crossfade, position preserved. Calendar days with entries get a small dot; empty days are visually neutral — never marked as failures.
- **Daily notification**: Fires at the user-chosen time with rotating gentle copy ("What's one line about today?"). Tapping it deep-links straight into a new entry with keyboard up — notification to writing in one tap.
- **Soft progress**: Timeline header shows "N entries this week" (and nothing when N=0 — absence of praise, never presence of guilt).

## Responsive Behavior

iPhone-only, portrait-first (landscape supported but unoptimized). Layout must hold from iPhone SE to Pro Max: the CTA stays thumb-reachable and pinned above the home indicator; the editor respects the keyboard safe area at all sizes; timeline cards are full-width with fixed margins. All text scales with Dynamic Type up through accessibility sizes — the CTA grows rather than truncating. iPad and macOS are out of scope but nothing should hard-code iPhone dimensions.

## Accessibility Requirements

- Full Dynamic Type support including accessibility sizes; layout reflows, never truncates entry text.
- VoiceOver: every control labeled; timeline entries read as "date, first line, duration"; CTA is the first element in reading order after the nav bar; bucket chips announce selected state.
- Contrast: 4.5:1 minimum for all text in both light and dark mode (both modes ship in v1 via semantic colors); bucket hues never used as the only differentiator (always paired with labels).
- Reduce Motion: replace the entry-arrival animation and crossfades with opacity fades.
- Keyboard/focus: editor focus lands in the text field automatically; Done reachable without dismissing the keyboard.

## Out of Scope (v1)

- **Photos, video, audio** in entries (paid tier, later).
- **Location awareness** and place-based prompts (paid tier, later; will use CLVisit, not continuous tracking).
- **Insights, memories, and pattern surfacing** — needs months of real data first. The schema (timestamps, durations, buckets, prompt used) is designed now so insights are computable later.
- **Day mode / "on this day"** five-year lookback — cold-start dead until year two; a "one month ago" teaser may ship in v1.x.
- **Action tags** ("rode my bike", "listened to an album") — v1.x, layered onto the bucket system.
- **Breathing exercises and warm-up tools** — later, addable as things-you-did.
- **Streak mechanics beyond soft weekly counts** — deliberately excluded, not deferred.
- **Paywall/monetization UI** — v1 is free; the tier split arrives with media/location.
- **Android, iPad, macOS, widgets, watch app** — iPhone only.
- **Accounts/login** — iCloud sync only; no server of ours exists.
