# ShotTracker · Apothecary art direction

v1, 2026-12-06. The reference images are the app icon (`ShotTracker/Assets.xcassets/AppIcon.appiconset`) and the rich
concepts in `Art/Concept/2026-12-06-apothecary/` (`today-light.png`, `today-dark.png`, `medications-light.png`,
`detail-light.png`, `history-light.png`, `wizard-light.png`, `moodboard.png`). Decisions: `Apothecary-Revamp-Plan.md`.

## Identity

A Victorian dispensary, kept by someone careful: ivory paper and linen, engraved labels, brass label holders, glass
bottles in amber, cobalt and plum, mahogany drawers, a ruled ledger. By lamplight at night: plum felt, aubergine card,
warm ivory lettering. Rich and tactile, never gothic: nothing that suggests poison, illness or alarm. It is a health
app opened every day, so every ornament gives way to the name, the time and the Take button.

## Palette

Sampled from the concepts (k-means over `today-light`, `today-dark`, `medications-light`, `history-light`), then
adjusted for contrast; `ApothecaryTheme` holds the final values and `ShotTrackerThemeTests` holds them to `.strict`.

| Role | Light ("day") | Dark ("night") | Material |
|---|---|---|---|
| Page ground | `#F2E3CF` | `#1E0E16` | linen / plum felt |
| Card | `#FBF2E4` | `#2E1722` | label paper / aubergine card |
| Subtle | `#EFDFC8` | `#3A2130` | |
| Sunken | `#E7D4BB` | `#14080E` | |
| Ink (primary text) | `#2E1A22` | `#F4E4CD` | iron-gall ink / lamplit ivory |
| Secondary text | `#5C4448` | `#D2BBA2` | |
| Tertiary text | `#6A5450` | `#B09A88` | |
| Hairline | `#D8C3A8` | `#4A3040` | |
| Strong border / brass | `#8A6A45` | `#A8834F` | brass |
| Tincture (accent) | `#6A3F7E` | solved | the icon's purple liquid |
| Wood | `#5A2C1E` / `#743B26` | same | mahogany (art only) |
| Amber / cobalt glass | `#A2622A` / `#2C3E8F` | same | vessels (art only) |

Status tones (word + symbol + tone, never colour alone): overdue = oxblood, due = amber lamp, taken = apothecary
green, taken late = the teal ShotTracker had, skipped = pewter, snoozed = lavender, upcoming = cobalt.

## Type

- **Titles, section headers, the medication name on a label, big figures (93 %, 8 days)**: Iowan Old Style (built
  into iOS; Atelier's `FontFamily(display:)`, so it scales with Dynamic Type). Section labels in small caps tracking
  (`OVERDUE`, `TAKE NOW`) as in the concepts.
- **Everything else** (times, buttons, body, badges): SF Pro, as now.
- Never paint type into art, except fixed engraved words a storyboard approves (none planned).

## Materials and where they go

- **Brass label holder** (a frame with a top tab carrying the section name): Today's dose cards, the cabinet's drawer
  plates. One edge, one highlight, two small fixings at most; no double borders, no rows of screws.
- **Wood**: the page frame of Today (a thin moulding top and bottom), the cabinet's drawer fronts. Never behind text.
- **Label paper**: every card's ground (solid colour, with Atelier's paper grain at a few percent); the detail page's
  prescription label with a hairline double rule and a fleuron.
- **Ledger**: History's ruled lines and column rules in faint ink; cloth binding on the masthead only.
- **Glass vessels**: each medication's artwork when it has no photo: a stoppered bottle (oral), a vial (injection), in
  amber / cobalt / plum / green / clear by the medication's hue. A blank label area: the name is never painted.
- **Botanical engravings**: line art in ink at low contrast beside titles and on the detail page; one sprig per screen.
- Light comes from the top left, as in the icon. Shadows are soft and short.

## Night

The same layout and materials on plum felt; brass and glass catch narrow lamplight reflections. Trim is dimmer than
the text (the concept's bright brass outlines draw the eye from the due time: tone them down). Text always on a solid
fill; no weave under small type.

## Never

Text, times, statuses or button titles inside generated art · texture under body text · skulls, poison labels,
blood, drips, red crosses · screws in rows, double borders, bright metallic outlines around every element · a painted
tab bar · ornament that makes a row taller than the text needs at accessibility sizes (fall back to the plain card).

## Prompt template (every element job)

```
Use case: ShotTracker UI element, Victorian apothecary, <element>.
References: AppIcon-Light.png, AppIcon-Dark.png, the approved storyboard <file>, Art direction v1.
Canvas: <w>×<h> px, true transparent background. Protected areas (clean, flat <colour>, no marks): <rects>.
Stretch: only quiet texture may cross <cuts>; ornaments inside the corners.
Material plan: <part → brass | paper | wood | glass | ink>. Light from the top left.
Palette: <hexes from the table>. No text, no letters, no numbers.
Appearance: <day | night>.
```
Record each job next to its PNG as `<name>-generation.json`: `{"tool", "prompt", "references", "path", "notes"}`.
