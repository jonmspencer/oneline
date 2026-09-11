# One Line — Design Direction (from Figma)

**Source of truth: the Figma file** — https://www.figma.com/design/9mog4UB6OGFceTn9W2hu4E/Untitled?node-id=1-772 ("Flow 1": Main, Clicked Primary CTA, Prompted).
This supersedes ALL earlier visual-system decisions (the six palettes, typeface themes, PP Watch titling system, the theme selector, the fills/borders rules). Product decisions (activities → buckets, mood, prompts, multi-entry days, anti-streak principles) still stand unless the Figma work says otherwise. Values below are extracted verbatim from the file — when in doubt, the file wins.

## Typeface

**PP Nikkei Journal** — the only app typeface.
- **Light 20px** — display voice: "Write just one line..." placeholder, "Hi, Jon" greeting, prompt bubble text.
- **Regular 16px / 1.1** — pill button labels.
- **Regular 14px** — dates, times, header labels ("First entry today"); entry body at 14px / 1.2.

(PP Watch Semibold 12 appears only inside the mocked iOS status bar, in `#003049`.)

## Color

- Ground: white `#FFFFFF`; ink and pills: black `#000000`.
- Hairlines: `rgba(0,0,0,0.1)` 1px. Placeholder text: `rgba(0,0,0,0.4)`.
- Accent: **`#005CFF`** — the Save pill; prompt bubble fill `rgba(0,92,255,0.1)` with `#005CFF` text.
- Atmosphere: a soft blue-gray cloud image, `blur(~111px)`, rotated ≈ −5.7°, floating behind the white surfaces (asset "Untitled 5" in the file).

## Components

- **Primary Entry CTA (home)** — white card, radius 32, 359×283, padding 32 (24 bottom). Contents top-to-bottom: placeholder (20 Light), then pinned to the bottom: pill row → hairline → date footer ("Sunday, August 30", 14 Regular, padding-top 16).
- **Pill button** — radius 100, padding 8 vertical / 10 left / 18 right; 24px lucide icon + 16px white label; black fill. Instances: "Prompt Me" (lightbulb), "Activity" (circle-plus).
- **Save pill** — same geometry mirrored (18 left / 12 right), fill `#005CFF`, label "Save" then lucide `circle-check-big`.
- **Editor** — full-screen white sheet, top corners radius 32, over the atmosphere. Header row: "First entry today" (14) + Save pill, hairline below. Body: optional prompt bubble, then entry text / placeholder at 20 Light. Bottom: pill row → hairline → date left / time right (14). Padding: 16 x, 20 top, 40 bottom.
- **Prompt bubble** — chat-bubble: fill `rgba(0,92,255,0.1)`, radius 16 on all corners except top-left 0, padding 16×8, text 20 Light `#005CFF`, max width ~266.
- **Home header** — 1px black rule stretching left + "Hi, Jon" (20 Light) + 48px avatar circle, padding 24.
- **Entry list** — flat, no cards, no bucket dots: hairline-top rows at 24 x-padding; date left + time right (14 Regular), entry body 14/1.2 below.

## Notable changes from the old mockups

- No FAB and no dashed today-slot — the big white CTA card *is* the entry point.
- Entries are flat typographic rows, not cards.
- Prompts render as a chat bubble in the editor ("Prompt Me" summons one).
- "Save" (with check icon) instead of "Done".
- Personal greeting ("Hi, Jon") + avatar on home.
- One look — no palette/typeface themes.
- Not yet designed in this direction: tagging/mood flow, calendar, settings, entry detail.

## Flow 1 as read on 2026-09-02, after Jon's step-1 simplification (section `1:772`, five frames)

Reference render: `flow1-figma-2026-09-02.png`. Exported icons/atmosphere image live in `assets/figma/`.

**Removed since the first read the same day:** the Add Activity screen, the Activities pill (still in the component but hidden), and the duplicate bottom Entry Header. The bottom block is now a component, **Prompt Bottom Row** = **Prompt Action Bar** (only the "Prompt Me" pill, black, lightbulb) → 16px gap → **Prompt DateTime** (hairline-top, padding-top 16, date left / time right, 14 Regular). The Main card now shows the time too ("Sunday, August 30" / "11:00pm").

