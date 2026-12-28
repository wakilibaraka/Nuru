# LUT Library and sources

Nuru has a built-in **LUT Library** menu in the grade bar. It lists every `.cube`
/ `.lut` file in `~/Library/Application Support/Nuru/luts/`, grouped by the first
sub-folder name. **Load LUT…** still opens any single file.

Run this to install the free, licence-checked library (227 LUTs):

```bash
./scripts/fetch-luts.sh
```

Then click **LUT Library → Reload Library** in Nuru. The script keeps its
downloads in `test-media/luts/` (git-ignored) and copies them into the app
folder. It never removes your own LUTs.

## Categories installed

| Category | Count | Source | Licence |
|---|---|---|---|
| **LUMIX V-Log** | 46 | Panasonic official `VLog_to_V709_forV35_ver100`; 14 LUMIX Color Lab creator V-Log LUTs from the MIT collection (dramaticviolet, cinebasemodeA, desert, sengo, HollywoodBlue Day/Night, Dramatic BlockBuster, Majestic Noir, Nostalgic BleachByPass, Realistic Cinetone, Realistic Filmtone, Romantic Memory, Selen Chrome, Silky Chrome); 31 Panasonic VARICAM 33-point E-E LUTs (`Nicest 709`, `LoCon Neu`, and others) | Panasonic support/VARICAM downloads (official); collection MIT (credits: LUMIX Color Lab, ChangYun) |
| **LUMIX Photo Styles** | 8 | LUMIX Color Lab photo-style looks (Standard base): Deep Forest 1/2, Golden Hour 1/2, Night Time 1/2, Teal Orange 1/2 — same collection | MIT collection; original Color Lab files need a LUMIX BASE TOKYO login |
| **Cinematic** | 29 | 12 EditClips + 3 PhotosByZack (Cinematic Movie, Dark Moody, Classic LeMans) + 5 Panasonic Creator's LUTs (Day for Night, Gritty Cinema, Vintage Vibes, Dark Floral, Faded Summer) + 9 IWLTBAP V-Log L LUTs (6500, 6800, 8120, 8370, 8700, 8700-V2, 9110, 9400, 9730) | EditClips free commercial; PhotosByZack free commercial; Panasonic Creator's LUTs official (see page); IWLTBAP free pack (no resale/redistribution) |
| **Film stocks** | 34 | 12 EditClips + 15 PhotosByZack (Portra 400, Kodak Gold 200, Ektar 100, CineStill 800T, Classic Chrome, Classic Chrome Warm, Classic Neg, Provia, Astia, Velvia, Pro Neg Std, Pro Neg Hi, Nostalgic Neg, Reala Ace, Eterna) + 7 Ross & His JPEGs LUTs (1992, Firebird, Daisy, Earth, Hibiscus, Kitaura, Ontario) | EditClips free commercial; PhotosByZack free commercial (no resale/redistribution as own); Ross & His JPEGs free (optional tip) |
| **Portrait & Wedding** (folder: `Wedding & Portrait`) | 11 | EditClips free LUT library | Free for personal and commercial use, no credit needed |
| **Travel & Nature** | 22 | 12 EditClips + PhotosByZack Forest Rally + 4 Panasonic Creator's LUTs (Chasm Lake, Dusty Earth, Leafy Greens, Lock Box) + 5 Ross & His JPEGs LUTs (BONBOA, Neagh, Autumn, Spring, Summer) | EditClips free commercial; PhotosByZack free commercial; Panasonic official; Ross & His JPEGs free (optional tip) |
| **Moody** | 11 | EditClips free LUT library | same |
| **Black & White** | 16 | 10 EditClips + 4 VARICAM BandW looks (BandW HiCon, BandW MidCon, BandW LoCon, BandW LoCon Dark) + 2 Ross & His JPEGs LUTs (Ash, Winter) | EditClips free commercial; Panasonic VARICAM official; Ross & His JPEGs free (optional tip) |
| **Skin Tone** | 5 | Gabrielle Blackwood GB LUTs 33-point: Dark Pecan, Dark Pecan II, Dark Syrup, Tawny, Caramel (BRAW Gen 4/5 → Rec.709, not V-Log) | Free to use and share; tagging @gabrielle_blackwood encouraged. The 65-point GB LUTS PACK 2.0 (Blue Mahoe, Cinnamon, Hazelnut) is not installed: convert to 33-point first |
| **Clean & Commercial** | 10 | EditClips free LUT library | same |
| **Vintage** | 11 | EditClips free LUT library | same |
| **Bold & Stylized** | 9 | 8 EditClips + PhotosByZack Rich Tones | EditClips; PhotosByZack |
| **Log conversions** | 15 | 13 EditClips (includes `vlog-to-rec709.cube`), Bransford Media `BMVlogVgamutto709.cube` (33-point only), V-Log Alchemy `S5IIS2V.cube` (S5II Standard → V-Log adapter, Apache-2.0) | EditClips; Bransford Media (see page/README); V-Log Alchemy Apache-2.0 |

Counts are after a clean install of `./scripts/fetch-luts.sh`: **227 `.cube` files** in 13 categories.
The script installs only 33-point cubes; Bransford's 65-point
`BMVlogVgamutto70965.cube` stays out because the S5 II LUT Library accepts only
2–33 grid points (post-only, convert in Resolve if needed).

