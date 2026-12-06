# Today · apothecary storyboards

These are the Today list at its captured scroll position on iPhone 17. Each image is 402 × 874 pt at 3×. Coordinates below are in points from the upper-left corner of the screen.

| Appearance | Screen | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [Today by day](today-light.png) | [40% light guide](today-light.overlay.png) | Ivory linen shows through the margins. A mahogany lip caps the page. One warm brass rim holds each flat ivory dose label. Dark ink and the oxblood Take action carry the first two rows. |
| Night | [Today by night](today-dark.png) | [40% dark guide](today-dark.overlay.png) | Plum felt surrounds flat aubergine labels. Narrow lamplight reflections pick out the holder and glass below the brightness of the ivory letters. Muted rose and ochre paper distinguish the overdue and due badges. |

## Reading the overlays

Each proof puts its corresponding guide over the storyboard. Both screens were also inspected at 50% guide opacity. The status bar, List/Calendar switch, dose copy, SF Symbols, counts, supply meter and floating tab bar use the original guide coordinates. At the right-hand straight runs of the frames, the strongest painted rail falls within 2 pt of the guide edge. The glass stoppers and rounded pill ends change silhouette inside their original slots.

| Anchor | Guide position and size |
| --- | --- |
| List/Calendar switch | Centered at x 201, top 61, about 121 × 48 |
| Today title | Ink begins around x 16, y 128. Its descender reaches y 158. |
| Overdue 2 / Take Now 1 | Left at x 16, with visible lettering near y 190 / 645 |
| Dose holders | x 16, width 370. Tops at y 223, 404 and 679. First two heights are 169 and 211. Metformin continues below the viewport. |
| Avatar / medication name | Avatar slot x 32, 44 × 44. Names start at x 88. |
| Action rows | x 32, 147 and 263. Each action is about 107 × 44. Rows start at y 332, 493 and 787. |
| Floating navigation | x 20, y 791, about 362 × 63. It overlaps the Metformin actions. The supply count and home indicator remain visible below. |

## Deliberate differences from the guides

- The title uses Iowan Old Style Bold. Its overall ink bounds match the guide, while the serif letterforms separate in the overlay. The sprig occupies the empty space immediately to its right. The section headings retain their captured mixed case. The additional holder tabs carry the same section names in tracked capitals.
- The centered tab rises about 7 pt above the nominal card top. This uses existing space between cards and keeps the two independent section headings and their counts in reading order.
- Amber, cobalt and plum bottles replace the P, L and M tiles, respectively. The narrower glass silhouette leaves air within each 44 pt artwork slot. Green belongs to the same vessel family and would be used for a medication with that hue.
- The status badge keeps its original word and location inside a clipped paper tag. The button silhouettes gain rounder ends inside the same action rectangles. In night mode the overdue Take action pairs ivory text with solid oxblood.
- Each capture retains its own data. Day shows 12:27, At 10:27 AM, a 2:27 PM deadline and 28 tablets left for Metformin. Night shows the corresponding 12:28, 10:28 AM, 2:28 PM and 29 tablets. In both, Lisinopril shows its meter and **7 tablets left** on one line, with the warning symbol and **Running low** on the next. The floating tab bar keeps the guide’s partial view of the third action row.

## Art cuts for the next stage

Use day and night appearances for each material. Keep names, times, status, counts and actions live. The hero title, headers, tab lettering and drug names use Iowan Old Style. The status bar, badges, strengths, schedules, actions, supply information and navigation use SF Pro.

