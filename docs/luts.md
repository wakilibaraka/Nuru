# LUT Library and sources

Nuru has a built-in **LUT Library** menu in the grade bar. It lists every `.cube`
/ `.lut` file in `~/Library/Application Support/Nuru/luts/`, grouped by the first
sub-folder name. **Load LUT…** still opens any single file.

Run this to install the free, licence-checked library (265 LUTs):

```bash
./scripts/fetch-luts.sh
```

Then click **LUT Library → Reload Library** in Nuru. The script keeps its
downloads in `test-media/luts/` (git-ignored) and copies them into the app
folder. It never removes your own LUTs. The script also generates the two
original Nuru log converters (V-Log → S-Log3 and V-Log → ARRI LogC3) with
`scripts/build_log_converters.py`.

## Categories installed

| Category | Count | Source | Licence |
|---|---|---|---|
| **LUMIX V-Log** | 46 | Panasonic official `VLog_to_V709_forV35_ver100`; 14 LUMIX Color Lab creator V-Log LUTs from the MIT collection (dramaticviolet, cinebasemodeA, desert, sengo, HollywoodBlue Day/Night, Dramatic BlockBuster, Majestic Noir, Nostalgic BleachByPass, Realistic Cinetone, Realistic Filmtone, Romantic Memory, Selen Chrome, Silky Chrome); 31 Panasonic VARICAM 33-point E-E LUTs (`Nicest 709`, `LoCon Neu`, and others) | Panasonic support/VARICAM downloads (official); collection MIT (credits: LUMIX Color Lab, ChangYun) |
| **LUMIX Photo Styles** | 8 | LUMIX Color Lab photo-style looks (Standard base): Deep Forest 1/2, Golden Hour 1/2, Night Time 1/2, Teal Orange 1/2 — same collection | MIT collection; original Color Lab files need a LUMIX BASE TOKYO login |
| **Cinematic** | 64 | 12 EditClips + 3 PhotosByZack (Cinematic Movie, Dark Moody, Classic LeMans) + 5 Panasonic Creator's LUTs (Day for Night, Gritty Cinema, Vintage Vibes, Dark Floral, Faded Summer) + 9 IWLTBAP V-Log L LUTs (6500, 6800, 8120, 8370, 8700, 8700-V2, 9110, 9400, 9730) + 35 Nick Driftwood Free Real Time LUTs (V-Log in, sRGB out) | EditClips free commercial; PhotosByZack free commercial; Panasonic Creator's LUTs official (see page); IWLTBAP free pack (no resale/redistribution); Nick Driftwood free pack (see page) |
| **Film stocks** | 34 | 12 EditClips + 15 PhotosByZack (Portra 400, Kodak Gold 200, Ektar 100, CineStill 800T, Classic Chrome, Classic Chrome Warm, Classic Neg, Provia, Astia, Velvia, Pro Neg Std, Pro Neg Hi, Nostalgic Neg, Reala Ace, Eterna) + 7 Ross & His JPEGs LUTs (1992, Firebird, Daisy, Earth, Hibiscus, Kitaura, Ontario) | EditClips free commercial; PhotosByZack free commercial (no resale/redistribution as own); Ross & His JPEGs free (optional tip) |
| **Portrait & Wedding** (folder: `Wedding & Portrait`) | 11 | EditClips free LUT library | Free for personal and commercial use, no credit needed |
| **Travel & Nature** | 22 | 12 EditClips + PhotosByZack Forest Rally + 4 Panasonic Creator's LUTs (Chasm Lake, Dusty Earth, Leafy Greens, Lock Box) + 5 Ross & His JPEGs LUTs (BONBOA, Neagh, Autumn, Spring, Summer) | EditClips free commercial; PhotosByZack free commercial; Panasonic official; Ross & His JPEGs free (optional tip) |
| **Moody** | 11 | EditClips free LUT library | same |
| **Black & White** | 16 | 10 EditClips + 4 VARICAM BandW looks (BandW HiCon, BandW MidCon, BandW LoCon, BandW LoCon Dark) + 2 Ross & His JPEGs LUTs (Ash, Winter) | EditClips free commercial; Panasonic VARICAM official; Ross & His JPEGs free (optional tip) |
| **Skin Tone** | 5 | Gabrielle Blackwood GB LUTs 33-point: Dark Pecan, Dark Pecan II, Dark Syrup, Tawny, Caramel (BRAW Gen 4/5 → Rec.709, not V-Log) | Free to use and share; tagging @gabrielle_blackwood encouraged. The 65-point GB LUTS PACK 2.0 (Blue Mahoe, Cinnamon, Hazelnut) is not installed: convert to 33-point first |
| **Clean & Commercial** | 10 | EditClips free LUT library | same |
| **Vintage** | 11 | EditClips free LUT library | same |
| **Bold & Stylized** | 9 | 8 EditClips + PhotosByZack Rich Tones | EditClips; PhotosByZack |
| **Log conversions** | 17 | 13 EditClips (includes `vlog-to-rec709.cube`), Bransford Media `BMVlogVgamutto709.cube` (33-point only), V-Log Alchemy `S5IIS2V.cube` (S5II Standard → V-Log adapter, Apache-2.0), **Nuru original `VLOGSLOG.cube`** (V-Log/V-Gamut → S-Log3/S-Gamut3.Cine) and **Nuru original `VLOGLOGC.cube`** (V-Log/V-Gamut → ARRI LogC3/AWG3 EI 800) | EditClips; Bransford Media (see page/README); V-Log Alchemy Apache-2.0; Nuru originals (math-derived from published specs, not camera-tested) |
| **ARRI & Alexa** | 1 | V-Log Alchemy `ARRI_Classic709_VLog.cube` (ARRI Classic 709 look on V-Log, 33-point, `#LUMIXPHOTOSTYLE VLOG`) | Apache-2.0; independent project, not affiliated with ARRI |

