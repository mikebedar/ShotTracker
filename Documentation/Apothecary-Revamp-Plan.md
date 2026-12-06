# ShotTracker · Apothecary UI revamp — plan

2026-12-06. "I love that icon art and I'd like to double down on the Victorian apothecary look … use Atelier but skin
it … task Codex with concept art, then follow the solitaire game and make UI storyboards to get precise art from Codex
and build our UI."

## Where we are

- **Icon**: the glass syringe on linen / plum felt (`ShotTracker/Assets.xcassets/AppIcon.appiconset`) sets the look.
- **Concepts** (Codex `image_gen`, prompts kept): `Art/Concept/2026-12-06-apothecary/` — moodboard, Today light / dark /
  restrained, Medications as a drawer cabinet, Detail as a prescription label, History as a ledger, the wizard as an
  intake slip. Codex's own read (README there): the **restrained Today** is the one to live with every day; keep the
  brass for the cabinet, the botanical engraving for the detail page, ruled lines for History.
- **Atelier** (pinned 0.6.0) already gives us the skinning hooks we need, so the revamp is "Atelier + art", not a fork:
  `Typography.family` (`FontFamily`, named faces that still scale with Dynamic Type), the full colour/tone palette,
  radii, border widths, elevation. **0.7.0 adds `SurfaceTreatment.texture`** (paper grain on raised/overlay surfaces):
  upgrade first.
- **Norah's Solitaire's pipeline** (`~/Developer/norahs-solitaire/Documentation/Theme-Authoring/Theme-Workflow.txt`):
  concepts → art-direction doc → exact-size wireframe guides with a prompt each → one Codex `image_gen` per element on
  a transparent canvas → scripted trim / 9-slice → a manifest → SwiftUI. Lessons we keep: never paint variable text;
  legibility beats blending; at accessibility sizes swap art for a plain themed surface; plan which parts are metal
  before generating; keep every prompt next to its PNG; watch file size (their pack is 109 MB — ours must not be).
  Where we differ: ShotTracker keeps **dark mode**, **AX5** (`AccessibilityFitTests`) and **strict contrast**
  (`ShotTrackerThemeTests`), and the widget can only take palette + fonts (it links `AtelierTheme`, not art).

## Principles