| Element | Appearance and approximate size | Cut and protected areas |
| --- | --- | --- |
| Page ground | Ivory linen by day, plum felt by night. Allow about 100 × 100 pt for a repeat sample. | Fixed-scale seamless tile. Feather to solid page colour beneath the status bar, title and section headings. Keep threads out of glyphs and counts. |
| Top moulding | A polished horizontal mahogany lip, 402 × 5–6 pt here. Light catches the upper-left edge. | Horizontal 3-slice or repeat the quiet middle. Keep its full height fixed and clear the entire status row. |
| Dose label holder | Clipped brass corners and one rolled edge. Shown at widths of 370 pt and heights of 169 / 211 pt. Day insert #FBF2E4, night insert #2E1722. | 9-slice the frame with about 12 pt corner caps, preserving highlights at all four corners. Use flat paper throughout the center. Reserve the full 16 pt inner padding for content. Mount the top tab separately so width changes preserve its proportions. |
| Section tab | Centered brass-edged slip, about 72–76 × 14–16 pt, straddling the top edge. The night slip is smoked bronze. | Horizontal 3-slice with fixed shaped ends, or use the horizontal band of a 9-slice. Leave roughly 54 × 10 pt clean at the center for live OVERDUE or TAKE NOW. |
| Oral medication bottles | Amber / Prednisone, cobalt / Lisinopril, plum / Metformin. Green is the fourth colourway. Faceted glass stopper, blank paper label and a short shadow. Visible glass about 23 × 41 pt within a 44 × 44 pt slot. | Fixed transparent art, one hue per asset and matched appearances. Include room for the shadow. Leave the entire label blank. The medication name starts in its own column. |
| Title sprig | One fine botanical engraving about 47 × 37 pt, in plum ink by day and muted copper-ivory by night. | Fixed transparent art. Keep clear space between the stem and the title descender. The title stays on the page’s solid field. |
| Engraved status tag | Shallow clipped paper slip. Overdue about 60 × 16 pt, Due about 33 × 16 pt. Warm paper by day, rose or ochre by night. | 9-slice, with 3–4 pt protected end caps. Keep the text aperture flat and blank. Size it to the live SF Pro word. |

The switch and floating tab bar use system glass. Take, Snooze and Skip use native pill fills, strokes, symbols and titles. The progress meter, divider, warning, section counts and home indicator stay native. At accessibility sizes or with Increase Contrast, use the revamp plan’s plain themed surfaces.

[Generation manifest](storyboards.json) records both exact prompts per appearance. The top-level prompt produced the portrait painting. The second prompt under `notes.unlettered_art_pass` produced clean material for registration. Reference paths resolve from this directory. Generated intermediate images are identified by their tool output filenames.

## Medications

| Appearance | Storyboard | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [Medications by day](medications-light.png) | [40% light guide](medications-light.overlay.png) | Mahogany bevels meet at the row boundaries. The long ivory inserts leave room for the full schedule line and chevron. |
| Night | [Medications by night](medications-dark.png) | [40% dark guide](medications-dark.overlay.png) | Waxed wood and smoked brass surround aubergine inserts. The narrow reflections on the glass distinguish a stopper from a crimp cap. |

### Alignment anchors

| Anchor | Guide position and size in points |
| --- | --- |
| Cabinet | x 16, width 370. Drawer tops at y 168, 258, 356, 454, 553, 651 and 749. |
| Content columns | Vessels center at x 58 within the original 52 pt tiles. Names and schedules start at x 96. Chevrons center near x 364. |
| Navigation | Title ink starts near (16, 127). The + control centers at (364, 84). The glass bar at y 791 covers part of Vitamin D. |

### Deliberate differences from the guides

Glass occupies about 40–44 pt of each 52 pt slot. Ozempic and Vitamin B12 use crimped injection vials. The oral rows use stoppered bottles. The Iowan names occupy the captured name bounds. Day retains the 11:21 AM and 12:21 PM schedule times. Night retains 11:24 AM and 12:24 PM.

### Art cuts

| Element | Appearance and size | Cut and protected area |
| --- | --- | --- |
| Mahogany drawer front | 370 × 90–98 pt. Polished mahogany by day, dark waxed wood by lamplight. | 9-slice. Preserve the bevel and end grain in 12 pt caps. Fit the existing holder and its solid insert inside the wood. Keep the full writing column, x 96–354 on screen, clear. |

## Details

| Appearance | Storyboard | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [Details by day](detail-light.png) | [40% light guide](detail-light.overlay.png) | A plum Metformin bottle sits inside the double-ruled prescription label. Supply, links and schedule instructions use loose label paper. |
| Night | [Details by night](detail-dark.png) | [40% dark guide](detail-dark.overlay.png) | Muted copper rules catch the light on the header. The supply meter and its count sit on solid aubergine. |

### Alignment anchors

| Anchor | Guide position and size in points |
| --- | --- |
| Navigation and label | Back and Edit center at y 84. Title at (16, 127). Header at (16, 168), 370 × 136. The 44 pt vessel slot begins at x 32 and the name at x 88. |
| Supply and links | Supply heading near (32, 335). Card tops at y 362 and 529. The link labels start at x 72. |
| Schedule | Heading near (32, 664), card at y 691. The tab bar at y 791 overlaps the explanation. |

