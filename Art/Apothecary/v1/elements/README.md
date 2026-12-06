# Today · Apothecary element art

Daylight uses ivory linen, label paper and rolled brass. Lamplight uses plum felt, aubergine card and smoked bronze. Each appearance has fourteen RGBA elements at 3×, including four oral bottles with glass stoppers and four injection vials with crimped caps and rubber stoppers. All vessel labels and text apertures are blank.

[Day contact sheet](contact-sheet-day.png) · [Night contact sheet](contact-sheet-night.png) · [Asset manifest](manifest.json)

## Cuts

| Element | Size in points | Placement and resizing |
| --- | --- | --- |
| Page ground | 100 × 100 | Tile at native scale. Feather to the solid page colour beneath the status bar, title and headings. |
| Top moulding | 402 × 6 | Keep the height fixed. Preserve the 6 pt end caps and tile the horizontal middle. |
| Label holder | 370 × 200 | Stretch with 12 pt caps on all sides. Preserve 16 pt of inner padding for content. The paper is exactly `#FBF2E4` by day and `#2E1722` by night. |
| Section tab | 76 × 16 | Mount **only on the first card of each section**. Center it horizontally, with its top 7 pt above the holder. Keep the height and 11 pt end caps fixed. The central 54 × 10 pt is clear for live Iowan Old Style lettering. |
| Oral bottles and injection vials | 44 × 44 each | Amber, cobalt, plum and green. Each canvas includes a roughly 23 × 41 pt vessel, its short contact shadow and transparent space for alignment in the slot. |
| Title sprig | 47 × 37 | Place to the right of the live title. The engraved ink has a transparent ground. |
| Status tag | 60 × 16 | Stretch with 4 pt caps. Tint the neutral paper for each status and size it to its live SF Pro label. The sheets also show the 33 pt width. |

The manifest records each element’s file, appearance, point size, use and slicing. Each resizable PNG has a sibling JSON with SwiftUI cap insets in points. The page-ground JSON gives its tile size. Generation records resolve paths and reference images relative to the record. Each production record includes the exact image_gen prompt and the raw output path.

## Painting and finishing

Each of the 28 elements took one image_gen painting, using both approved Today boards and both app icons as references. Python and Pillow trimmed the generated alpha, fitted the glass separately from its translucent shadow, registered the corners and flattened the paper apertures. The grounds needed overlap blending along both axes to make the painted samples repeat. Both were inspected as 3 × 3 tiles.

The night tab needed an extra finishing pass to remove a few shaded pixels at the edge of its lettering aperture. The night sprig also needed a tonal adjustment after reduction to keep the petal engraving visible. The remaining visual compromise is the night sprig’s finest hatching, which reads as shading at 47 × 37 pt.

## Registration and checks

The contact sheets use the first storyboard holder at **(16, 223), 370 × 169 pt**, the separate tab at **(163, 216)** and the amber bottle slot at **(32, 239)**. Each sheet also shows an untabbed holder, a separate tab and both status-tag widths. Sheet captions are review annotations.

Both holder heights from the storyboard, 169 and 211 pt, were checked with the 12 pt corners preserved. Pixel checks confirmed uniform, opaque holder interiors, tab lettering apertures and tag centers in both appearances. The 28 production PNGs total approximately 689 KiB.

## More vessel types

The seven additions are tablets and capsules on folded glassine, corked powder jars, glass-and-brass syringes, rubber-bulb tincture bottles, lidded ointment pots and capped injector pens. Each comes in amber, cobalt, plum and green. Tablets and capsules also come in white. The glass, pot glaze, enclosed liquid or medication carries the colour. Every piece uses the fixed 44 × 44 pt slot, with a 132 × 132 px transparent RGBA file and a sibling generation record.

The 60 additions each took one image_gen painting. The first request exceeded the tool’s five-reference limit before painting began. For the retry and subsequent paintings, the two original amber cutouts shared one image at native resolution, alongside both Today boards and both app icons. All 60 first paintings were kept. Pillow fitted the opaque silhouettes to the slot and retained the generated edge transparency and short contact shadows.

The comparison sheets place all 38 pieces for each appearance in 88 px slots on the repeating page ground. The bottom row shows each type in a 44 px slot beside a typeset Today label. View at 100% for the one-pixel-per-point comparison. At that size the syringe needle reads as a hairline, and the powder is visible as a narrow band around the blank label. The broad cork is the clearest cue for the powder jar.

[Day vessel comparison](vessels-day.png) · [Night vessel comparison](vessels-night.png)