Counts are after a clean install of `./scripts/fetch-luts.sh`: **265 `.cube` files** in 14 categories.
The script installs only 33-point cubes; Bransford's 65-point
`BMVlogVgamutto70965.cube` stays out because the S5 II LUT Library accepts only
2–33 grid points (post-only, convert in Resolve if needed). The official ARRI
packages and Look Library stay out because ARRI states free of charge but no
explicit redistribution licence was found — download them from ARRI.

Sources:
- Panasonic official LUT download: <https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html>
- Panasonic VARICAM LUT Library: <https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/>
- Panasonic Creator's LUTs (9): <https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html>
- LUMIX Color Lab: <https://lumix-base.jpn.panasonic.com/color-lab/> (creator LUTs, login needed for original files)
- LUMIX V-Log LUT collection (MIT): <https://github.com/changyun233/Lumix-V-log-LUTs>
- EditClips free LUTs (110, free commercial): <https://editclips.online/tools/lut-library>
- PhotosByZack LUTs (20, 33-point, Like709/Rec.709 base): <https://www.photosbyzack.com/luts>
- Bransford Media V-Log → Rec.709 (33-point + 65-point in ZIP): <https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii>
- V-Log Alchemy (Apache-2.0; S5II adapter + ARRI Classic 709 for V-Log): <https://github.com/shenmintao/V-Log-Alchemy>
- Gabrielle Blackwood GB LUTs (free; 33-point and 65-point packs): <https://www.gabrielleblackwood.com/home/downloads>
- IWLTBAP Color Grading Pack, Free (9 V-Log L cubes, no resale/redistribution): <https://luts.iwltbap.com/>
- Ross & His JPEGs LUTs (14 free 33-point LUTs, optional tip): <https://www.rossandhisjpegs.com/luts>
- Nick Driftwood Free Real Time LUT pack (35 V-Log 33-point cubes): <https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack>
- Nuru original converters source: <https://github.com/wakilibaraka/Nuru> (`data/converters/`, `scripts/build_log_converters.py`)

Extra sources used by the catalog (not downloaded by `fetch-luts.sh`):
- OFFWHITECOLOR V-Log → S-Log3 (paid €14.99; 65/33-point .cube + DCTL): <https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut> · workflow article: <https://offwhitecolor.com/blogs/insights/panasonic-v-log-to-s-log3-lut-workflow>
- ARRI Look Files / Look Library: <https://www.arri.com/en/learn/image-science/arri-look-files>
- ARRI LogC information: <https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c>
- LUTCalc free log-conversion generator (GPL-2.0): <https://lutcalc.net/features> · <https://github.com/cameramanben/LUTCalc>
- Joel Famularo Phantom LUTs ARRI Look 5 Pack for Panasonic ($49): <https://www.joelfamularo.com/colour-panasonic>
- Filmkit Panasonic Lumix V-Log LUTs ($9.95): <https://filmkit.gumroad.com/l/panasonic-v-log-luts>
- Emotive Color GHAlex (Panasonic V-Log → ARRI LogC match, checkout): <https://emotivecolor.com/buy>
- ALLRAD FILM_Pacific (free LUT + Lightroom preset) and 27 LUMIX Lightroom presets: <https://www.allrad.nz/products/allrad-free-lut-film-pacific> · <https://allrad.nz/products/allrad-lightroom-preset-pack>
- PhotoEtMac S5 II / S5 II X Lightroom profiles: <https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix>
- Fede Ranghino Kroma Pro DC-S5 II DNG profiles: <https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii>
- Visual Park LUMIX Color Palette: <https://visualpark-shop.com/en/product/lumix-color-palette-2>
- Monsieur Camera Lumix S5 II / X photo presets: <https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets>
- Juan Melara FilmUnlimited PowerGrades: <https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation>
- Tom Bolles CinePrint35 PowerGrades: <https://www.tombolles.net/cineprint35/p/powergrade>
- HueCraft DCTL Film System PowerGrade: <https://huecraft.io/products/huecraft-dctl-film-system-powergrade>
- Filmy PowerGrade + LUTs: <https://filmycolor.com/products/filmy-powergrade>
- GRAINLAB35 PowerGrade for Lumix V-Log: <https://payhip.com/b/78hQg>

