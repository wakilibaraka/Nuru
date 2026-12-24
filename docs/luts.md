# LUT Library and sources

Nuru has a built-in **LUT Library** menu in the grade bar. It lists every `.cube`
/ `.lut` file in `~/Library/Application Support/Nuru/luts/`, grouped by the first
sub-folder name. **Load LUT…** still opens any single file.

Run this to install the free, licence-checked library (130+ LUTs):

```bash
./scripts/fetch-luts.sh
```

Then click **LUT Library → Reload Library** in Nuru. The script keeps its
downloads in `test-media/luts/` (git-ignored) and copies them into the app
folder. It never removes your own LUTs.

## Categories installed

| Category | Count | Source | Licence |
|---|---|---|---|
| **LUMIX V-Log** | 15 | Panasonic official `VLog_to_V709_forV35_ver100` (V-Log → V709); 14 LUMIX Color Lab creator V-Log LUTs from the LUMIX V-Log LUT collection (dramaticviolet, cinebasemodeA, desert, sengo, HollywoodBlue Day/Night, Dramatic BlockBuster, Majestic Noir, Nostalgic BleachByPass, Realistic Cinetone, Realistic Filmtone, Romantic Memory, Selen Chrome, Silky Chrome) | Panasonic support download (free); collection MIT (credits: LUMIX Color Lab, ChangYun) |
| **LUMIX Photo Styles** | 8 | LUMIX Color Lab photo-style looks (Standard base): Deep Forest 1/2, Golden Hour 1/2, Night Time 1/2, Teal Orange 1/2 — same collection | MIT collection; original Color Lab files need a LUMIX BASE TOKYO login |
| **Cinematic** | 12 | EditClips free LUT library | Free for personal and commercial use, no credit needed |
| **Film stocks** | 12 | EditClips free LUT library | same |
| **Portrait & Wedding** (folder: `Wedding & Portrait`) | 11 | EditClips free LUT library | same |
| **Travel & Nature** | 12 | EditClips free LUT library | same |
| **Moody** | 11 | EditClips free LUT library | same |
| **Black & White** | 10 | EditClips free LUT library | same |
| **Clean & Commercial** | 10 | EditClips free LUT library | same |
| **Vintage** | 11 | EditClips free LUT library | same |
| **Bold & Stylized** | 8 | EditClips free LUT library | same |
| **Log conversions** | 13 | EditClips free LUT library (includes `vlog-to-rec709.cube`) | same |

Sources:
- Panasonic official LUT download: <https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html>
- LUMIX Color Lab: <https://lumix-base.jpn.panasonic.com/color-lab/> (creator LUTs, login needed for original files)
- LUMIX V-Log LUT collection (MIT): <https://github.com/changyun233/Lumix-V-log-LUTs>
- EditClips free LUTs (110, free commercial): <https://editclips.online/tools/lut-library>

Licence copies land in `~/Library/Application Support/Nuru/luts/_licences/`.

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
