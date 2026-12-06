# Official brand assets

Sourced on 2026-11-20. These assets identify networks and collateral; they do not imply endorsement or partnership.

| File | Official source | Treatment |
| --- | --- | --- |
| `reactive.svg` | https://reactive.network/ | Extracted the site's header wordmark (`viewBox="0 0 417 84"`). Original paths, gradient, white lettering, and proportions retained. This is a full wordmark, not a square icon. |
| `ethereum.svg` | https://ethereum.org/images/assets/svgs/eth-diamond-purple.svg (asset library: https://ethereum.org/en/assets/) | Original purple Ethereum diamond SVG, unmodified. |
| `base.svg` | https://www.base.org/brand | Exact current official rounded-square symbol path copied from the official site's SVG, with its official `#0000FF` fill. Not the previous circular placeholder. |
| `dorahacks.svg` | https://dorahacks.io/favicon.svg (fetched 2026-12-04) | Official Dora mark, unmodified. Footer links it to https://dorahacks.io/hackathon/reactive-omni-buildathon. Shown on the mark's cream field with a 1px outer border so the dark artwork stays intact. |

## Retive official logo

Heika supplied and approved the raster logo on 2026-11-20. The original is preserved at `frontend/assets/retive-original.png`.

- `retive-full.png`: 827×292 crop containing the original blue symbol and white “retive” lettering. Used in the navbar and footer; no typed replacement or extra period.
- `retive-mark.png`: 325×325 symbol-only crop. Reserved for icon-only placements and used as the source for `public/favicon.png` (48×48). The footer uses the full logo. No lettering is included.
- `scripts/prepare-logo.py` reproduces both crops and removes only the near-uniform navy background for transparent placement. Original artwork pixels and proportions are preserved; nothing is redrawn or generated. Requires Pillow only when regenerating, not for the frontend build.

Wallet logos are not copied into this directory: installed EIP-6963 connectors provide their own `icon` metadata at runtime. `WalletLogo` renders it as an image, with a generic wallet icon only when artwork is absent or fails to load. It does not substitute hand-drawn wallet branding.

Original source assets remain unmodified. Heika approved a flat white Ethereum treatment: `.brand-ethereum` uses CSS `filter: brightness(0) invert(1)`. Base and Reactive must retain their original logo colors, as must Retive and wallet-provider logos. Do not distort proportions or substitute text glyphs. `Brand` and `Logo` in `src/ui.jsx` control display dimensions and accessible names.