Licence copies land in `~/Library/Application Support/Nuru/luts/_licences/`.

## V-Log conversions and ARRI workflow

The S5 II records **V-Log / V-Gamut**. LUTs built for other logs need a
converter as the **first node**; the converter outputs the target log, then you
use LUTs built for that target.

| Goal | First node (V-Log → target) | Then | Notes |
|---|---|---|---|
| Use **S-Log3** LUTs | Nuru original `VLOGSLOG.cube` (free, 33-point) or OFFWHITECOLOR V-Log → S-Log3 (paid €14.99; 65/33-point + DCTL). LutCalc can generate other targets (LogC4, C-Log3, BMDFilm Gen 5). | S-Log3/S-Gamut3.Cine LUT → Rec.709 | Nuru converters are math-derived from published specs, 18% grey V-Log 0.423 → S-Log3 0.411. Not tested on an S5 II body. |
| Use **ARRI LogC3** LUTs | Nuru original `VLOGLOGC.cube` (free, 33-point) or Nick Driftwood's V-Log → LogC3 transform LUTs (Facebook group files) or Emotive Color GHAlex (paid, camera match). | ARRI LogC3 LUT (ARRI LogC3 LUT Package, ARRI Look Library LogC3) → Rec.709. Or Look Library log-to-log → ARRI LogC3 display transform. | `VLOGLOGC.cube` maps to ARRI LogC3/AWG3 EI 800; 18% grey → 0.391. |
| Use an **ARRI Alexa look on V-Log** directly | None: V-Log Alchemy `ARRI_Classic709_VLog.cube` takes V-Log input (installed in ARRI & Alexa). Phantom LUTs ARRI Look 5 Pack, Filmkit Cinea LUTs and GHAlex also take Panasonic V-Log. | Rec.709 | Check each card: some are AI/ARRI-style looks for V-Log, not LogC conversions. |
| Use **ARRI LogC4** LUTs | Not a direct S5 II route: ARRI LogC4 LUTs need LogC4/AWG4 input and cannot be used on LogC3 images. Convert V-Log → LogC3 → LogC4 in post (ARRI Reference Tool / Resolve), then apply LogC4 LUTs. | LogC4 LUT → display | 65-point LogC4 files (Look Library LogC4, some LogC4 package files) are post-only on S5 II unless converted to 33-point. |

Rules that avoid broken images: put the converter first at 100%; do not stack
it after `VLog_to_V709`; keep ARRI LogC3 and LogC4 LUTs on matching inputs;
change the SD file name to 8 characters or fewer (`VLOGSLOG.cube` and
`VLOGLOGC.cube` already fit).

## 191-entry S5 II LUT, recipe, preset & grade collection

`docs/lut-collection.md` (and `data/lut_collection_v1.json`) is the shared
catalog used by Nuru and Kioo: **191 entries** = 15 Official/Technical, 7 Log &
Colour Conversions, 9 ARRI & Alexa Looks, 37 Film Emulation, 35 Cinematic &
Moody, 21 Travel/Street, 12 Black & White, 24 Skin Tone & Melanin, 11 Lightroom
Presets & Grades and 20 in-camera Photo Style recipes (16 standalone + 4 Hybrid
V-Log LUT + My Photo Style recipes). By type: 159 LUT, 17 Recipe, 4 Hybrid,
6 Preset (Lightroom `.xmp` / DCP/DNG / in-camera still presets) and 5 Grade
(Resolve PowerGrade/DCTL). The master table keeps the column heading
`Type (LUT / Recipe / Hybrid)` and marks presets and grades in that column.
Every entry stores a creator name plus verified YouTube, Instagram and website
links where they exist (46 creators/sources; 22 with a YouTube channel).
`docs/luts-creators.md` groups all entries by creator with those links.
Detailed cards in `docs/lut-collection.md` are grouped by category, and a
**Creator recommendations at a glance** table lists the 53 entries where the
creator or source publishes a specific profile, exposure, opacity or
camera-settings recommendation. The same text is on each card, in the JSON/Dart
`recommendation` field and in Kioo's notice card. The script copies the catalog
and creator doc into `_catalog/` inside the LUT folder.