1. **Main** (`1:147`) — atmosphere + home header ("Hi, Jon" 20 Light, 48px white avatar disc, 1px black rule to the left, 24px padding) + CTA card (white, radius 32, 359×283, padding 32 / 24 bottom): placeholder "Write just one line..." (20 Light, black), then pinned to the bottom the Prompt Bottom Row. Empty 98px frame below the card (`1:633`) — nothing designed in it.
2. **Editor, filled, keyboard down** (`1:362`) — white sheet, top radius 32, over the atmosphere. Header: centered "Glad you're here, Jon" (14 Regular) with a 48px `#005CFF` circle Save button (lucide `check`, white, 1.4 stroke) at right and an invisible twin at left to keep the title centered; hairline below (padding-bottom 16). Body 20 Light / 1.4 black. Bottom: Prompt Bottom Row. Sheet padding 16 x, 16 top, 40 bottom.
3. **Prompted, keyboard up** (`1:694`) — Prompt row under the header: chat bubble (fill `rgba(0,92,255,0.1)`, radius 16 except top-left 0, padding 16×8, 20 Light / 1.2 `#005CFF`, flexible width) + 48px outlined circle (`#005CFF` 1.4px border, lucide `refresh-ccw` in `#005CFF`) to re-roll. Below: placeholder in `rgba(0,0,0,0.4)`. Prompt Me pill sits just above the keyboard; **Prompt DateTime is hidden while the keyboard is up**.
4. **Prompted, keyboard down** (`1:2560`) — same with keyboard dismissed; date/time visible; sheet top padding 20.
5. **Typed, keyboard up** (`1:3311`) — body text over the keyboard; date/time hidden.

Icons are lucide, 24px, 1.4 stroke.

### Added to Flow 1 later on 2026-09-02: editing a past entry (`37:1628`) and an atmosphere test (`26:1461`)

- **Edit existing entry** (`37:1628`) — same white sheet. Header has **no title**, just the Save circle (invisible twin at left). Under the hairline: the entry's own date / time row (14 Regular, padding-top 16, **no** rule above it), then the original line (20 Light / 1.4, black), 23px gap, then a hairline-top date / time row showing **now** ("Wednesday, September 2 / 10:12pm") and a placeholder **"Something more to add?"** in `rgba(0,0,0,0.24)` 20 Light. So a past entry is not rewritten — it is appended to, with its own timestamp. Bottom row: only the date / time footer (original entry's date), **no Prompt Me pill**. Built as `EditorView.Mode.existing`; the addendum persists as `EntryAddition` under the entry.
- **Main** (`26:1461`) — empty frame with only the atmosphere image set to blend-mode **multiply**; no UI. Treated as a rendering experiment, not built.

- **Later still on 2026-09-02:** the home header ("Hi, Jon" + rule + avatar) was **removed from Main** (`1:147`); the card now sits directly under the status bar. New frame `37:1745` = the edit screen when the addendum falls on the **same day** as the entry: its break shows only the time, right-aligned, no date. Jon's rule (chat): within **6 hours** of the block's start there is no break at all — you keep writing in the primary line.

- **Renamed / updated 2026-09-02 (late):** `37:1628` is now "Edit entry on a new day", `37:1745` is "Edit entry same day > 6 hours later". Both bottom rows are a **stats footer**: hairline, "Journaled 41 minutes" left, "Viewed 23 times" right (14 Regular), no Prompt Me. Jon (chat): on the same day, **within** the 6-hour window, keep the Prompt Me action bar — the line is still today's. Built: `viewCount` and `journaledSeconds` on Entry; `StatsFooter` in the two settled states.

- **Jon's answers (chat, 2026-09-02):** "Journaled" = minutes the entry is open **and actively edited** (built: time between keystrokes while focused, pauses capped at 2 min). "Viewed" counts reopens only, after the line exists. Existing entry → no header text; new entry → a **random very short encouraging greeting** (`Greetings.swift`). The prompt bubble is **current-day only**: dropped once the day is over. Stats footer hides under the keyboard like the date row.

- **Rule (Jon, chat):** a date never appears twice on the same entry. Each break shows the date only if it differs from the block above it; an existing entry's bottom row is therefore the stats footer (date already shown at the top), with the Prompt Me pill kept above it while today's block is open.