1. **Text, status and actions stay native.** Art frames them; it never contains a name, a time, a status word or a
   button title. Status keeps its word + symbol + tone (the concepts' "⚠ Overdue", "🔔 Due", "✓ Taken").
2. **Solid fill under text.** Texture lives in margins, headers and artwork; never behind body text (the dark-mode
   weave under small type was the concepts' weakest point).
3. **Restrained by default, rich where there's room**: Today and the wizard use the restrained cards; Medications,
   Detail and History get one signature material each (brass label holder, engraved plate, ledger rules).
4. **Accessibility first**: at AX1–AX5 and with Increase Contrast, ornament falls back to the plain themed surface;
   Reduce Transparency/Motion respected; nothing interactive smaller than 44 pt.
5. **One theme, opt-out-able**: the apothecary skin is an Atelier theme ("Apothecary"); art draws only under it. The
   current ShotTracker theme and Atelier's built-ins stay in Settings → Appearance, so the plain app is one tap away.

## Stages

### 0 · Pick the direction (you) — done when a concept is chosen
Look at the eight concepts; choose heavy vs restrained per screen (recommendation: restrained Today/wizard, rich
cabinet/detail/ledger). Answer the open decisions below.

### 1 · Art direction — `Documentation/Apothecary-Art-Direction.md`
Prose + numbers, like the solitaire's `French-Salon-Art-Direction.txt`: palette light (ivory paper, ink, plum, brass,
amber/cobalt/green glass) and dark (plum felt, lamplight, aubergine cards) with hex values; materials and where each
may appear; light direction (top-left, as the icon); ornament vocabulary (rules, fleurons, label holders, sprigs);
type (engraved display face for titles only, a readable body face); the never-list (no text in art, no skulls/poison,
no texture under text, no screws/double borders). A prompt template every element job reuses.

### 2 · Theme foundation (code, no art yet) — the app already reads "apothecary"
- Atelier 0.6.0 → 0.7.0.
- `ApothecaryTheme` beside `ShotTrackerTheme` (`Shared/Widget/`, so the widget gets it too): palette from stage 1,
  `FontFamily(display:…, body:…)`, tighter label-like radii, hairline ink borders, paper texture on raised surfaces,
  tones re-solved on the paper (status colours stay distinct and pass `.strict`).
- Fonts: register the chosen faces (see decisions); titles/section headers/navigation titles use the display role.
- Tests: theme contrast (`.strict`, light/dark, increased contrast), AX5 fit with the new faces (serif faces run wider).
- Outcome: every screen already looks like the paper-and-ink restrained concept, before a single generated asset.

### 3 · Storyboards — the precise screens
For each screen, a **storyboard** = the real layout as a guide, painted by Codex to that guide:
1. Capture the real SwiftUI screen under the stage-2 theme (screenshot tour, iPhone 17, light + dark) and export a
   guide: an SVG/PNG at device pixels with the writing rectangles, controls and safe areas marked (from the app's own
   frames, the way the solitaire's `prepare` derives guides from app metadata) + `*.prompt.txt`.
2. Codex paints the storyboard over the guide with the chosen concept + icon as references: same positions, same
   sizes, our real copy. This is the "what it will look like exactly" review image.
3. From the approved storyboard, the element list (stage 4). Screens, in order: Today (list + calendar), Medications,
   Detail, wizard (one step + review), History, then Settings/sheets (refill, confirmation, toasts) lightly.
Stored as `Art/Apothecary/v1/storyboards/<screen>-<appearance>.{guide.svg,guide.png,prompt.txt,png,generation.json}`.

### 4 · Element art — one generation per element
Separate Codex `image_gen` jobs on transparent canvases at exact sizes, each prompt naming the storyboard and the
references (solitaire's `asset-prompt.template.txt` shape). First set (≈20 images):
- **Grounds**: tileable paper (light), tileable felt/wood (dark) — small tiles, not full screens.
- **Card**: dose-card frame (9-slice, light + dark); cabinet drawer plate + brass label holder (9-slice); prescription
  label frame (detail); ledger rule/column ornament (History).
- **Ornaments**: section-header rule with fleuron; title sprig (botanical, light + dark); divider.
- **Medication vessels** (replace the letter avatars, `MedicationArtworkView`): a stoppered bottle (oral) and a vial
  (injection), each in amber / cobalt / plum / green / clear glass, picked from `Medication.avatarHue`; a blank label
  area — the name is never painted. A photo the person took still wins.
- **Empty states / onboarding**: one engraving each (empty cabinet, empty ledger, "all done today").
- **Wizard**: option-card slip frame; the progress rule.
Buttons stay Atelier buttons with the theme's fills (the concepts' Take/Snooze/Skip are plain plum/outline pills — no art
needed). The floating tab bar stays the system's (iOS 27 Liquid Glass; its identifiers can't even be set), tinted.
Pipeline: `Tools/ApothecaryArt/` script (trim, resize to 3× point size, set 9-slice insets, compress — PNG-8/HEIC where
it holds up), output into an **asset catalog** (`ApothecaryArt.xcassets`: dark appearances and slicing are native there,
and app thinning applies). Budget ≤ 8 MB in the app; the widget gets none.

### 5 · Build the skin
- `ApothecarySkin` environment: on when the Apothecary theme is active, off at AX1–AX5 / Increase Contrast (plain
  surfaces), consulted by components — components still take pre-resolved data, no `appDependencies`.
- Components in order: `DoseCard` (frame, vessel, header rule), section headers, `ComingUpRow`/`SimpleDoseRow`,
  `MedicationArtworkView` (vessels), Medications list rows (drawer plates), `MedicationDetailView` header (label +
  engraving), History (ledger rows, `StatGrid` styling), wizard (`OptionCardGroup` styling, progress), `EmptyStateBanner`,
  toasts and `RefillSheet`, Settings (theme picker shows Apothecary first).
- Calendar (`UICalendarView`) keeps native rendering with the theme's colours and the hatched dots.
- Widget: palette + fonts only (no art).

### 6 · QA
- Screenshot tour per screen × light/dark × Large/AX3/AX5 on iPhone 17 and a small phone, contact sheet beside the
  storyboard (`Documentation/QA/Apothecary-<date>/`).
- `AccessibilityFitTests` for every reskinned component; `ShotTrackerThemeTests` for the new theme; atelier-lint on
  touched files; full unit + UI suites; install on SoundWave and live with it a few days before calling it done.

## Decisions

- 2026-12-06, Mike: **"rich everywhere with night mode support, and Iowan font."** Option C of the concept boards:
  brass label holders on every Today card and the wood-framed page (`today-light.png`), the drawer cabinet, the
  prescription label, the ledger; night mode as `today-dark.png` (plum felt, lamplight). This replaces "restrained by
  default" in principle 3: rich on every screen, with principles 1, 2 and 4 (native text, solid fills under text,
  plain surfaces at accessibility sizes) still holding.
- **Titles in Iowan Old Style** (built into iOS: no licence, no bundle), body text stays SF Pro.
- Taken as defaults until Mike says otherwise: Apothecary is the **default theme** for new installs (ShotTracker's
  current theme and Atelier's stay in Settings → Appearance); the **system tab bar** stays (tinted, Liquid Glass);
  **glass vessels** replace the letter avatars when there's no photo.

## Order of work and size

Stage 1–2 is one session (a working themed app, no art). Stage 3 is a Codex batch per screen with a review each.
Stage 4 is ~20 generations + the script. Stage 5 lands screen by screen (Today first), each with tests and screenshots.