Presets and grades are **not `.cube` files**: Lightroom presets/profiles run in
Lightroom / Camera Raw on S5 II RAW files (the Monsieur Camera pack is an
in-camera JPEG photo preset), and grades run in DaVinci Resolve (most need
Resolve Studio; check each card for version and input requirements).

Not downloaded automatically, by design:
- **Nuru original converters** — generated locally by `scripts/build_log_converters.py` and installed as `VLOGLOGC.cube` and `VLOGSLOG.cube` (33-point; also in the repo at `data/converters/`).
- **LumiLUTs** — paid ($9 each; Everyday 400, Amber 200, Vintage Summer, North Light).
- **Born Graded** — the V-Log `.cube` is generated client-side by the page's Download button; open the V-Log link in the catalog.
- **CameraRig (Sven Bayer)** — 15 Buy Me a Coffee products ($0 and 2 paid, $9.90/$10); the store is Cloudflare-protected and needs its cart/checkout, so files are catalog-only. Includes skin-tone, Night, Kodak, ARRI-like (now in ARRI & Alexa Looks), Realistic Colors and DJI → V-Log packs.
- **Gabrielle Blackwood GB LUTS PACK 2.0** — Blue Mahoe, Cinnamon and Hazelnut are 65-point; convert to 33-point in Resolve before loading on the S5 II. The five 33-point GB LUTs are installed.
- **Kobbyshots INDOOR SKIN LUT (ISL)** — free 16-point cube in a 268 MB Google Drive ZIP with two test videos; download by hand.
- **Dark-skin creators** — Sirmee (free 8-LUT pack on Nestuge, paid Tatashe pack $15), Slammy Photography (free and paid Selar listings), Prince Meyson (paid Sellfy packs, $25 and $59/$29.50).
- **Other YouTube creators** — Waqas Qazi (free), Caleb Hoover (free, email signup), Dunna Did It (free, $0 checkout), Jamie Fenn (free, $0 checkout), Cullen Kelly (free landing page), Gerald Undone (paid $22.99), Leeming LUT Pro (paid $39.99).
- **CINECOLOR Panasonic V-Log** — free but requires a $0 checkout/email.
- **OFFWHITECOLOR V-Log → S-Log3** — paid ($14.99) checkout; 65-point and 33-point `.cube` + DCTL.
- **Official ARRI LUTs** — free of charge from ARRI, but no explicit redistribution licence was found: ARRI LogC3 LUT Package (48 cubes), ARRI LogC4 LUT Package (22 cubes), ARRI Look Library LogC3 to Rec.709 (87 looks), LogC3 log-to-log (87 looks), LogC4 log-to-log (87 looks, 65-point).
- **ARRI & Alexa looks** — V-Log Alchemy ARRI Classic 709 is installed; Phantom LUTs ARRI Look 5 Pack ($49), Filmkit Lumix V-Log LUTs ($9.95) and Emotive Color GHAlex (checkout) are paid; Nick Driftwood's V-Log → LogC3 transform LUTs are in his Facebook group Files menu; LutCalc is a browser generator.
- **Lightroom presets / camera profiles** — ALLRAD FILM_Pacific ($0 email checkout, also a `.cube`), ALLRAD 27 LUMIX presets (NZ$56), PhotoEtMac S5 II/X profiles (€59), Fede Ranghino Kroma Pro (€25 sale), Visual Park LUMIX Color Palette (US$129 / ¥19,800), Monsieur Camera S5 II/X photo presets (€19.99, in-camera JPEG only).
- **Resolve grades** — Juan Melara FilmUnlimited (US$119.99), Tom Bolles CinePrint35 (US$59), HueCraft DCTL Film System (US$99), Filmy PowerGrade + LUTs (US$79), GRAINLAB35 PowerGrade for Lumix V-Log (€59).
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