### Deliberate differences from the guides

One fleuron interrupts the lower prescription rule below the food instruction. The supply card preserves 30 tablets by day and 29 by night. The morning window is 12:21 PM–3:21 PM by day and 12:24 PM–3:24 PM by night. The original Back and Edit controls retain their native glass.

### Art cuts

| Element | Appearance and size | Cut and protected area |
| --- | --- | --- |
| Prescription label | 370 × 136 pt. Two fine ink rules on ivory stock by day, muted copper ink on aubergine by night. | 9-slice. Keep the clipped 14 pt corners and the spacing between the rules. Leave the face clear for name, strength, schedule and food instruction. |
| Prescription fleuron | About 28 × 13 pt. One small printer’s ornament in umber or smoked copper. | Fixed, centered in the lower rule. Reserve its footprint below the last line of live copy. |
| Loose label-paper edge | 370 pt wide. Visible group heights include 104, 132 and 414 pt. Pale cut edge by day, dark pressed edge by night. | 9-slice one paper edge per group. Preserve the rounded ends and short lower shadow. Leave the entire face flat for live rows, separators and controls. |

## History

| Appearance | Storyboard | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [History by day](history-light.png) | [40% light guide](history-light.overlay.png) | Small paper tags precede a bookcloth-bound summary. A faint gutter rule ties the December entries together on one leaf. |
| Night | [History by night](history-dark.png) | [40% dark guide](history-dark.overlay.png) | Wine bookcloth binds the dark masthead. Ivory figures and event names sit above the dim ledger rules. |

### Alignment anchors

| Anchor | Guide position and size in points |
| --- | --- |
| Filters and export | Export centers at (364, 84). Filters start at (16, 180), about 28 pt tall. The next drug is partially visible at the right clipping edge. |
| Adherence | Masthead at (16, 255), 370 × 147. Values align at x 32 and 207. The two value rows start around y 301 and 357. |
| December entries | Month at (32, 434), leaf at y 461. Event names start at x 32, near y 479, 596 and 690. Row rules fall at y 576, 670 and 787. |

### Deliberate differences from the guides

The selected All tag uses plum paper and an SF Pro label. Drug names on the adjacent tags use Iowan. The guide’s labels and symbols sit beside the Iowan figures. Both captures show 77%, a streak of 0 and 1 taken after a snooze. Most missed reads 11:21 AM by day and 11:24 AM by night. Vitamin B12 is recorded at 1:21 PM and 1:24 PM respectively. The floating History tab retains the partial fourth entry.

### Art cuts

| Element | Appearance and size | Cut and protected area |
| --- | --- | --- |
| Ledger masthead binding | About 350 × 6 pt within the 370 × 147 pt summary. Oxblood bookcloth by day, smoked wine cloth by night. | Horizontal 3-slice. Keep the folded ends fixed. Confine the weave to the upper edge above the captions and figures. |
| Ledger ruling | 370 pt page width. A 1 px hairline at 3× and a slightly stronger gutter rule. Faint sepia and rose by day, muted plum and copper by night. | Horizontal 3-slice for each entry rule. Tile the vertical stroke at fixed width in the gutter. Leave the writing column solid and move the horizontal rules with live row height. |

## Guided Add · How do you take it?

| Appearance | Storyboard | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [Guided Add · How do you take it? by day](wizard-light.png) | [40% light guide](wizard-light.overlay.png) | The prescription form has two slim brass holders. Muted plum paper and the captured check identify By mouth. |
| Night | [Guided Add · How do you take it? by night](wizard-dark.png) | [40% dark guide](wizard-dark.overlay.png) | Smoked brass edges the two slips on the dark form. A solid plum Continue pill anchors the native sheet footer. |

### Alignment anchors

| Anchor | Guide position and size in points |
| --- | --- |
| Sheet and progress | Sheet top y 62, toolbar centered at y 100. Step 3 of 10 at x 16, y 150. The 370 pt progress track starts at x 16, y 166 and its fill ends at x 127. |
| Question and options | Question at x 16, y 192. Holders at (16, 233) and (16, 306), each 370 × 65. Labels start near x 66 and selection marks center at x 364. |
| Actions | Food toggle centers near (357, 402) and remains off. Continue at (16, 770), about 370 × 58. Status time is 1:23 by day and 1:25 by night. |

