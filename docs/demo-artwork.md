<!-- Created by Tyler Hillsman on 12/02/26. -->
# Demo artwork

Paper Finch and Copper Timer are fictional examples. Their transactions are mixed in the same chronological feed, with separate projects, icons and version metadata. Screenshot mode uses the production views, never live customer data.

The two icons were created with the built-in image-generation tool. Original artwork is in `Resources/demo-artwork/`; 256-pixel runtime copies are in `Sources/Transactions/DemoAssets/`. Both are bundled locally, so screenshots need no network. Transactions' own application icon remains the original AppKit vector artwork in `Scripts/Icon.swift`.

Paper Finch uses a cream folded bird on forest green with a golden bookmark. Copper Timer uses an orange mechanical timer with an ivory hand and dark dial. The distinct silhouettes and value structures stay recognizable at the 32-point size used by transaction rows. The screenshots verify both in the actual app.

## Generation prompts

**Paper Finch:** Create a finished app icon for a fictional journaling app named Paper Finch. A single ivory folded-paper finch, clearly bird-shaped with a folded wing and short beak, perched on a small saffron bookmark emerging from the lower fold. Dominant forest-green square field, warm cream bird, restrained golden accent. One confident readable silhouette, subtle tactile paper thickness and coherent soft upper-left light. Refined friendly Mac app artwork, nearly front-on, centered, fills 75% of square. The bird silhouette must remain legible at 32px. No letters, words, logos, text, device, mockup, frame outside the icon, extra objects, or presentation grid. Square full-bleed artwork; no outside shadow, no transparent margins. Original design.

**Copper Timer:** Create a finished app icon for a fictional focus timer app named Copper Timer. One substantial round copper-orange mechanical kitchen timer with a dark warm-brown dial, large ivory timer hand, and a small ivory winding knob at top. Dominant warm apricot square background, bold copper-orange circular hero object, cream focal hand, dark cocoa structural shadow. Simple sculptural ceramic and brushed-metal treatment, coherent upper-left soft light, barely tilted front view. Refined friendly Mac app artwork with a strong unique timer silhouette occupying 78% of square, readable at 32px. A few broad dial ticks only, no numbers, no letters, words, logos, text, device mockup, grid, extra objects, outside shadow, or transparent margins. Square full-bleed artwork. Original design.

## Capture

```sh
open dist/Transactions.app --args --demo --window --snapshot "$PWD/docs/images/transactions-window.png"
```

Quit the demo before capturing the second surface:

```sh
open dist/Transactions.app --args --demo --demo-popover --snapshot "$PWD/docs/images/transactions-menu-bar.png"
```

The exporter includes AppKit's native toolbar in the window capture. Popover captures use its content view because the surrounding material and shadow require screen compositing.