Sources:
- Panasonic official LUT download: <https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html>
- Panasonic VARICAM LUT Library: <https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/>
- Panasonic Creator's LUTs (9): <https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html>
- LUMIX Color Lab: <https://lumix-base.jpn.panasonic.com/color-lab/> (creator LUTs, login needed for original files)
- LUMIX V-Log LUT collection (MIT): <https://github.com/changyun233/Lumix-V-log-LUTs>
- EditClips free LUTs (110, free commercial): <https://editclips.online/tools/lut-library>
- PhotosByZack LUTs (20, 33-point, Like709/Rec.709 base): <https://www.photosbyzack.com/luts>
- Bransford Media V-Log → Rec.709 (33-point + 65-point in ZIP): <https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii>
- V-Log Alchemy (Apache-2.0): <https://github.com/shenmintao/V-Log-Alchemy>
- Gabrielle Blackwood GB LUTs (free; 33-point and 65-point packs): <https://www.gabrielleblackwood.com/home/downloads>
- IWLTBAP Color Grading Pack, Free (9 V-Log L cubes, no resale/redistribution): <https://luts.iwltbap.com/>
- Ross & His JPEGs LUTs (14 free 33-point LUTs, optional tip): <https://www.rossandhisjpegs.com/luts>

Licence copies land in `~/Library/Application Support/Nuru/luts/_licences/`.

## 165-entry S5 II LUT & recipe collection

`docs/lut-collection.md` (and `data/lut_collection_v1.json`) is the shared
catalog used by Nuru and Kioo: 15 Official/Technical, 37 Film Emulation, 36
Cinematic & Moody, 21 Travel/Street, 12 Black & White, 24 Skin Tone & Melanin
and 20 in-camera Photo Style recipes (16 standalone + 4 Hybrid V-Log LUT + My
Photo Style recipes). Every entry stores a creator name plus verified YouTube,
Instagram and website links. `docs/luts-creators.md` groups all LUTs by creator
with those links (28 creators/sources; 15 with a YouTube channel). Detailed cards
in `docs/lut-collection.md` are grouped by category, and a **Creator
recommendations at a glance** table lists the 41 entries where the creator or
source publishes a specific profile, exposure, opacity or camera-settings
recommendation. The same text is on each card, in the JSON/Dart
`recommendation` field and in Kioo's LUT notice. The script copies the catalog
and creator doc into `_catalog/` inside the LUT folder.

Not downloaded automatically, by design:
- **LumiLUTs** — paid ($9 each; Everyday 400, Amber 200, Vintage Summer, North Light).
- **Born Graded** — the V-Log `.cube` is generated client-side by the page's Download button; open the V-Log link in the catalog.
- **CameraRig (Sven Bayer)** — 15 Buy Me a Coffee products ($0 and 2 paid, $9.90/$10); the store is Cloudflare-protected and needs its cart/checkout, so files are catalog-only. Includes skin-tone, Night, Kodak, ARRI-like, Realistic Colors and DJI → V-Log packs.
- **Gabrielle Blackwood GB LUTS PACK 2.0** — Blue Mahoe, Cinnamon and Hazelnut are 65-point; convert to 33-point in Resolve before loading on the S5 II. The five 33-point GB LUTs are installed.
- **Kobbyshots INDOOR SKIN LUT (ISL)** — free 16-point cube in a 268 MB Google Drive ZIP with two test videos; download by hand.
- **Dark-skin creators** — Sirmee (free 8-LUT pack on Nestuge, paid Tatashe pack $15), Slammy Photography (free and paid Selar listings), Prince Meyson (paid Sellfy packs, $25 and $59/$29.50).
- **Other YouTube creators** — Waqas Qazi (free), Caleb Hoover (free, email signup), Dunna Did It (free, $0 checkout), Jamie Fenn (free, $0 checkout), Cullen Kelly (free landing page), Gerald Undone (paid $22.99), Leeming LUT Pro (paid $39.99).
- **CINECOLOR Panasonic V-Log** — free but requires a $0 checkout/email.
- **LUMIX Lab app LUTs** — in-app only; Panasonic publishes no per-LUT web links.

## LUMIX Lab Top 10 and the three shooting styles

Panasonic's **LUMIX Lab Top 10** is a download ranking shown only inside the
LUMIX Lab app. Panasonic publishes no public list or file URLs for it, so the
exact ten cannot be fetched by script. To use them:

1. In LUMIX Lab, download the Top 10 V-Log LUTs (and LUTs for Natural, CineLike,
   Standard).
2. Share/export their `.cube` files to the Mac.
3. Copy them into `~/Library/Application Support/Nuru/luts/LUMIX V-Log/` (or your
   own category folder), then **LUT Library → Reload Library**.

Panasonic's free photo-style LUTs (for example `Backlight-N` for Natural,
`Filmlike-V2` and `Teal & Orange-D2` for CineLike, `Old Cinema-S`, `Teal Flat-S`,
`Dark Night-S` for Standard) are on LUMIX Color Lab; the original downloads want
a free LUMIX BASE TOKYO account. Put them in the same folder.

The collection's `LUMIX Photo Styles` category above gives you Standard-base
photo-style looks ready to test today; Natural and CineLike originals come from
LUMIX Lab / Color Lab with a login.

## Add your own LUTs

Drop `.cube` or `.lut` files into a category folder, or directly into the LUT
folder (`Uncategorised`), then reload the library. Use **Load LUT…** for a
single file without copying it.