- **`39:1801` "Edit entry within 6 hours" (2026-09-02, latest):** title-less header, entry date / time, the line editable, nothing else — **no Prompt Me pill**, no addendum block. Bottom row (frame updated later the same evening): **Prompt Me pill**, then hairline + **"Journaled 2 minutes"** only (no "Viewed"). Built: pill + `StatsFooter(showsViews: false)` while the latest block is open.

- **Prompts bake in (Jon, chat):** a prompt can be re-rolled only while its block has no text; once the line is written the prompt is part of the entry and the refresh button disappears. Prompt Me on a written line adds a **new prompted block** below it (an `EntryAddition` with `prompt`), which takes the cursor. Blocks begun inside the previous block's 6-hour window show no date / time break. Unanswered prompt blocks are dropped on save or dismiss.
- **Day model (Jon, chat, 2026-09-02, latest):** the record is now a **Day**, not an entry. The card always opens today; past days are listed below it and stay editable. **Midnight is the boundary** (local calendar day). Inside a day the 6-hour rule decides breaks; after midnight a block added to yesterday shows a **date + time break immediately**. Editor modes: `fresh` (today, nothing written: greeting, Prompt Me, date footer) and `existing` (first line exists, today or past: no title, date at top, stats footer; within 6h on the same day the line stays open and the footer shows journaled time only). Models: `Day` (`date` = start of day, first line, prompt, stats) + `DayBlock` (text, prompt, createdAt).

- **Saved day card (`42:2099`, 2026-09-02 late):** past days on Main are white cards (radius 32, padding 32 / 24 bottom, 16 gap): the day's first line in 20 Light with a **"Read more"** tail in `rgba(0,0,0,0.4)`, then hairline + date left + **"1,236 words"** right (14 Regular). No pill. Cards are stacked under today's card with 24 spacing and 17 side padding. Main also shows an exploratory date / word-count row outside the card (`42:2129`, 48px padding, hairline) — not built.

- **Gradient ground + accent (Jon, 2026-09-02, latest):** the blurred image and the flat `#005CFF` are replaced by a code-drawn warped gradient from six stops — `0F2F65` navy, `E687D8` pink, `347BD1` blue, `6890E2` periwinkle, `07265C` deep, `A88BDF` lavender — with a grain overlay (reference: Jon's gradient-tool export, "Sharp Bézier / circular warp"). Save circle, outlined refresh / X, prompt text and bubble wash use a navy→blue→periwinkle→lavender linear run. Status bar is light content.

- **Home update (`1:147`, 2026-09-03):** over the gradient: a **streak pill** ("223 Day Streak", lucide flame 16, **14 Regular** white, white 10% capsule, padding 12×6), then **"Today never / happens again"** (32 Light, white) with a **98×98 radius-32 profile picture** at right; a white-20% hairline + **"September 2026"** (14 Regular white); a horizontal **dates row** of 60×60 circles (day 20 Light over weekday 10 Regular; white 10% fill, 20% for days with a line, today solid white with black text) ending on today, gap 4; then the card, now at 24 side padding, placeholder copy **"Just write one line..."**. Saved-day cards continue below (assumed).

- **Dates row is a selector (Jon, chat, 2026-09-03):** tapping a day selects it (solid white; today keeps a thin ring when not selected) and Main shows **only that day's entry** under the row — today's card, a past day's saved card, or a quiet "Nothing written on …" note. The full list of past days is gone.

- **Date component states (`46:2373`):** Selected = white fill, 1px white border, black text; Default (has a line) = white 10% fill, **1.4px border at white 20%** (updated 2026-09-03), white text; No Entry = black 25% fill, white 40% text, no border. Month/year label above the row follows the visible dates as the row scrolls.

- **Retroactive lines (Jon, chat, 2026-09-03):** selecting a past day with nothing on it shows the writing card ("Add a line for August 30...") instead of an empty note. The line is filed under that day but stamped with the **current date and time** when written; it opens in the fresh editor with greeting and Prompt Me.

- **Headline greeting (2026-09-03):** the headline is now three lines ending in the user's name — "Today never / happens again, / Jonathan" (32 Light, line-height 1) — and Jon asked for it to be a **randomized greeting**; pool in `Greetings.headlines`. Streak pill → headline gap is 8. Display name default is "Jonathan".