### Deliberate differences from the guides

The captured question already uses Iowan. Each option uses the existing holder without a section tab. The brass track carries the same three-tenths fill as the guide. The daylight Continue title takes ivory ink for contrast. Back, Type, Cancel and the sheet corners follow the capture.

### Art cuts

| Element | Appearance and size | Cut and protected area |
| --- | --- | --- |
| Brass progress rule | 370 × 4 pt. Warm brass track with a plum fill by day, smoked bronze with a lamplit fill by night. | Horizontal 3-slice. Keep the end caps fixed and clip the fill to live progress. The step count stays on the clear field above the rule. |

## Settings

| Appearance | Storyboard | Alignment proof | Material decision |
| --- | --- | --- | --- |
| Day | [Settings by day](settings-light.png) | [40% light guide](settings-light.overlay.png) | Two sheets of ivory stock group the controls on linen. A single short hairline balances the title. |
| Night | [Settings by night](settings-dark.png) | [40% dark guide](settings-dark.overlay.png) | Aubergine groups rest on plum felt. Four native plum switches and the tinted stepper carry the accent. |

### Alignment anchors

| Anchor | Guide position and size in points |
| --- | --- |
| Titles | Settings at (16, 127). Notifications and Routine Windows start at x 32, near y 182 and 654. |
| Notification group | x 16, y 209, width 370, height 414. The four switch centers are near x 341 at y 234, 286, 338 and 390. The stepper centers at (323, 587). |
| Routine windows | Second sheet starts at y 681. Morning, From and To start at x 32. The 6:00 AM and 12:00 PM pickers retain the native capsules above the selected Settings tab. |

### Deliberate differences from the guides

The Iowan section titles use their existing ink bounds. The stepper symbols take the theme’s plum while its surface, divider and geometry come from the capture. A 44 pt hairline beside Settings is the only ornament. Both captures retain the four on states and the 60-minute reminder.

### Art cuts

Settings reuses the loose label-paper edge from Details and the existing page ground. The short title rule is a native hairline.

## Combined art cuts

Each cut has a day and a night appearance. The shared holder, vessels, page ground and engraved tag already belong to the Today set. History uses the tag silhouette for its filters, and the guided form uses the holder with its top tab omitted.

| Element | Screens | Appearance and size | Cut and protected area |
| --- | --- | --- | --- |
| Mahogany drawer front | Medications | 370 × 90–98 pt. Polished mahogany by day, dark waxed wood by lamplight. | 9-slice. Preserve the bevel and end grain in 12 pt caps. Fit the existing holder and its solid insert inside the wood. Keep the full writing column, x 96–354 on screen, clear. |
| Prescription label | Details | 370 × 136 pt. Two fine ink rules on ivory stock by day, muted copper ink on aubergine by night. | 9-slice. Keep the clipped 14 pt corners and the spacing between the rules. Leave the face clear for name, strength, schedule and food instruction. |
| Prescription fleuron | Details | About 28 × 13 pt. One small printer’s ornament in umber or smoked copper. | Fixed, centered in the lower rule. Reserve its footprint below the last line of live copy. |
| Loose label-paper edge | Details and Settings | 370 pt wide. Visible group heights include 104, 132 and 414 pt. Pale cut edge by day, dark pressed edge by night. | 9-slice one paper edge per group. Preserve the rounded ends and short lower shadow. Leave the entire face flat for live rows, separators and controls. |
| Ledger masthead binding | History | About 350 × 6 pt within the 370 × 147 pt summary. Oxblood bookcloth by day, smoked wine cloth by night. | Horizontal 3-slice. Keep the folded ends fixed. Confine the weave to the upper edge above the captions and figures. |
| Ledger ruling | History | 370 pt page width. A 1 px hairline at 3× and a slightly stronger gutter rule. Faint sepia and rose by day, muted plum and copper by night. | Horizontal 3-slice for each entry rule. Tile the vertical stroke at fixed width in the gutter. Leave the writing column solid and move the horizontal rules with live row height. |
| Brass progress rule | Guided Add | 370 × 4 pt. Warm brass track with a plum fill by day, smoked bronze with a lamplit fill by night. | Horizontal 3-slice. Keep the end caps fixed and clip the fill to live progress. The step count stays on the clear field above the rule. |
