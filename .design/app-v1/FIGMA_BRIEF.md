# One Line — Design Brief for Figma Iteration

> **SUPERSEDED (2026-08-30, later the same day):** the visual system in this document — the six palettes, typeface themes, PP Watch titling, theme selector, fills/borders rules — was replaced by Jon's Figma iteration. See `DIRECTION.md` and the Figma file itself. Product sections (§1, §2 product items, §7) remain useful history.

*v1 iOS app · updated 2026-08-30 · source of truth for the Figma exploration phase.*
*Companion artifacts: the [mockups canvas](https://claude.ai/code/artifact/d9d77c35-7dc5-41c9-b182-c369fadfa951) (36 artboards, 6 screens × 6 themes), `DESIGN_BRIEF.md` (original product brief), `PROMPTS.md` (prompt pool).*

---

## 1. The product in one paragraph

One Line is an archive of your life with a single, unmissable invitation to add to it. Open the app and you see your past — a calm timeline of every entry — and one action: write today's line. One line is genuinely enough; the app records date, start/end time, and duration silently. After writing, you can optionally log how you feel now (5-step mood) and list what you did — activities, each tagged to a life bucket (Physical, Mental, Spiritual, Social, Professional, + custom). No streaks, no guilt, no gamification. iCloud-private, no accounts. iPhone-only, SwiftUI, iOS 17+.

**Experience principles (unchanged from v1 brief):**
1. **One line is enough** — everything lowers the cost of starting; nothing adds a decision before the first word.
2. **The archive is the reward, not the report card** — soft progress ("4 entries this week"), never streaks; missing a day costs nothing and is never marked.
3. **Structure whispers** — timestamps, durations, moods, activities, and buckets are captured eagerly, displayed quietly.

## 2. What is settled vs. open

**Settled (don't re-litigate in Figma; iterate within these):**
- Absolute palette rule (see §4) and the six palettes.
- Typeface system: PP Mori default; PP Nikkei subfamilies as theme options; PP Watch for all small titling.
- Themes are chosen on a dedicated Theme selector page (Settings → Theme), not inline switches.
- New Entry = bottom-right circular plus FAB **plus** a full-width empty "today" slot at the top of the timeline.
- No timeline⇄calendar toggle icons in the nav (the old hamburger/calendar toggle is rejected).
- Editor opens empty: no default prompt; "Prompt me" and "Add activity" are filled accent pill buttons above the keyboard.
- Buckets hang off **activities**, not entries. Post-Done sheet: mood → activities → bucket per activity.
- Mood question copy: **"How do you feel now?"** (present-moment, not retrospective).
- Days can hold multiple entries; time joins the day caption only on multi-entry days.
- Minimalism: no shadows, no gradients, no transparency mixes; fills first, borders only when a fill can't distinguish a shape.

**Open — this is what Figma iteration is for:**
- How you get between timeline and calendar (candidates: horizontal swipe, tapping the month label, pull-down calendar scrubber).
- Undesigned screens: Entry detail, Bucket balance view, Bucket manager, Onboarding (≤3 screens), Notification settings.
- Whether/how mood shows on timeline cards (currently captured but not displayed).
- Bucket-to-color assignments within each palette (5 hexes × 6 buckets forces repeats — current picks are provisional).
- Legibility passes on low-contrast pairings (e.g. steel-on-cream captions in Crimson).
- The today-slot's visibility in light themes (currently a hairline-bordered card with placeholder).
- The mood face glyphs (current: 5 stroke faces; alternatives welcome — never emoji).

## 3. Typography

| Role | Face | Size / weight | Notes |
|---|---|---|---|
| Screen title ("One Line", "Settings", "Theme") | Theme typeface | 28 / 700 | Semibold file covers 600–700 (deliberate: calm, no Extrabold) |
| Month header ("August 2026") | Theme typeface | 20 / 600 | |
| Entry body / editor text / rows | Theme typeface | 17 / 400 | Line-height 1.45–1.5 |
| Controls, chips, buttons, activity names | Theme typeface | 15 / 500–600 | |
| Micro-headers ("How do you feel now?") | Theme typeface | 13 / 600 | Sentence case |
| **All small titling** | **PP Watch Semibold** | 12 / 600 / +1.2 tracking; 11 / 600 / +0.8 | Month labels (AUGUST), day captions (SAT 29 · 7:41 PM), timestamps, weekday letters, settings section labels. Always Watch, regardless of theme typeface |

- Theme typefaces: **PP Mori** (default), **PP Nikkei Maru**, **PP Nikkei Journal**, **PP Nikkei Pacific**, **PP Nikkei Line**. Weights used: Regular (400) and Semibold/Heavy (600–700).
- Files: `assets/fonts/PPMori/`, `assets/fonts/Nikkei/`, `assets/fonts/PPWatch/` (woff/woff2; get OTFs from the same licenses for Figma).
- Ship with full Dynamic Type support; layouts reflow, never truncate entry text.

## 4. Color — the absolute palette rule

**Within a theme, every color on screen is one of that palette's five flat hexes. Nothing else.** No alpha/transparency mixes, no shadows, no gradients, no derived tones, no plain white/gray/black. Depth and grouping come from spacing and solid fills; a 1px hairline border appears on cards **only in light themes**, because those palettes have no second light hex to fill cards with. Dark themes distinguish cards by solid fill and use no borders.

### The six palettes and role assignments

| Role | Crimson (default) | Olive | Violet (dark) | Slate | Mint (dark) | Dusk |
|---|---|---|---|---|---|---|
| Ground | `FDF0D5` | `FEFAE0` | `2C0735` | `FDFDFF` | `4A0D67` | `F2E9E4` |
| Card fill | = ground | = ground | `4E148C` | = ground | `473198` | = ground |
| Card border (light only) | `669BBC` | `DDA15E` | — | `C6C5B9` | — | `C9ADA7` |
| Ink (primary text) | `003049` | `283618` | `97DFFC` | `393D3F` | `5DFDCB` | `22223B` |
| Secondary text | `669BBC` | `606C38` | `858AE3` | `546A7B` | `EEC584` | `4A4E69` |
| Captions (PP Watch) | `669BBC` | `BC6C25` | `858AE3` | `62929E` | `EEC584` | `9A8C98` |
| Separators | `669BBC` | `DDA15E` | `613DC1` | `C6C5B9` | `473198` | `C9ADA7` |
| Accent (FAB, buttons, selection) | `C1121F` | `606C38` | `858AE3` | `62929E` | `F2545B` | `4A4E69` |
| On-accent | `FDF0D5` | `FEFAE0` | `2C0735` | `FDFDFF` | `4A0D67` | `F2E9E4` |
| Disabled / faint | `669BBC` | `DDA15E` | `613DC1` | `C6C5B9` | `4A0D67` | `C9ADA7` |
| Placeholder | `669BBC` | `DDA15E` | `858AE3` | `C6C5B9` | `EEC584` | `9A8C98` |
| Calendar entry dot | `669BBC` | `DDA15E` | `858AE3` | `62929E` | `EEC584` | `C9ADA7` |
| Future day number | `669BBC` | `DDA15E` | `613DC1` | `C6C5B9` | `473198` | `C9ADA7` |

### Bucket hues per palette (provisional — iterate)

| Bucket | Crimson | Olive | Violet | Slate | Mint | Dusk |
|---|---|---|---|---|---|---|
| Physical | `780000` | `BC6C25` | `858AE3` | `546A7B` | `F2545B` | `C9ADA7` |
| Mental | `003049` | `283618` | `613DC1` | `393D3F` | `EEC584` | `22223B` |
| Spiritual | `C1121F` | `DDA15E` | `4E148C` | `C6C5B9` | `4A0D67` | `9A8C98` |
| Social | `669BBC` | `606C38` | `97DFFC` | `62929E` | `5DFDCB` | `4A4E69` |
| Professional | `003049` | `283618` | `613DC1` | `546A7B` | `EEC584` | `9A8C98` |

Five hexes across six buckets forces repeats; color is never the only bucket differentiator (always paired with labels). Selected bucket chips fill with the bucket's hue; the label uses the palette's ink or ground, whichever contrasts.

## 5. Layout system

- 4pt base grid. Screen margins **20**. Card padding **16** (radius 12); activity rows padding 12×14 (radius 10); chips radius 100 (pill).
- FAB: 56×56 circle, accent fill, bottom-right, 20 from right, 40 from bottom (above home-indicator space).
- Hit targets ≥44pt. Status bar and keyboard areas left empty in mocks — the OS draws them.
- Frame: 390×844 (iPhone 15/16 class); must hold SE→Pro Max; CTA stays thumb-reachable.

## 6. Screens (current state on the canvas)

1. **Timeline (home)** — Large title + quiet ellipsis (no view toggle). Soft progress caption ("4 entries this week", hidden at 0). Empty **today slot** at top: day caption + accent plus + "Just one line." placeholder. Entries as cards grouped under PP Watch month labels (AUGUST, JULY); each card: day caption (+ time on multi-entry days), quiet bucket dots top-right, one-to-two-line entry text. FAB bottom-right.
2. **Editor** — Sheet with grabber; date left, Done (accent) right. Empty state: blinking accent cursor + "Just one line." placeholder. Bar above keyboard: **Prompt me** and **Add activity** filled accent pills + quiet Watch timestamp. Prompt appears only when asked; swipe-down with no text discards silently.
3. **Tagging (post-Done)** — Entry text on top. Sheet: "How do you feel now?" + 5 stroke faces (selected sits in a filled accent circle) → "What did you do?" + activity rows (finished row shows its compact bucket tag; active row shows the full chip run with the selection filled) → "Add another…" row. Skip is always one tap.
4. **Calendar** — Same header as timeline. Month + chevrons, Watch weekday letters, grid with quiet dots on entry days (single dot even for multi-entry days), today's number in accent, selected day filled accent circle. Below a separator: the day's entries (times as captions). FAB stays.
5. **Settings** — Back chevron + title. THEME row ("Crimson · PP Mori" →), DAILY REMINDER (time row), BUCKETS (manage row).
6. **Theme selector** — TYPEFACE list (each name set in its own face, check on active) + PALETTE two-column tile grid (each tile drawn entirely in its own palette: name, "Just one line." sample, five swatches, check on active).

## 7. Key interactions (from the product brief, still true)

- Tap FAB or today slot → editor slides up, keyboard already raised, `startedAt` recorded.
- Done → `endedAt`/duration recorded silently → tagging sheet (mood + activities, both skippable) → entry animates into the top of the timeline (the reward moment; Reduce Motion → opacity fade).
- Daily notification at a user-chosen time, gentle rotating copy, deep-links straight into a new entry.
- Empty entry abandoned → discarded silently, never a confirmation.

## 8. Accessibility floor

4.5:1 for primary text in every theme (several secondary/caption pairings currently sit below — flagged as open work); VoiceOver labels on everything (timeline card = "date, first line, duration"); bucket hues always paired with labels; Dynamic Type through accessibility sizes; Reduce Motion honored.

## 9. Out of scope for v1 (unchanged)

Photos/video/audio, location, insights/memories ("on this day"), action-tag taxonomy beyond activities, streak mechanics, paywall, Android/iPad/watch/widgets, accounts.
