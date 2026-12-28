# Nuru + Kioo — Panasonic Lumix S5 II LUT & Recipe Collection (v2, 191 entries)

Compiled 2026-12-28 for the Panasonic Lumix S5 II / S5 IIX. Every entry is a named, verified source or an original recipe; paid, login/checkout and client-generated downloads are marked. Creator YouTube / Instagram / website links are attached to each card and grouped by creator in [luts-creators.md](luts-creators.md). Detailed cards are grouped by category, and every specific creator recommendation for profile, exposure, opacity or camera settings is flagged.

## S5 II technical notes

- LUT Library accepts `.cube` (2–33 grid points) and `.vlt` (VARICAM 3D LUT format). Put files in the SD root with FAT32 names ≤ 8 characters (excluding extension) → **MENU → Custom → Image Quality → LUT Library**. LUMIX Lab app can transfer LUTs wirelessly.
- Firmware **3.1+** (Oct 2024): up to **39** LUT slots (older docs: 10), LUT opacity **10–100%**, dual LUT (LUT2(LUT1(image))), grain in Real Time LUT, Fn assignment, and Leica Monochrome Photo Style.
- **65-point `.cube` files are post-only on the S5 II** and must be converted to 33-point in DaVinci Resolve before loading (Bransford's ZIP ships both 33-point and 65-point files).
- For **V-Log**, expose +0.7 to +1.0 EV hotter than Rec.709 using waveforms (V-Log grey card ≈ 42 IRE; skin ≈ 60–65 IRE after the LUT). V-Log View Assist is monitoring only; Real Time LUT bakes.
- Photo Style sliders are **−5…+5**. **Color Noise** and **Grain Effect** availability depends on the Photo Style; Color Noise is unavailable for video recording. **Color Tone** is monochrome-only; colour styles use Saturation + Hue.
- A LUT's base Photo Style is read from its `#LUMIXPHOTOSTYLE` header tag; without a tag the S5 II assumes V-Log. Dual LUT needs firmware 3.1+ and LUT1 supplies the base.
- **V-Log → other logs:** use a converter as the first node (Nuru `VLOGSLOG.cube` or OFFWHITECOLOR for S-Log3; Nuru `VLOGLOGC.cube`, GHAlex or Nick Driftwood for ARRI LogC3; LutCalc to generate others), then use LUTs built for that target log. **ARRI LUTs need ARRI Log input:** LogC3 LUTs go after a V-Log → LogC3 converter; LogC4 LUTs need LogC4 input and cannot be used on LogC3 images.
- **Lightroom presets, camera profiles and Resolve grades** (`.xmp`, DCP/DNG, PowerGrade/DCTL) are post-only: they do not load in the S5 II LUT Library and are marked Type `Preset` or `Grade` in the table.

## Master quick-reference table

| # | Name | Category | Type (LUT / Recipe / Hybrid) | Required Base Profile | Cost (Free / Paid) | Preview / Demo Link | Download / Source Link |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Panasonic VLog to V709 | Official & Technical | LUT | V-Log | Free | [Preview](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html) | [Download](https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip) |
| 2 | Panasonic VLog RAW → V-Log | Official & Technical | LUT | RAW (ProRes RAW) | Free | [Preview](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html) | [Download](https://av.jpn.support.panasonic.com/support/share2/eww/com/dsc/lut/VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube) |
| 3 | VARICAM Nicest 709 | Official & Technical | LUT | V-Log | Free | [Preview](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) | [Download](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip) |
| 4 | VARICAM LoCon Neutral | Official & Technical | LUT | V-Log | Free | [Preview](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) | [Download](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip) |
| 5 | V-Log to Rec.709 (EditClips) | Official & Technical | LUT | V-Log | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=vlog-to-rec709) | [Download](https://cdn.editclips.online/showcase/luts/vlog-to-rec709.cube) |
| 6 | Flat Log to Rec.709 (Universal) | Official & Technical | LUT | Log / Flat | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=log-to-rec709-universal) | [Download](https://cdn.editclips.online/showcase/luts/log-to-rec709-universal.cube) |
| 7 | CINECOLOR Panasonic V-Log | Official & Technical | LUT | V-Log | Free | [Preview](https://cinecolor.io/products/lumix-v-log) | [Download](https://cinecolor.io/products/lumix-v-log) |
| 8 | Bransford Media V-Log → Rec.709 | Official & Technical | LUT | V-Log | Free | [Preview](https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii) | [Download](https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii) |
| 9 | V-Log Alchemy S5II Standard → V-Log | Official & Technical | LUT | Standard (adapter) | Free | [Preview](https://github.com/shenmintao/V-Log-Alchemy/tree/main/Samples/Panasonic-Standard) | [Download](https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Panasonic-Standard/Conversion/S5IIS2V.cube) |
| 10 | Like709 (Photo Style) | Official & Technical | Recipe | Like709 | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | Built in: MENU → Photo Style → Like709 |
| 11 | Portra 400 | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 12 | Kodak Gold 200 | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 13 | Ektar 100 | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 14 | CineStill 800T | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 15 | Classic Chrome | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 16 | Classic Chrome Warm | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 17 | Classic Neg | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 18 | Provia | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 19 | Astia | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 20 | Velvia | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 21 | Pro Neg Std | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 22 | Pro Neg Hi | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 23 | Nostalgic Neg | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 24 | Reala Ace | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 25 | Eterna | Film Emulation | LUT | Like709 / Rec.709 | Free | [Preview](https://www.photosbyzack.com/luts) | [Download](https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing) |
| 26 | Everyday 400 | Film Emulation | LUT | Standard / Rec.709 | Paid ($9) | [Preview](https://lumiluts.com/everyday-400.html) | [Download](https://lumiluts.com/everyday-400.html) |
| 27 | Amber 200 | Film Emulation | LUT | Standard / Rec.709 | Paid ($9) | [Preview](https://lumiluts.com/amber-200.html) | [Download](https://lumiluts.com/amber-200.html) |
| 28 | Vintage Summer | Film Emulation | LUT | Standard / Rec.709 | Paid ($9) | [Preview](https://lumiluts.com/vintage-summer.html) | [Download](https://lumiluts.com/vintage-summer.html) |
| 29 | North Light | Film Emulation | LUT | Standard / Rec.709 | Paid ($9) | [Preview](https://lumiluts.com/north-light.html) | [Download](https://lumiluts.com/north-light.html) |
| 30 | Kodak Vision3 50D (2383 print) | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog) | [Download](https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog) |
| 31 | Kodak Vision3 250D (2383 print) | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog) | [Download](https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog) |
| 32 | Kodak Vision3 500T | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-vision3-500t/?version=vlog) | [Download](https://borngraded.com/luts/sl-vision3-500t/?version=vlog) |
| 33 | Fujifilm Eterna 500 | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-eterna500/?version=vlog) | [Download](https://borngraded.com/luts/sl-eterna500/?version=vlog) |
| 34 | Fujifilm Eterna Vivid 500 | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog) | [Download](https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog) |
| 35 | Kodak Portra 800 | Film Emulation | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-portra800/?version=vlog) | [Download](https://borngraded.com/luts/sl-portra800/?version=vlog) |
| 36 | Anamorphic Night | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=anamorphic-night) | [Download](https://cdn.editclips.online/showcase/luts/anamorphic-night.cube) |
| 37 | Cinematic Dark | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=cinematic-dark) | [Download](https://cdn.editclips.online/showcase/luts/cinematic-dark.cube) |
| 38 | Desert Epic | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=desert-epic) | [Download](https://cdn.editclips.online/showcase/luts/desert-epic.cube) |
| 39 | Noir Teal | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=noir-teal) | [Download](https://cdn.editclips.online/showcase/luts/noir-teal.cube) |
| 40 | Sci-Fi Cyan | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=scifi-cyan) | [Download](https://cdn.editclips.online/showcase/luts/scifi-cyan.cube) |
| 41 | Steel Blockbuster | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=steel-blockbuster) | [Download](https://cdn.editclips.online/showcase/luts/steel-blockbuster.cube) |
| 42 | Teal & Orange Punch | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange-punch) | [Download](https://cdn.editclips.online/showcase/luts/teal-orange-punch.cube) |
| 43 | Teal & Orange | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange) | [Download](https://cdn.editclips.online/showcase/luts/teal-orange.cube) |
| 44 | Thriller Green | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=thriller-green) | [Download](https://cdn.editclips.online/showcase/luts/thriller-green.cube) |
| 45 | Bleach Bypass | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=bleach-bypass) | [Download](https://cdn.editclips.online/showcase/luts/bleach-bypass.cube) |
| 46 | Cold Shadows | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=cold-shadows) | [Download](https://cdn.editclips.online/showcase/luts/cold-shadows.cube) |
| 47 | Dark Academia | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=dark-academia) | [Download](https://cdn.editclips.online/showcase/luts/dark-academia.cube) |
| 48 | Dark Moody | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=dark-moody) | [Download](https://cdn.editclips.online/showcase/luts/dark-moody.cube) |
| 49 | Ember | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=ember) | [Download](https://cdn.editclips.online/showcase/luts/ember.cube) |
| 50 | Midnight Blue | Cinematic & Moody | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=midnight-blue) | [Download](https://cdn.editclips.online/showcase/luts/midnight-blue.cube) |
| 51 | Day for Night (Jon Simo) | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) | [Download](https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/DAY_FOR_NIGHT_Jon_Simo.zip) |
| 52 | Gritty Cinema (Jon Simo) | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) | [Download](https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/GRITTY_CINEMA_Jon_Simo.zip) |
| 53 | Vintage Vibes (Jon Simo) | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) | [Download](https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/VINTAGE_VIBES_Jon_Simo.zip) |
| 54 | Dark Floral (Devon Williams) | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) | [Download](https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Dark_Floral_Devon_Williams.zip) |
| 55 | Faded Summer (Caleb Hoover) | Cinematic & Moody | LUT | Rec.709 (after V-Log→709) | Free | [Preview](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) | [Download](https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Faded_Summer_Caleb_Hoover.zip) |
| 56 | Golden Hour | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=golden-hour) | [Download](https://cdn.editclips.online/showcase/luts/golden-hour.cube) |
| 57 | Sunset Punch | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=sunset-punch) | [Download](https://cdn.editclips.online/showcase/luts/sunset-punch.cube) |
| 58 | Tropical | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=tropical) | [Download](https://cdn.editclips.online/showcase/luts/tropical.cube) |
| 59 | Alpine | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=alpine) | [Download](https://cdn.editclips.online/showcase/luts/alpine.cube) |
| 60 | Lush Green | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=lush-green) | [Download](https://cdn.editclips.online/showcase/luts/lush-green.cube) |
| 61 | Desert Sand | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=desert-sand) | [Download](https://cdn.editclips.online/showcase/luts/desert-sand.cube) |
| 62 | City Lights | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=city-lights) | [Download](https://cdn.editclips.online/showcase/luts/city-lights.cube) |
| 63 | Autumn | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=autumn) | [Download](https://cdn.editclips.online/showcase/luts/autumn.cube) |
| 64 | Ocean Blue | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=ocean-blue) | [Download](https://cdn.editclips.online/showcase/luts/ocean-blue.cube) |
| 65 | Nordic | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=nordic) | [Download](https://cdn.editclips.online/showcase/luts/nordic.cube) |
| 66 | Documentary | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=documentary) | [Download](https://cdn.editclips.online/showcase/luts/documentary.cube) |
| 67 | Vivid Sky | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=vivid-sky) | [Download](https://cdn.editclips.online/showcase/luts/vivid-sky.cube) |
| 68 | Clean Neutral | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=clean-neutral) | [Download](https://cdn.editclips.online/showcase/luts/clean-neutral.cube) |
| 69 | Warm Lifestyle | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=warm-lifestyle) | [Download](https://cdn.editclips.online/showcase/luts/warm-lifestyle.cube) |
| 70 | Fresh Food | Travel, Street & Everyday | LUT | Rec.709 | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=fresh-food) | [Download](https://cdn.editclips.online/showcase/luts/fresh-food.cube) |
| 71 | Mono Contrast (Street B&W) | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=mono-contrast) | [Download](https://cdn.editclips.online/showcase/luts/mono-contrast.cube) |
| 72 | Mono Noir | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=mono-noir) | [Download](https://cdn.editclips.online/showcase/luts/mono-noir.cube) |
| 73 | Mono Film | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=mono-film) | [Download](https://cdn.editclips.online/showcase/luts/mono-film.cube) |
| 74 | Mono Red Filter | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=mono-red-filter) | [Download](https://cdn.editclips.online/showcase/luts/mono-red-filter.cube) |
| 75 | Mono Green Filter | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=mono-green-filter) | [Download](https://cdn.editclips.online/showcase/luts/mono-green-filter.cube) |
| 76 | Selenium Tone | Black & White | LUT | Rec.709 (or monochrome base) | Free | [Preview](https://editclips.online/tools/apply-lut-to-photo?lut=selenium-tone) | [Download](https://cdn.editclips.online/showcase/luts/selenium-tone.cube) |
| 77 | VARICAM BandW HiCon | Black & White | LUT | V-Log | Free | [Preview](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) | [Download](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip) |
| 78 | Ilford HP5 Plus 400 (Fotufilm) | Black & White | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/ff-hp5plus400/?version=vlog) | [Download](https://borngraded.com/luts/ff-hp5plus400/?version=vlog) |
| 79 | Kodak Tri-X 400 | Black & White | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-trix400/?version=vlog) | [Download](https://borngraded.com/luts/sl-trix400/?version=vlog) |
| 80 | Kodak Double-X 5222 | Black & White | LUT | V-Log | Free | [Preview](https://borngraded.com/luts/sl-doublex5222/?version=vlog) | [Download](https://borngraded.com/luts/sl-doublex5222/?version=vlog) |
| 81 | Nairobi Chrome | In-Camera S5II Recipes | Recipe | L.ClassicNeo | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 82 | Kibera Classic Neg | In-Camera S5II Recipes | Recipe | L.ClassicNeo | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 83 | Watamu Portra | In-Camera S5II Recipes | Recipe | Natural | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 84 | Maasai Gold | In-Camera S5II Recipes | Recipe | Standard | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 85 | Kilifi Faded | In-Camera S5II Recipes | Recipe | L.ClassicNeo | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 86 | Lamu Eterna | In-Camera S5II Recipes | Recipe | Cinelike D2 | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 87 | Karura Forest | In-Camera S5II Recipes | Recipe | Landscape | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 88 | Hell's Gate Velvia | In-Camera S5II Recipes | Recipe | Vivid | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 89 | Diani Astia | In-Camera S5II Recipes | Recipe | Portrait | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 90 | Amboseli Reala | In-Camera S5II Recipes | Recipe | Standard | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 91 | Nanyuki Nostalgic | In-Camera S5II Recipes | Recipe | L.ClassicNeo | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 92 | Mombasa Mono HP5 | In-Camera S5II Recipes | Recipe | L.Monochrome | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 93 | Nairobi Noir Tri-X | In-Camera S5II Recipes | Recipe | L.Monochrome D | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 94 | Leica Lamu | In-Camera S5II Recipes | Recipe | Leica Monochrome (fw 3.1+) | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 95 | Soft Skin S | In-Camera S5II Recipes | Recipe | L.Monochrome S | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 96 | Teal & Orange D2 | In-Camera S5II Recipes | Recipe | Cinelike D2 | Free | [Preview](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) | In-camera: MENU → Photo Style → set parameters below |
| 97 | Vintage Sengo | In-Camera S5II Recipes | Hybrid | V-Log + LUT | Free | [Preview](https://lumix-base.jpn.panasonic.com/color-lab) | [Download](https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_A/sengo_33.cube) |
| 98 | Blockbuster Night | In-Camera S5II Recipes | Hybrid | V-Log + LUT | Free | [Preview](https://lumix-base.jpn.panasonic.com/color-lab) | [Download](https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Dramatic_BlockBuster_33.cube) |
| 99 | Majestic Noir | In-Camera S5II Recipes | Hybrid | V-Log + LUT | Free | [Preview](https://lumix-base.jpn.panasonic.com/color-lab) | [Download](https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Majestic_Noir_33.cube) |
| 100 | Romantic Memory | In-Camera S5II Recipes | Hybrid | V-Log + LUT | Free | [Preview](https://lumix-base.jpn.panasonic.com/color-lab) | [Download](https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Romantic_Memory_33.cube) |
| 101 | CameraRig SkinTone Checker, WB & False-Color LUTs | Skin Tone & Melanin | LUT | Not stated on product page (checker, white-balance and false-colour LUTs) | Free | [Preview](https://www.youtube.com/watch?v=5O1NLCv5yL4) | [Download](https://buymeacoffee.com/camerarig/e/297310) |
| 102 | CameraRig Lumix SkinTone Balance LUT & Monitor V2 | Skin Tone & Melanin | LUT | Not stated on product page (Lumix skin-tone balance + monitor pack) | Free | [Preview](https://www.youtube.com/watch?v=ItdrvMBExj4) | [Download](https://buymeacoffee.com/camerarig/e/522457) |
| 103 | CameraRig DaVinci SkinTone LUT (65-point) | Skin Tone & Melanin | LUT | Not stated on product page (DaVinci Resolve skin-tone LUT) | Free | [Preview](https://www.youtube.com/watch?v=ItdrvMBExj4) | [Download](https://buymeacoffee.com/camerarig/e/523168) |
| 104 | CameraRig Lumix SkinTone Style LUTs + NaturalV2 | Skin Tone & Melanin | LUT | Not stated on product page (Lumix Real Time LUT styles) | Free | [Preview](https://www.youtube.com/watch?v=-NEt8bkx9ds) | [Download](https://buymeacoffee.com/camerarig/e/524538) |
| 105 | CameraRig DaVinci SkinTone Style LUTs + NaturalV2 (65-point) | Skin Tone & Melanin | LUT | Not stated on product page (DaVinci Resolve 65-point skin-tone style LUTs) | Free | [Preview](https://buymeacoffee.com/camerarig/e/524542) | [Download](https://buymeacoffee.com/camerarig/e/524542) |
| 106 | CameraRig Dynamic Range & Skin Tone Optimization | Skin Tone & Melanin | LUT | Not stated on product page (Lumix Real-Time LUTs 1–10 + Night LUT Num11) | Free | [Preview](https://www.youtube.com/watch?v=KU_ROFWt3-s) | [Download](https://buymeacoffee.com/camerarig/e/532275) |
| 107 | CameraRig Standard Like Real-Time LUT | Skin Tone & Melanin | LUT | Not stated on product page (Standard-like Real-Time LUT) | Free | [Preview](https://www.youtube.com/watch?v=tIQK19Zg9v8) | [Download](https://buymeacoffee.com/camerarig/e/547072) |
| 108 | CameraRig Night Real-Time LUTs | Cinematic & Moody | LUT | Not stated on product page (night Real-Time LUTs) | Free | [Preview](https://www.youtube.com/watch?v=0Sz6wtvv57o) | [Download](https://buymeacoffee.com/camerarig/e/549322) |
| 109 | CameraRig DJI D-Log M → V-Log (Osmo Nano) | Official & Technical | LUT | D-Log M (DJI Osmo Nano) → V-Log | Free | [Preview](https://www.youtube.com/watch?v=vnsy21-5-Kc) | [Download](https://buymeacoffee.com/camerarig/e/558324) |
| 110 | CameraRig DJI D-Log / D-Log2 / D-Log 3x → V-Log | Official & Technical | LUT | D-Log / D-Log2 / D-Log 3x (DJI) → V-Log | Free | [Preview](https://www.youtube.com/watch?v=_VuyWUjgVd0) | [Download](https://buymeacoffee.com/camerarig/e/562817) |
| 111 | CameraRig Realistic Colors | Travel, Street & Everyday | LUT | Not stated on product page (check pack README) | Free | [Preview](https://www.youtube.com/watch?v=-2AlqIO17WQ) | [Download](https://buymeacoffee.com/camerarig/e/582158) |
| 112 | CameraRig ARRI Like Real-Time LUT | ARRI & Alexa Looks | LUT | Not stated on product page (Real-Time LUT) | Free | [Preview](https://www.youtube.com/watch?v=aXHsY1XfGEE) | [Download](https://buymeacoffee.com/camerarig/e/587029) |
| 113 | CameraRig Kodak Real-Time LUTs | Film Emulation | LUT | Not stated on product page (Real-Time LUTs) | Free | [Preview](https://www.youtube.com/watch?v=5t-ESWqBWIE) | [Download](https://buymeacoffee.com/camerarig/e/593552) |
| 114 | CameraRig ARRI Like 65-point LUT | ARRI & Alexa Looks | LUT | Not stated on product page (65-point LUT) | Paid ($9.90) | [Preview](https://buymeacoffee.com/camerarig/e/587031) | [Download](https://buymeacoffee.com/camerarig/e/587031) |
| 115 | CameraRig Kodak 65-point LUTs | Film Emulation | LUT | Not stated on product page (65-point LUTs) | Paid ($10) | [Preview](https://buymeacoffee.com/camerarig/e/593559) | [Download](https://buymeacoffee.com/camerarig/e/593559) |
| 116 | GB Blue Mahoe | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip) |
| 117 | GB Cinnamon | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip) |
| 118 | GB Hazelnut | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip) |
| 119 | GB Dark Pecan | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip) |
| 120 | GB Dark Pecan II | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip) |
| 121 | GB Dark Syrup | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip) |
| 122 | GB Tawny | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip) |
| 123 | GB Caramel | Skin Tone & Melanin | LUT | Blackmagic RAW (Gen 4/5) → Rec.709 | Free | [Preview](https://www.gabrielleblackwood.com/home/downloads) | [Download](https://gabrielleblackwood.com/wp-content/uploads/2022/03/GB-LUT_Caramel.cube_.zip) |
| 124 | 1992 | Film Emulation | LUT | Vivid (VIVD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/1992) | [Download](https://www.rossandhisjpegs.com/s/1992-by-rossandhisjpegs.cube) |
| 125 | Firebird | Film Emulation | LUT | Vivid (VIVD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/firebird) | [Download](https://www.rossandhisjpegs.com/s/Firebird-by-rossandhisjpegs.cube) |
| 126 | Daisy | Film Emulation | LUT | Standard (STD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/daisy) | [Download](https://www.rossandhisjpegs.com/s/Daisy-by-rossandhisjpegs.cube) |
| 127 | Ash | Black & White | LUT | L.Monochrome D (LMONOD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/ash) | [Download](https://www.rossandhisjpegs.com/s/Ash-by-rossandhisjpegs.cube) |
| 128 | Earth | Film Emulation | LUT | Landscape (LAND) | Free | [Preview](https://www.rossandhisjpegs.com/luts/earth) | [Download](https://www.rossandhisjpegs.com/s/Earth-by-rossandhisjpegs.cube) |
| 129 | Hibiscus | Film Emulation | LUT | Portrait (PORT) | Free | [Preview](https://www.rossandhisjpegs.com/luts/hibiscus) | [Download](https://www.rossandhisjpegs.com/s/Hibiscus-by-rossandhisjpegs.cube) |
| 130 | BONBOA | Travel, Street & Everyday | LUT | Vivid (VIVD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/bonboa) | [Download](https://www.rossandhisjpegs.com/s/BONBOA-by-rossandhisjpegs.cube) |
| 131 | Neagh | Travel, Street & Everyday | LUT | Vivid (VIVD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/neagh) | [Download](https://www.rossandhisjpegs.com/s/Neagh-by-rossandhisjpegs.cube) |
| 132 | Kitaura | Film Emulation | LUT | Standard (STD) | Free | [Preview](https://www.rossandhisjpegs.com/luts/kitaura) | [Download](https://www.rossandhisjpegs.com/s/Kitaura-by-rossandhisjpegs.cube) |
| 133 | Ontario | Film Emulation | LUT | Natural (NAT) | Free | [Preview](https://www.rossandhisjpegs.com/luts/ontario) | [Download](https://www.rossandhisjpegs.com/s/Ontario-by-rossandhisjpegs.cube) |
| 134 | Ross's Autumn | Travel, Street & Everyday | LUT | Landscape (author's choice; no base tag in file) | Free | [Preview](https://www.rossandhisjpegs.com/luts/autumn) | [Download](https://www.rossandhisjpegs.com/s/Autumn_rossandhisjpegs.cube) |
| 135 | Winter | Black & White | LUT | Leica Monochrome (author's choice; no base tag in file) | Free | [Preview](https://www.rossandhisjpegs.com/luts/winter) | [Download](https://www.rossandhisjpegs.com/s/Winter_rossandhisjpegs.cube) |
| 136 | Spring | Travel, Street & Everyday | LUT | Not stated in file header (check on camera) | Free | [Preview](https://www.rossandhisjpegs.com/luts/spring) | [Download](https://www.rossandhisjpegs.com/s/Spring_rossandhisjpegs.cube) |
| 137 | Summer | Travel, Street & Everyday | LUT | Not stated in file header (check on camera) | Free | [Preview](https://www.rossandhisjpegs.com/luts/summer) | [Download](https://www.rossandhisjpegs.com/s/Summer_rossandhisjpegs.cube) |
| 138 | IWLTBAP 6500 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 139 | IWLTBAP 6800 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 140 | IWLTBAP 8120 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 141 | IWLTBAP 8370 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 142 | IWLTBAP 8700 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 143 | IWLTBAP 8700-V2 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 144 | IWLTBAP 9110 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 145 | IWLTBAP 9400 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 146 | IWLTBAP 9730 | Cinematic & Moody | LUT | V-Log | Free | [Preview](https://luts.iwltbap.com/) | [Download](https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip) |
| 147 | Kobbyshots INDOOR SKIN LUT (ISL) | Skin Tone & Melanin | LUT | Not stated in file (indoor skin-tone LUT; test on Rec.709/Standard or after V-Log→709) | Free | [Preview](https://www.youtube.com/watch?v=ZSvz2JcvmOQ) | [Download](https://drive.google.com/file/d/1jEjwmAnfys2X9Vd3qtZyFG5ImFmIgTkA/view?usp=sharing) |
| 148 | Sirmee Free Dark Skin Tone LUT Pack (8 LUTs) | Skin Tone & Melanin | LUT | Not stated on page (check the pack README) | Free | [Preview](https://iworsamuel.com/resources) | [Download](https://nestuge.com/z8yckpncc) |
| 149 | Tatashe Cinematic LUT Pack Vol 1 | Cinematic & Moody | LUT | Rec.709 | Paid ($15) | [Preview](https://iworsamuel.com/resources) | [Download](https://nestuge.com/9mwkyn7kd) |
| 150 | Rich Melanin Skintone LUTs | Skin Tone & Melanin | LUT | Not stated on Selar page | Free | [Preview](https://selar.com/76916u) | [Download](https://selar.com/76916u) |
| 151 | Chocolate Skin Tone LUTs | Skin Tone & Melanin | LUT | Not stated on Selar page | Free | [Preview](https://selar.com/721016) | [Download](https://selar.com/721016) |
| 152 | Light Skin Tone LUTs | Skin Tone & Melanin | LUT | Not stated on Selar page | Free | [Preview](https://selar.com/272261) | [Download](https://selar.com/272261) |
| 153 | Teal & Orange LUTs (Slammy) | Cinematic & Moody | LUT | Not stated on Selar page | Free | [Preview](https://selar.com/3t9791) | [Download](https://selar.com/3t9791) |
| 154 | Amazing Skin Tone LUTs | Skin Tone & Melanin | LUT | Not stated on Selar page | Paid ($8.28) | [Preview](https://selar.com/aaun) | [Download](https://selar.com/aaun) |
| 155 | Light Skin Tone LUTs Pack | Skin Tone & Melanin | LUT | Not stated on Selar page | Paid ($9.03) | [Preview](https://selar.com/nyhf) | [Download](https://selar.com/nyhf) |
| 156 | Natural Skin Tone LUTs For Dark Skin | Skin Tone & Melanin | LUT | Not stated on Sellfy page (Photoshop LUT pack of 8 LUTs) | Paid ($25) | [Preview](https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/) | [Download](https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/) |
| 157 | Ultimate Skin Tone LUT Bundle | Skin Tone & Melanin | LUT | Not stated on Sellfy page | Paid ($59 regular; $29.50 sale) | [Preview](https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/) | [Download](https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/) |
| 158 | Qazi's Insider Looks LUT Pack | Cinematic & Moody | LUT | Not stated on page (check pack README) | Free | [Preview](https://courses.waqasqazi.com/qazi-s-insider-looks) | [Download](https://courses.waqasqazi.com/qazi-s-insider-looks) |
| 159 | Caleb Hoover Free YouTube LUT Pack | Cinematic & Moody | LUT | Not stated on landing page (check pack) | Free | [Preview](https://www.hooverheightsmedia.com/caleb-hoover-free-youtube-luts) | [Download](https://thevideolab.ck.page/freelutpack) |
| 160 | Dunna Did It Lumix V-LOG Expose To The Right LUTs | Official & Technical | LUT | V-Log | Free | [Preview](https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts) | [Download](https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts) |
| 161 | Fennomenal X1 | Film Emulation | LUT | Rec.709 (Fennomenal X1; per page) | Free | [Preview](https://www.jamiefenn.com/p/free-fenn-x-lut) | [Download](https://www.jamiefenn.com/p/free-fenn-x-lut) |
| 162 | Jamie Fenn Kodak 2383 & Fuji 351 DWG Film Emulation LUTs | Film Emulation | LUT | DaVinci Wide Gamut (DWG) — post only | Free | [Preview](https://www.jamiefenn.com/p/free-dwg-film-emulation-luts) | [Download](https://www.jamiefenn.com/p/free-dwg-film-emulation-luts) |
| 163 | Cullen Kelly Kodak 2383 PFE LUT | Film Emulation | LUT | Not stated on page (Kodak 2383 print-film emulation; check README) | Free | [Preview](https://cullenkellycolor.com/toolkit/all) | [Download](https://cullenkellycolor.com/toolkit/all) |
| 164 | Gerald Undone Panasonic V-Log LUT Pack | Official & Technical | LUT | V-Log | Paid ($22.99) | [Preview](https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack) | [Download](https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack) |
| 165 | Leeming LUT Pro 4 for Panasonic S | Official & Technical | LUT | V-Log (S V-Log; pack also covers Cine-D2, HLG, BRAW and ProRes RAW per page) | Paid ($39.99) | [Preview](https://www.leeminglutpro.com/) | [Download](https://www.leeminglutpro.com/) |
| 166 | Nuru V-Log → S-Log3 (S-Gamut3.Cine) | Log & Colour Conversions | LUT | V-Log / V-Gamut → S-Log3 / S-Gamut3.Cine | Free | [Preview](https://offwhitecolor.com/blogs/insights/panasonic-v-log-to-s-log3-lut-workflow) | [Download](https://raw.githubusercontent.com/wakilibaraka/Nuru/main/data/converters/VLOGSLOG.cube) |
| 167 | Nuru V-Log → ARRI LogC3 (AWG3, EI 800) | Log & Colour Conversions | LUT | V-Log / V-Gamut → ARRI LogC3 / AWG3 (EI 800) | Free | [Preview](https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c) | [Download](https://raw.githubusercontent.com/wakilibaraka/Nuru/main/data/converters/VLOGLOGC.cube) |
| 168 | OFFWHITECOLOR V-Log → S-Log3 Conversion LUT | Log & Colour Conversions | LUT | V-Log / V-Gamut → Sony S-Log3 / S-Gamut3.Cine (DCTL also offers S-Gamut3) | Paid (€14.99) | [Preview](https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut) | [Download](https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut) |
| 169 | ARRI LogC3 LUT Package | Log & Colour Conversions | LUT | ARRI LogC3 / AWG3 | Free | [Preview](https://www.arri.com/en/learn/image-science/arri-look-files) | [Download](https://arri.canto.de/direct/other/0gk2u4aiep401b1rqfgatlqn7v/79YhGj_75U5GnJMW6Q3KJn3qYe4/original?content-type=application%2Fzip&name=ARRI+-+LogC3+LUT+Package_data.zip) |
| 170 | ARRI LogC4 LUT Package | Log & Colour Conversions | LUT | ARRI LogC4 / AWG4 | Free | [Preview](https://www.arri.com/en/learn/image-science/arri-look-files) | [Download](https://arri.canto.de/direct/other/k5kk24m2oh7r3f8kp689lek560/DWZqWVyJlemW7LH2hMhu8gxKGiY/original?content-type=application%2Fzip&name=ARRI+-+LogC4+LUT+Package_data.zip) |
| 171 | LUTCalc (log conversion generator) | Log & Colour Conversions | LUT | V-Log / V-Gamut → S-Log3, ARRI LogC3/LogC4, C-Log3, BMDFilm Gen 5 and other curves (selectable) | Free | [Preview](https://lutcalc.net/features) | [Download](https://github.com/cameramanben/LUTCalc) |
| 172 | Nick Driftwood V-Log → ARRI LogC3 Transform LUTs | Log & Colour Conversions | LUT | V-Log → ARRI LogC3 | Free | [Preview](https://www.youtube.com/watch?v=azX53Njgpcs) | [Download](https://www.youtube.com/watch?v=azX53Njgpcs) |
| 173 | ARRI Look Library LogC3 (to Rec.709) | ARRI & Alexa Looks | LUT | ARRI LogC3 / AWG3 | Free | [Preview](https://www.arri.com/en/learn/image-science/arri-look-files) | [Download](https://arri.canto.de/direct/other/ek5u0jngad2nl4u8tt5gjn241j/N6oQiad-Iu8vcpK40wySOAMP8F0/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28to+Rec709%29+3D-LUTs_data.zip) |
| 174 | ARRI Look Library LogC3 (log-to-log) | ARRI & Alexa Looks | LUT | ARRI LogC3 / AWG3 | Free | [Preview](https://www.arri.com/en/learn/image-science/arri-look-files) | [Download](https://arri.canto.de/direct/other/27l7vgn15p6kj0or4labq57f5g/nPgi_Ik_Qd6Z-rpv0-hJ4jopbSA/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28log-to-log%29+3D+LUTs_data.zip) |
| 175 | ARRI Look Library LogC4 (log-to-log) | ARRI & Alexa Looks | LUT | ARRI LogC4 / AWG4 | Free | [Preview](https://www.arri.com/en/learn/image-science/arri-look-files) | [Download](https://arri.canto.de/direct/other/24en8gaop944b81avg0hb4fk7l/zr0DY5v-l0AjPX-Lhz17qg5n150/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC4+%28log-to-log%29+3D-LUTs_data.zip) |
| 176 | V-Log Alchemy ARRI Classic 709 (V-Log) | ARRI & Alexa Looks | LUT | V-Log | Free | [Preview](https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri) | [Download](https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Arri/ARRI_LogC2Video_Classic709_VLog.cube) |
| 177 | Phantom LUTs ARRI Look 5 Pack for Panasonic | ARRI & Alexa Looks | LUT | V-Log + V-Gamut (Panasonic S5 II / S5 II X included) | Paid ($49; $79 with 11-LUT bundle) | [Preview](https://www.joelfamularo.com/colour-panasonic) | [Download](https://transactions.sendowl.com/packages/838718/52333CB7/add_to_cart) |
| 178 | Filmkit Panasonic Lumix V-Log LUTs | ARRI & Alexa Looks | LUT | V-Log (S5 II and S5 II X named on the page) | Paid ($9.95) | [Preview](https://filmkit.gumroad.com/l/panasonic-v-log-luts) | [Download](https://filmkit.gumroad.com/l/panasonic-v-log-luts) |
| 179 | Emotive Color GHAlex (Panasonic V-Log → ARRI LogC / Alexa match) | ARRI & Alexa Looks | LUT | V-Log (S5 II / S5 II X selectable) → ARRI LogC camera match | Paid (price not shown on the page read; checkout-gated) | [Preview](https://emotivecolor.com/buy) | [Download](https://e-junkie.com/ecom/gb.php?c=cart&ejc=2&cl=329756&i=1610178) |
| 180 | Nick Driftwood Free Real Time LUT Pack (35 LUTs) | Cinematic & Moody | LUT | V-Log (file headers: INPUT V-Log, OUTPUT sRGB) | Free | [Preview](https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack) | [Download](https://www.nickdriftwood.com/wp-content/uploads/2024/11/FREE-Real-Time-LUT-PAck-from-Nick-Driftwood.zip) |
| 181 | ALLRAD FILM_Pacific (Free LUT + Lightroom Preset) | Lightroom Presets & Grades | Preset | Lightroom XMP preset + .cube photo LUT (S5 II / S5 II X listed among Real Time LUT cameras) | Free | [Preview](https://www.allrad.nz/products/allrad-free-lut-film-pacific) | [Download](https://www.allrad.nz/products/allrad-free-lut-film-pacific) |
| 182 | ALLRAD 27 LUMIX Lightroom Presets | Lightroom Presets & Grades | Preset | LUMIX RAW files in Lightroom (page names LUMIX RAW generally) | Paid (NZ$56) | [Preview](https://allrad.nz/products/allrad-lightroom-preset-pack) | [Download](https://allrad.nz/products/allrad-lightroom-preset-pack) |
| 183 | PhotoEtMac Lumix S5 II / S5 II X Profiles | Lightroom Presets & Grades | Preset | S5 II / S5 II X RAW files in Lightroom Classic, Lightroom Cloud and ACR (does not work with JPEGs) | Paid (€59; normally €79) | [Preview](https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix) | [Download](https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix) |
| 184 | Fede Ranghino Kroma Pro DC-S5 II DNG Profiles | Lightroom Presets & Grades | Preset | S5 II RAW (RW2 and/or DNG); 4 DCP/DNG colour profiles | Paid (€25 sale; normally €40) | [Preview](https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii) | [Download](https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii) |
| 185 | Visual Park LUMIX Color Palette | Lightroom Presets & Grades | Preset | LUMIX RAW photos + V-Log and ARRI LogC3 PowerGrades (mixed bundle; page does not name S5 II) | Paid (US$129 / ¥19,800) | [Preview](https://visualpark-shop.com/en/product/lumix-color-palette-2) | [Download](https://visualpark-shop.com/en/product/lumix-color-palette-2) |
| 186 | Monsieur Camera Lumix S5 II / X Photo Presets | Lightroom Presets & Grades | Preset | In-camera Photo Style presets for S5 II / S5 II X / G9 II JPEGs only (not Lightroom) | Paid (€19.99) | [Preview](https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets) | [Download](https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets) |
| 187 | Juan Melara FilmUnlimited PowerGrades | Lightroom Presets & Grades | Grade | Panasonic V-Log / V-Gamut via Resolve Color Space Transform (not ACES-compatible) | Paid (US$119.99; US$129.99 with in-camera LUTs) | [Preview](https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation) | [Download](https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation) |
| 188 | Tom Bolles CinePrint35 PowerGrades | Lightroom Presets & Grades | Grade | Panasonic V-Log cameras (Resolve PowerGrade) | Paid (US$59) | [Preview](https://www.tombolles.net/cineprint35/p/powergrade) | [Download](https://shop.tombolles.net/buy?link=pAHad) |
| 189 | HueCraft DCTL Film System PowerGrade | Lightroom Presets & Grades | Grade | V-Log (select the 'Panasonic | V-Log' camera version at purchase) | Paid (US$99) | [Preview](https://huecraft.io/products/huecraft-dctl-film-system-powergrade) | [Download](https://huecraft.io/products/huecraft-dctl-film-system-powergrade) |
| 190 | Filmy PowerGrade + LUTs | Lightroom Presets & Grades | Grade | Panasonic V-Log / V-Gamut | Paid (US$79) | [Preview](https://filmycolor.com/products/filmy-powergrade) | [Download](https://filmycolor.com/products/filmy-powergrade) |
| 191 | GRAINLAB35 PowerGrade for Lumix V-Log | Lightroom Presets & Grades | Grade | V-Log (Panasonic Lumix) | Paid (€59) | [Preview](https://grainlab35.com/) | [Download](https://payhip.com/b/78hQg) |

**Type note:** `LUT` = `.cube`/`.vlt` or built-in look (including log conversions and ARRI/Alexa looks); `Recipe` / `Hybrid` = in-camera Photo Style recipes; `Preset` = Lightroom `.xmp` preset, DCP/DNG camera profile or in-camera still-photo preset; `Grade` = DaVinci Resolve PowerGrade/DCTL. Presets and grades are not `.cube` LUTs. The column heading keeps the original wording.


## Creator recommendations at a glance (exposure / profile)

53 of 191 entries have a specific recommendation from the creator or source. Entries not listed in a category below have no published recommendation beyond the required base profile and the general S5 II guidance on each card (Rec.709/Standard base, normal exposure, start at 80% opacity; V-Log: +0.7 to +1.0 EV).

### Official & Technical

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 7 | CINECOLOR Panasonic V-Log | V-Log | Use the full-frame 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file. |
| 160 | Dunna Did It Lumix V-LOG Expose To The Right LUTs | V-Log | Profile: V-Log. Expose to the right (+0.7 to +1.0 EV) and keep highlights under 95 IRE. |
| 164 | Gerald Undone Panasonic V-Log LUT Pack | V-Log | Profile: V-Log. Use the S5 II folder; expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 165 | Leeming LUT Pro 4 for Panasonic S | V-Log (S V-Log; pack also covers Cine-D2, HLG, BRAW and ProRes RAW per page) | Follow the Leeming LUT Pro ETTR exposure workflow at 100% opacity; confirm S5 II support with the vendor. |

### Log & Colour Conversions

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 166 | Nuru V-Log → S-Log3 (S-Gamut3.Cine) | V-Log / V-Gamut → S-Log3 / S-Gamut3.Cine | Workflow: V-Log → Nuru VLOGSLOG → S-Log3 creative LUT → Rec.709. 18% grey V-Log 0.423 → S-Log3 0.411. |
| 167 | Nuru V-Log → ARRI LogC3 (AWG3, EI 800) | V-Log / V-Gamut → ARRI LogC3 / AWG3 (EI 800) | Workflow for ARRI LUTs: V-Log → Nuru VLOGLOGC → ARRI LogC3 LUT → Rec.709. Do not put ARRI LogC4 LUTs after it. |
| 168 | OFFWHITECOLOR V-Log → S-Log3 Conversion LUT | V-Log / V-Gamut → Sony S-Log3 / S-Gamut3.Cine (DCTL also offers S-Gamut3) | Workflow: V-Log → OFFWHITECOLOR V-Log → S-Log3 → S-Log3 LUT → Rec.709. 18% grey = S-Log3 code 420, 90% white = 598 per the page. |
| 169 | ARRI LogC3 LUT Package | ARRI LogC3 / AWG3 | S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI LogC3 LUT → Rec.709. Not compatible with ARRI LogC4 LUTs. |
| 170 | ARRI LogC4 LUT Package | ARRI LogC4 / AWG4 | Needs LogC4 input: convert V-Log → LogC3 → LogC4 in post, or stay in LogC3 with ARRI LogC3 LUTs on the S5 II. |
| 172 | Nick Driftwood V-Log → ARRI LogC3 Transform LUTs | V-Log → ARRI LogC3 | Profile: V-Log → ARRI LogC3. Use an ARRI LogC3 LUT after the transform, never an ARRI LogC4 LUT. |

### ARRI & Alexa Looks

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 173 | ARRI Look Library LogC3 (to Rec.709) | ARRI LogC3 / AWG3 | S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI Look Library LogC3 → Rec.709. |
| 174 | ARRI Look Library LogC3 (log-to-log) | ARRI LogC3 / AWG3 | S5 II workflow: V-Log → LogC3 → Look Library log-to-log → ARRI LogC3-to-Rec.709 display LUT. Keep LogC3/LogC4 LUTs matched to their input. |
| 175 | ARRI Look Library LogC4 (log-to-log) | ARRI LogC4 / AWG4 | Needs LogC4 input: ARRI LogC4 LUTs cannot be used with LogC3 images. On S5 II stay in LogC3 unless you convert to LogC4 in post. |
| 176 | V-Log Alchemy ARRI Classic 709 (V-Log) | V-Log | Profile: V-Log (file header #LUMIXPHOTOSTYLE VLOG). Expose V-Log +0.7 to +1.0 EV; use in Real Time LUT or post. |
| 177 | Phantom LUTs ARRI Look 5 Pack for Panasonic | V-Log + V-Gamut (Panasonic S5 II / S5 II X included) | Profile: V-Log + V-Gamut. Use the 33-point files in-camera and the 65-point files for editing; expose V-Log +0.7 to +1.0 EV. |

### Film Emulation

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 11 | Portra 400 | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 12 | Kodak Gold 200 | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 13 | Ektar 100 | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 14 | CineStill 800T | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 15 | Classic Chrome | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 16 | Classic Chrome Warm | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 17 | Classic Neg | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 18 | Provia | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 19 | Astia | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 20 | Velvia | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 21 | Pro Neg Std | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 22 | Pro Neg Hi | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 23 | Nostalgic Neg | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 24 | Reala Ace | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 25 | Eterna | Like709 / Rec.709 | Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off. |
| 26 | Everyday 400 | Standard / Rec.709 | Profile: Standard / Rec.709. Opacity 80–90% for a natural blend. |
| 27 | Amber 200 | Standard / Rec.709 | Profile: Standard / Rec.709. Opacity 80–90% for a natural blend. |
| 28 | Vintage Summer | Standard / Rec.709 | Profile: Standard / Rec.709. Opacity 80–90% for a natural blend. |
| 29 | North Light | Standard / Rec.709 | Profile: Standard / Rec.709. Opacity 80–90% for a natural blend. |
| 30 | Kodak Vision3 50D (2383 print) | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 31 | Kodak Vision3 250D (2383 print) | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 32 | Kodak Vision3 500T | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 33 | Fujifilm Eterna 500 | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 34 | Fujifilm Eterna Vivid 500 | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 35 | Kodak Portra 800 | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 126 | Daisy | Standard (STD) | Expose correctly or slightly over. |
| 162 | Jamie Fenn Kodak 2383 & Fuji 351 DWG Film Emulation LUTs | DaVinci Wide Gamut (DWG) — post only | Post only: convert to DaVinci Wide Gamut in Resolve, apply the LUT, then convert to Rec.709. |

### Cinematic & Moody

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 55 | Faded Summer (Caleb Hoover) | Rec.709 (after V-Log→709) | Apply after a V-Log→Rec.709 conversion (or on a Rec.709/Standard base). On Cinelike D2/V2 it works at 80–100% when white balance matches. |
| 144 | IWLTBAP 9110 | V-Log | Try it at 50% opacity (author's suggestion). |
| 180 | Nick Driftwood Free Real Time LUT Pack (35 LUTs) | V-Log (file headers: INPUT V-Log, OUTPUT sRGB) | Profile: V-Log (INPUT: V-Log, OUTPUT: sRGB per the file header). 33-point cubes for Real Time LUT on the S5 II; rename to 8 characters or fewer for the SD card. |

### Travel, Street & Everyday

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 130 | BONBOA | Vivid (VIVD) | Profile: Vivid (or Natural/Standard at about 70% opacity). Warm up White Balance and adjust Contrast to taste. |
| 134 | Ross's Autumn | Landscape (author's choice; no base tag in file) | Profile: Landscape. Expose carefully — over- or under-exposure looks muddy. |

### Black & White

| # | LUT / Recipe | Base profile | Recommendation |
| --- | --- | --- | --- |
| 77 | VARICAM BandW HiCon | V-Log | Use BandW HiCon for hard contrast; for a flatter B&W start use BandW LoCon from the same VARICAM ZIP. |
| 78 | Ilford HP5 Plus 400 (Fotufilm) | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 79 | Kodak Tri-X 400 | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 80 | Kodak Double-X 5222 | V-Log | Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709. |
| 127 | Ash | L.Monochrome D (LMONOD) | Profile: L.Monochrome D. Sharpness around 0; Grain Low. |
| 135 | Winter | Leica Monochrome (author's choice; no base tag in file) | Profile: Leica Monochrome (fw 3.1+). Pair with film grain in-camera or in post. |

## Creator index

All entries grouped by creator, with links. Full tables per creator are in [luts-creators.md](luts-creators.md).

- **EditClips** — 38 entries · No personal YouTube/Instagram/website verified
- **Original S5 II recipe (mirrored in Kioo)** — 17 entries · No personal YouTube/Instagram/website verified
- **CameraRig (Sven Bayer)** — 15 entries · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)
- **PhotosByZack** — 15 entries · No personal YouTube/Instagram/website verified
- **Ross & His JPEGs (Ross McConaghy)** — 14 entries · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)
- **Born Graded** — 9 entries · No personal YouTube/Instagram/website verified
- **IWLTBAP (Benjamin IWLTBAP)** — 9 entries · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)
- **Gabrielle Blackwood** — 8 entries · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)
- **Slammy Photography** — 6 entries · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)
- **ARRI** — 5 entries · [Website](https://www.arri.com/)
- **LumiLUTs** — 4 entries · No personal YouTube/Instagram/website verified
- **LUMIX Color Lab (Changyun mirror) + S5II menus** — 4 entries · No personal YouTube/Instagram/website verified
- **Jon Simo** — 3 entries · No personal YouTube/Instagram/website verified
- **Panasonic VARICAM** — 3 entries · No personal YouTube/Instagram/website verified
- **Caleb Hoover** — 2 entries · [YouTube](https://www.youtube.com/@CalebHoover) · [Instagram](https://instagram.com/hhm_caleb) · [Website](https://www.hooverheightsmedia.com/store)
- **Jamie Fenn** — 2 entries · [YouTube](https://youtube.com/@JamieFenn) · [Instagram](https://instagram.com/jamie_fenn) · [Website](https://www.jamiefenn.com/color)
- **Nick Driftwood** — 2 entries · [YouTube](https://www.youtube.com/@driftwoodtv) · [Instagram](https://www.instagram.com/nickdriftwood/) · [Website](https://www.nickdriftwood.com/)
- **Nuru original (math-derived)** — 2 entries · [Website](https://github.com/wakilibaraka/Nuru)
- **Panasonic** — 2 entries · No personal YouTube/Instagram/website verified
- **Piotr Kwasnik (ALLRAD)** — 2 entries · [YouTube](https://www.youtube.com/@masterofcamera) · [Instagram](https://www.instagram.com/masterofcamera/) · [Website](https://www.allrad.nz/)
- **Prince Meyson** — 2 entries · [YouTube](https://www.youtube.com/@PrinceMeyson) · [Instagram](https://www.instagram.com/princemeyson) · [Website](https://www.princemeyson.com/about-me)
- **Sirmee (Samuel Iwor)** — 2 entries · [YouTube](https://youtube.com/@sirmee_) · [Instagram](https://instagram.com/_sirmee) · [Website](https://iworsamuel.com/resources)
- **V-Log Alchemy** — 2 entries · [Website](https://github.com/shenmintao/V-Log-Alchemy)
- **Ben Turley (LUTCalc)** — 1 entry · [Website](https://lutcalc.net/)
- **Bransford Media** — 1 entry · No personal YouTube/Instagram/website verified
- **Cullen Kelly** — 1 entry · [YouTube](https://youtube.com/@CullenKelly) · [Instagram](https://instagram.com/cullenkellycolor/) · [Website](https://cullenkellycolor.com/toolkit/all)
- **Devon Williams** — 1 entry · No personal YouTube/Instagram/website verified
- **Dunna Did It** — 1 entry · [YouTube](https://youtube.com/@dunnadidit) · [Instagram](https://instagram.com/dunnadidit) · [Website](https://www.dunnadidit.com/store)
- **Emotive Color (GHAlex)** — 1 entry · [Website](https://emotivecolor.com/)
- **Fede Ranghino** — 1 entry · [Instagram](https://www.instagram.com/federanghino/) · [Website](https://www.federanghino.photo/)
- **Filmkit** — 1 entry · [Website](https://www.filmkit.net/)
- **Filmy (Red Dog Films)** — 1 entry · [Instagram](https://www.instagram.com/filmy.color/) · [Website](https://filmycolor.com/)
- **Gerald Undone** — 1 entry · [YouTube](https://youtube.com/@geraldundone) · [Instagram](https://instagram.com/geraldundone) · [Website](https://www.geraldundone.com/luts)
- **GRAINLAB35** — 1 entry · [Website](https://grainlab35.com/)
- **HueCraft** — 1 entry · [YouTube](https://www.youtube.com/@huecraftcolor) · [Instagram](https://www.instagram.com/huecraft.io/) · [Website](https://huecraft.io/)
- **Jean-François Vibert (PhotoEtMac)** — 1 entry · [Instagram](https://www.instagram.com/vibertphoto/) · [Website](https://photoetmac.com/)
- **Joel Famularo (Phantom LUTs)** — 1 entry · [YouTube](https://www.youtube.com/@phantomluts) · [Instagram](https://www.instagram.com/phantomluts/) · [Website](https://www.joelfamularo.com/)
- **Juan Melara** — 1 entry · [YouTube](https://www.youtube.com/@JuanMelara82) · [Instagram](https://www.instagram.com/juanmelara/) · [Website](https://juanmelara.com.au/)
- **Kobbyshots** — 1 entry · [YouTube](https://www.youtube.com/@Kobbyshots) · [Instagram](https://www.instagram.com/kobbyshots/)
- **Monsieur Camera** — 1 entry · [YouTube](https://youtube.com/c/MrCamera) · [Instagram](https://instagram.com/monsieurcamera/) · [Website](https://monsieurcamera.podia.com/)
- **Noam Kroll (CINECOLOR)** — 1 entry · [YouTube](https://youtube.com/@CINECOLOR_IO) · [Instagram](https://instagram.com/cinecolor.io) · [Website](https://cinecolor.io/)
- **Paul Leeming (Leeming LUT Pro)** — 1 entry · [YouTube](https://youtube.com/visceralpsyche) · [Website](https://www.leeminglutpro.com/)
- **Thijs Kern (OFFWHITECOLOR)** — 1 entry · [Website](https://offwhitecolor.com/)
- **Tom Bolles** — 1 entry · [Instagram](https://instagram.com/tom_bolles) · [Website](https://www.tombolles.net/)
- **Visual Park (Akiya Tanaka)** — 1 entry · [YouTube](https://youtube.com/@AKIYAMOVIE) · [Instagram](https://instagram.com/akiya0104/) · [Website](https://visualpark-shop.com/)
- **Waqas Qazi** — 1 entry · [YouTube](https://youtube.com/channel/UCZ_4tLOd-iu4zBDApQsZZTw) · [Instagram](https://www.instagram.com/theqazman) · [Website](https://waqasqazi.com/)

## Detailed cards by category

### Official & Technical (15 entries)

#### 1. Panasonic VLog to V709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `VLog_to_V709_forV35_ver100.cube` · **Format:** .cube 33-point + .vlt  
**Source:** [Panasonic](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html) · **Download / source:** https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip
**Creator:** Panasonic (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Panasonic's reference conversion from V-Log/V-Gamut to Rec.709. Neutral contrast, accurate colour and a gentle highlight shoulder; the baseline for every V-Log finish.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or post; bake in Real Time LUT only when recording Rec.709. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Do not combine V-Log View Assist with a real-time LUT on the same shot (double conversion).

#### 2. Panasonic VLog RAW → V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `RAW (ProRes RAW)`  
**File(s):** `VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html) · **Download / source:** https://av.jpn.support.panasonic.com/support/share2/eww/com/dsc/lut/VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube
**Creator:** Panasonic (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Maps ProRes RAW (Ninja V / S1H-generation workflow) into V-Log/V-Gamut so V-Log LUTs and grades behave normally. Use it as the first node of a RAW finish.

**2. Expected input profile:** `RAW (ProRes RAW)`. Only for ProRes RAW (Ninja V). It is not an in-camera LUT. Run RAW → V-Log first, then apply V-Log LUTs or grade. On Rec.709 or V-Log input it shifts colour and contrast the wrong way.

**Visual preview / reference:** [Open preview or reference page](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Expose ProRes RAW on the Ninja V with waveform/false colour; no in-camera exposure shift.
- **Note:** For ProRes RAW files, not for internal V-Log footage. S5 II internal RAW output is not offered on the base S5 II.

#### 3. VARICAM Nicest 709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Nicest 709 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip
**Creator:** Panasonic VARICAM (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** VARICAM's flattering 709 transform: slightly softer contrast, warm skin and rich but controlled saturation. A safe broadcast/event baseline with more character than the stock conversion.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** 33-point E-E cube verified (35 cubes in the zip). The separate VariCam_VLTs.zip covers .vlt slots. Not the older 17-point VARICAM files.

#### 4. VARICAM LoCon Neutral

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `LoCon Neu 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip
**Creator:** Panasonic VARICAM (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Low-contrast neutral Rec.709 base that keeps highlight and shadow detail. Built for stacking a creative LUT or doing a quick grade in high-contrast scenes.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as a base; 60–85% if stacked under another LUT. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 5. V-Log to Rec.709 (EditClips)

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `vlog-to-rec709.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/vlog-to-rec709.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Clean 33-point V-Log to Rec.709 conversion with neutral white balance and a gentle toe and shoulder. A simple alternative to the Panasonic reference transform.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=vlog-to-rec709).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 6. Flat Log to Rec.709 (Universal)

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `Log / Flat`  
**File(s):** `log-to-rec709-universal.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/log-to-rec709-universal.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Universal log/flat to Rec.709 conversion for non-Panasonic log clips (S-Log, C-Log, D-Log, N-Log). Expands mids and restores contrast and saturation.

**2. Expected input profile:** `Log / Flat`. Expects a log or flat picture profile. On V-Log it works as a generic log conversion (slightly different colour from Panasonic's official LUT). On Rec.709, Standard or Cinelike it over-saturates and crushes shadows — bypass it when not shooting log.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=log-to-rec709-universal).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post, or My Photo Style LUT1 adapter + LUT2 (fw 3.1+). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Not tuned for V-Log; use the V-Log-specific entries for S5 II footage.

#### 7. CINECOLOR Panasonic V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Panasonic .cube (full-frame) from the free pack` · **Format:** .cube (grid not stated on page; 33-point likely)  
**Source:** [CINECOLOR](https://cinecolor.io/products/lumix-v-log) · **Download / source:** https://cinecolor.io/products/lumix-v-log
**Creator:** Noam Kroll (CINECOLOR) · [YouTube](https://youtube.com/@CINECOLOR_IO) · [Instagram](https://instagram.com/cinecolor.io) · [Website](https://cinecolor.io/)

**1. Look & aesthetic.** CINECOLOR's free full-frame Lumix V-Log conversion with natural contrast and a slightly filmic palette. Use the 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Use the full-frame 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file.

**Visual preview / reference:** [Open preview or reference page](https://cinecolor.io/products/lumix-v-log).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** $0 checkout/email required. Product page lists S1/S1H/S5, not S5 II by name, and does not state the grid size. The free pack has two .cube files; check LUT_3D_SIZE and convert a 65-point cube to 33-point in Resolve before loading on S5 II.

#### 8. Bransford Media V-Log → Rec.709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `BMVlogVgamutto709.cube` · **Format:** .cube 33-point (65-point in zip)  
**Source:** [Bransford Media](https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii) · **Download / source:** https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii
**Creator:** Bransford Media (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** ACES 2.0 SDR 100-nit display transform baked into a 33-point cube: precise neutral Rec.709 from V-Gamut/V-Log with clean highlight roll-off.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** ZIP also contains BMVlogVgamutto70965.cube (65-point, post only). Use the 33-point file on S5 II. Author notes it is not yet tested on camera footage.

#### 9. V-Log Alchemy S5II Standard → V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `Standard (adapter)`  
**File(s):** `S5IIS2V.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE STD)  
**Source:** [V-Log Alchemy](https://github.com/shenmintao/V-Log-Alchemy) · **Download / source:** https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Panasonic-Standard/Conversion/S5IIS2V.cube
**Creator:** V-Log Alchemy · [Website](https://github.com/shenmintao/V-Log-Alchemy)

**1. Look & aesthetic.** LUT1 adapter that maps the S5 II Standard Photo Style into V-Log, so My Photo Style can run dual-LUT recipes (adapter in LUT1, any V-Log look in LUT2) on firmware 3.1+.

**2. Expected input profile:** `Standard (adapter)`. On Standard it is an input transform only: put it in LUT1 and a V-Log look in LUT2 of My Photo Style (fw 3.1+). On V-Log it double-applies the transform and looks too dark and contrasty; on Rec.709 creative LUTs it has no purpose.

**Visual preview / reference:** [Open preview or reference page](https://github.com/shenmintao/V-Log-Alchemy/tree/main/Samples/Panasonic-Standard).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** My Photo Style: LUT1 = adapter, LUT2 = V-Log look (fw 3.1+). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in LUT1; creative V-Log LUT in LUT2 at 60–100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose for the LUT2 preview: skin ≈ 60–65 IRE; keep highlights under 95 IRE.
- **Note:** Adapter only — it adds no creative look. Dual LUT needs fw 3.1+. On V-Log footage skip it (double transform).

#### 10. Like709 (Photo Style)

**Category:** Official & Technical · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Like709`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** Built in: MENU → Photo Style → Like709
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Built-in log-like Photo Style: lifted shadows, flat contrast and wide highlight headroom. It is the neutral base recommended for PhotosByZack LUTs in Real Time LUT, and a flat-ish recording profile for post.

**2. Expected input profile:** `Like709`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Like709 |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | 0 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | 0 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Off (N/A on Like709) |
| Color Noise | Off |
| Sharpness (−5…+5) | 0 |
| Noise Reduction (−5…+5) | 0 |
| White Balance | Auto / as shot |
| WB Shift (A/B, G/M) | A0 G0 |
| Exposure Compensation | 0 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: 0 EV
- **Note:** Built-in Photo Style, not a .cube file. It is not V-Log: it cannot be monitored with V-Log View Assist.

#### 109. CameraRig DJI D-Log M → V-Log (Osmo Nano)

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `D-Log M (DJI Osmo Nano) → V-Log`  
**Format:** .cube (grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/558324) · **Download / source:** https://buymeacoffee.com/camerarig/e/558324
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Conversion LUT that maps DJI Osmo Nano D-Log M footage into V-Log/V-Gamut so V-Log LUTs and grades can be used on DJI clips. A DJI workflow tool, not an S5 II conversion.

**2. Expected input profile:** `D-Log M (DJI Osmo Nano) → V-Log`. Input is DJI log footage (D-Log M, D-Log, D-Log2 or D-Log 3x), not S5 II V-Log. Apply it as the first transform on DJI clips; on S5 II V-Log it double-applies the transform and looks too dark and contrasty.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=vnsy21-5-Kc).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post or Real Time LUT adapter for DJI D-Log M footage; not for S5 II V-Log input. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform; creative V-Log LUT after it. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose D-Log M per DJI guidance, then treat the result as V-Log.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0. Input is DJI D-Log M (Osmo Nano); on S5 II V-Log it double-applies the transform.

#### 110. CameraRig DJI D-Log / D-Log2 / D-Log 3x → V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `D-Log / D-Log2 / D-Log 3x (DJI) → V-Log`  
**Format:** .cube (3 DJI log conversions; grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/562817) · **Download / source:** https://buymeacoffee.com/camerarig/e/562817
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Conversion LUTs that map DJI D-Log, D-Log2 and D-Log 3x footage into V-Log/V-Gamut for matching DJI cameras with Lumix V-Log LUTs. Not an S5 II input conversion.

**2. Expected input profile:** `D-Log / D-Log2 / D-Log 3x (DJI) → V-Log`. Input is DJI log footage (D-Log M, D-Log, D-Log2 or D-Log 3x), not S5 II V-Log. Apply it as the first transform on DJI clips; on S5 II V-Log it double-applies the transform and looks too dark and contrasty.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=_VuyWUjgVd0).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post or Real Time LUT adapter for DJI log footage; not for S5 II V-Log input. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform; creative V-Log LUT after it. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose DJI log per DJI guidance, then treat the result as V-Log.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0. Inputs are DJI D-Log / D-Log2 / D-Log 3x; on S5 II V-Log they double-apply the transform.

#### 160. Dunna Did It Lumix V-LOG Expose To The Right LUTs

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**Format:** .cube (MONITOR and GRADING LUTs; grid not stated)  
**Source:** [Dunna Did It](https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts) · **Download / source:** https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts
**Creator:** Dunna Did It · [YouTube](https://youtube.com/@dunnadidit) · [Instagram](https://instagram.com/dunnadidit) · [Website](https://www.dunnadidit.com/store)

**1. Look & aesthetic.** Lumix V-Log Expose To The Right pack from Dunna Did It: MONITOR LUTs for V-Log View Assist and GRADING LUTs for the final V-Log to Rec.709 conversion.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Expose to the right (+0.7 to +1.0 EV) and keep highlights under 95 IRE.

**Visual preview / reference:** [Open preview or reference page](https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** MONITOR LUT in V-Log View Assist; GRADING LUT in Real Time LUT (V-Log base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** MONITOR 100% for viewing; GRADING start at 80–100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log to the right (+0.7 to +1.0 EV); keep highlights under 95 IRE.
- **Note:** $0 Squarespace checkout; contains MONITOR and GRADING LUTs. File names and grid size are not verified here; fetch-luts.sh does not download it.

#### 164. Gerald Undone Panasonic V-Log LUT Pack

**Category:** Official & Technical · **Type:** LUT · **Cost:** Paid ($22.99) · **Required base profile:** `V-Log`  
**Format:** .cube (includes a 'V-Log Undone 65' variant and an S5 IIX/S9/S5 II folder per the page)  
**Source:** [Gerald Undone](https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack) · **Download / source:** https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack
**Creator:** Gerald Undone · [YouTube](https://youtube.com/@geraldundone) · [Instagram](https://instagram.com/geraldundone) · [Website](https://www.geraldundone.com/luts)

**1. Look & aesthetic.** Paid Panasonic V-Log LUT pack from Gerald Undone, with a folder for the S5 IIX/S9/S5 II and a 65-point 'V-Log Undone 65' variant for post work.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Use the S5 II folder; expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post or Real Time LUT for the 33-point files; 65-point variants are post-only. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709.
- **Note:** Paid ($22.99). Page names an S5 IIX/S9/S5 II folder and a 65-point 'V-Log Undone 65' variant; check grid sizes before loading on the S5 II. Not downloaded by fetch-luts.sh.

#### 165. Leeming LUT Pro 4 for Panasonic S

**Category:** Official & Technical · **Type:** LUT · **Cost:** Paid ($39.99) · **Required base profile:** `V-Log (S V-Log; pack also covers Cine-D2, HLG, BRAW and ProRes RAW per page)`  
**Format:** .cube (multiple cameras/profiles; grid not stated)  
**Source:** [Leeming LUT Pro](https://www.leeminglutpro.com/) · **Download / source:** https://www.leeminglutpro.com/
**Creator:** Paul Leeming (Leeming LUT Pro) · [YouTube](https://youtube.com/visceralpsyche) · [Website](https://www.leeminglutpro.com/)

**1. Look & aesthetic.** Leeming LUT Pro 4 for Panasonic S from Paul Leeming: a paid exposure-and-colour LUT set covering S V-Log, Cine-D2, HLG, BRAW and ProRes RAW workflows.

**2. Expected input profile:** `V-Log (S V-Log; pack also covers Cine-D2, HLG, BRAW and ProRes RAW per page)`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Follow the Leeming LUT Pro ETTR exposure workflow at 100% opacity; confirm S5 II support with the vendor.

**Visual preview / reference:** [Open preview or reference page](https://www.leeminglutpro.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Load the S5 II-compatible V-Log file if the vendor confirms support; check grid size first. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Follow the Leeming LUT Pro ETTR exposure instructions.
- **Note:** Paid ($39.99). The product page lists S1H, not S5 II by name: confirm S5 II support and grid size before buying. Not downloaded by fetch-luts.sh.

### Log & Colour Conversions (7 entries)

#### 166. Nuru V-Log → S-Log3 (S-Gamut3.Cine)

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log / V-Gamut → S-Log3 / S-Gamut3.Cine`  
**File(s):** `VLOGSLOG.cube` · **Format:** .cube 33-point (V-Log input; no #LUMIXPHOTOSTYLE tag)  
**Source:** [Nuru original](https://offwhitecolor.com/blogs/insights/panasonic-v-log-to-s-log3-lut-workflow) · **Download / source:** https://raw.githubusercontent.com/wakilibaraka/Nuru/main/data/converters/VLOGSLOG.cube
**Creator:** Nuru original (math-derived) · [Website](https://github.com/wakilibaraka/Nuru)

**1. Look & aesthetic.** Nuru original conversion LUT that maps Panasonic V-Log / V-Gamut into Sony S-Log3 / S-Gamut3.Cine with the published V-Log and S-Log3 curves. Apply it first, then load S-Log3 creative LUTs or use a Resolve Color Space Transform as you would on Sony footage.

**2. Expected input profile:** `V-Log / V-Gamut → S-Log3 / S-Gamut3.Cine`. First-node converter for V-Log / V-Gamut input that outputs S-Log3 / S-Gamut3.Cine. On S5 II V-Log, apply it before S-Log3 LUTs or a CST. On Rec.709 output or after VLog_to_V709 it double-applies a log transform and looks wrong. It is a conversion, not a finished Rec.709 look.

**Creator recommendation (profile / exposure / settings):** Workflow: V-Log → Nuru VLOGSLOG → S-Log3 creative LUT → Rec.709. 18% grey V-Log 0.423 → S-Log3 0.411.

**Visual preview / reference:** [Open preview or reference page](https://offwhitecolor.com/blogs/insights/panasonic-v-log-to-s-log3-lut-workflow).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: first node V-Log → S-Log3, then apply S-Log3 LUTs. It is a conversion, not a finished Rec.709 look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform (do not blend). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log normally (+0.7 to +1.0 EV over Rec.709). 18% grey V-Log 0.423 maps to S-Log3 0.411; 90% white maps to ≈0.596.
- **Note:** Original Nuru LUT computed from published Panasonic V-Log and Sony S-Log3 specifications (V-Gamut → S-Gamut3.Cine matrix and log curves); not tested on an S5 II body and not affiliated with Panasonic or Sony. Installed by fetch-luts.sh into Log conversions as VLOGSLOG.cube (≤8 characters, SD safe). 33-point only.

#### 167. Nuru V-Log → ARRI LogC3 (AWG3, EI 800)

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log / V-Gamut → ARRI LogC3 / AWG3 (EI 800)`  
**File(s):** `VLOGLOGC.cube` · **Format:** .cube 33-point (V-Log input; no #LUMIXPHOTOSTYLE tag)  
**Source:** [Nuru original](https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c) · **Download / source:** https://raw.githubusercontent.com/wakilibaraka/Nuru/main/data/converters/VLOGLOGC.cube
**Creator:** Nuru original (math-derived) · [Website](https://github.com/wakilibaraka/Nuru)

**1. Look & aesthetic.** Nuru original conversion LUT that maps Panasonic V-Log / V-Gamut into ARRI LogC3 / ARRI Wide Gamut 3 at EI 800, so official ARRI LogC3 LUTs and the ARRI Look Library LogC3 can be applied to S5 II V-Log footage.

**2. Expected input profile:** `V-Log / V-Gamut → ARRI LogC3 / AWG3 (EI 800)`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** Workflow for ARRI LUTs: V-Log → Nuru VLOGLOGC → ARRI LogC3 LUT → Rec.709. Do not put ARRI LogC4 LUTs after it.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: first node V-Log → LogC3, then an ARRI LogC3 LUT → Rec.709. Not for ARRI LogC4 LUTs. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform (do not blend). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log normally (+0.7 to +1.0 EV over Rec.709). 18% grey V-Log 0.423 maps to LogC3 0.391 (EI 800).
- **Note:** Original Nuru LUT computed from the published Panasonic V-Log curve/primaries and the ARRI LogC3 EI 800 specification (AWG3 matrix + LogC3 curve); not tested on an S5 II body and not affiliated with Panasonic or ARRI. Installed by fetch-luts.sh into Log conversions as VLOGLOGC.cube (≤8 characters, SD safe). Feed it to ARRI LogC3 LUTs only — ARRI LogC4 LUTs need a LogC4 input.

#### 168. OFFWHITECOLOR V-Log → S-Log3 Conversion LUT

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Paid (€14.99) · **Required base profile:** `V-Log / V-Gamut → Sony S-Log3 / S-Gamut3.Cine (DCTL also offers S-Gamut3)`  
**Format:** .cube 65-point and 33-point + .dctl (Resolve Studio)  
**Source:** [OFFWHITECOLOR](https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut) · **Download / source:** https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut
**Creator:** Thijs Kern (OFFWHITECOLOR) · [Website](https://offwhitecolor.com/)

**1. Look & aesthetic.** Paid technical log-to-log conversion from OFFWHITECOLOR (colourist Thijs Kern): maps V-Log / V-Gamut to Sony S-Log3 / S-Gamut3.Cine from the published specifications, with no look, tone mapping or gamut compression, so S-Log3 creative LUTs behave as they do on Sony footage.

**2. Expected input profile:** `V-Log / V-Gamut → Sony S-Log3 / S-Gamut3.Cine (DCTL also offers S-Gamut3)`. First-node converter for V-Log / V-Gamut input that outputs S-Log3 / S-Gamut3.Cine. On S5 II V-Log, apply it before S-Log3 LUTs or a CST. On Rec.709 output or after VLog_to_V709 it double-applies a log transform and looks wrong. It is a conversion, not a finished Rec.709 look.

**Creator recommendation (profile / exposure / settings):** Workflow: V-Log → OFFWHITECOLOR V-Log → S-Log3 → S-Log3 LUT → Rec.709. 18% grey = S-Log3 code 420, 90% white = 598 per the page.

**Visual preview / reference:** [Open preview or reference page](https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: first node V-Log → S-Log3, then S-Log3 LUTs. 65-point cube and DCTL are post-only; the 33-point cube can be loaded on the S5 II. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform (do not blend). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** 18% grey maps to S-Log3 code 420 and 90% white to 598 per the product page; expose V-Log normally.
- **Note:** Paid checkout (€14.99); the download is delivered after checkout, so no direct file URL is listed. Ships 65-point and 33-point .cube plus a DCTL (Resolve Studio). Licence terms are not shown on the product page. Free alternative: Nuru VLOGSLOG.cube (33-point, not camera-tested).

#### 169. ARRI LogC3 LUT Package

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `ARRI LogC3 / AWG3`  
**Format:** .cube 33-point and 65-point (48 cubes in ZIP + naming PDF)  
**Source:** [ARRI](https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c) · **Download / source:** https://arri.canto.de/direct/other/0gk2u4aiep401b1rqfgatlqn7v/79YhGj_75U5GnJMW6Q3KJn3qYe4/original?content-type=application%2Fzip&name=ARRI+-+LogC3+LUT+Package_data.zip
**Creator:** ARRI · [Website](https://www.arri.com/)

**1. Look & aesthetic.** Official ARRI LUT package for LogC3 / AWG3 input: display transforms such as ARRI_LogC3-to-Gamma24_Rec709_D65-v1 in 33-point and 65-point grids, for finishing LogC3 footage to Rec.709, P3 or Rec.2020 gamma 2.4/2.6.

**2. Expected input profile:** `ARRI LogC3 / AWG3`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI LogC3 LUT → Rec.709. Not compatible with ARRI LogC4 LUTs.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn/image-science/arri-look-files).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Normal exposure after conversion; the LUT expects LogC3 EI 800 from V-Log → LogC3.
- **Note:** Official ARRI package, free of charge from ARRI (ZIP verified: 48 cubes, 33-point and 65-point, plus the ARRI LUT naming guide PDF). No explicit redistribution licence was found, so fetch-luts.sh does not bundle ARRI files. 65-point files are post-only on S5 II. ARRI LogC3 LUTs cannot be used on LogC4 images.

#### 170. ARRI LogC4 LUT Package

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `ARRI LogC4 / AWG4`  
**Format:** .cube 33-point and 65-point (22 cubes in ZIP + naming PDF)  
**Source:** [ARRI](https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c) · **Download / source:** https://arri.canto.de/direct/other/k5kk24m2oh7r3f8kp689lek560/DWZqWVyJlemW7LH2hMhu8gxKGiY/original?content-type=application%2Fzip&name=ARRI+-+LogC4+LUT+Package_data.zip
**Creator:** ARRI · [Website](https://www.arri.com/)

**1. Look & aesthetic.** Official ARRI LUT package for LogC4 / AWG4: LogC4-to-Rec.709 (gamma 2.4 and 2.6) display transforms and conversion LUTs in 33-point and 65-point grids. Not usable on LogC3 or V-Log footage directly.

**2. Expected input profile:** `ARRI LogC4 / AWG4`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** Needs LogC4 input: convert V-Log → LogC3 → LogC4 in post, or stay in LogC3 with ARRI LogC3 LUTs on the S5 II.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn/image-science/arri-look-files).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Do the exposure/curve match in the LogC3 → LogC4 transform; the package expects LogC4 EI 800.
- **Note:** Official ARRI package, free of charge from ARRI (ZIP verified: 22 cubes, 33-point and 65-point, plus naming guide PDF). LogC4 LUTs cannot be used with LogC3 images or V-Log directly. No explicit redistribution licence was found, so fetch-luts.sh does not bundle ARRI files.

#### 171. LUTCalc (log conversion generator)

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log / V-Gamut → S-Log3, ARRI LogC3/LogC4, C-Log3, BMDFilm Gen 5 and other curves (selectable)`  
**Format:** .cube 17/33/65-point (generated in the browser)  
**Source:** [LUTCalc (Ben Turley)](https://lutcalc.net/features) · **Download / source:** https://github.com/cameramanben/LUTCalc
**Creator:** Ben Turley (LUTCalc) · [Website](https://lutcalc.net/)

**1. Look & aesthetic.** Free browser-based LUT generator by Ben Turley for building log-to-log transforms: choose V-Log/V-Gamut as input and a target such as S-Log3, ARRI LogC3/LogC4, Canon C-Log3 or Blackmagic Film Gen 5, then export a .cube. Useful for any V-Log conversion that is not sold as a ready-made cube.

**2. Expected input profile:** `V-Log / V-Gamut → S-Log3, ARRI LogC3/LogC4, C-Log3, BMDFilm Gen 5 and other curves (selectable)`. First-node converter for V-Log / V-Gamut input that outputs S-Log3 / S-Gamut3.Cine. On S5 II V-Log, apply it before S-Log3 LUTs or a CST. On Rec.709 output or after VLog_to_V709 it double-applies a log transform and looks wrong. It is a conversion, not a finished Rec.709 look.

**Visual preview / reference:** [Open preview or reference page](https://lutcalc.net/features).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: generate a V-Log → target-log cube, apply it as the first node, then use LUTs built for that target log. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV as normal; check the waveform against the target log's grey level after conversion.
- **Note:** A tool, not a ready-made LUT file: you choose the input/output curves, gamuts and grid size, then export the cube. GPL-2.0 source at github.com/cameramanben/LUTCalc; not every curve/gamut pairing was verified in this catalog, so test charts before a paid shoot. fetch-luts.sh does not download it.

#### 172. Nick Driftwood V-Log → ARRI LogC3 Transform LUTs

**Category:** Log & Colour Conversions · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log → ARRI LogC3`  
**Format:** Transform LUTs for S5 II V-Log (grid not stated; delivered through a Facebook group Files menu)  
**Source:** [Nick Driftwood](https://www.youtube.com/watch?v=azX53Njgpcs) · **Download / source:** https://www.youtube.com/watch?v=azX53Njgpcs
**Creator:** Nick Driftwood · [YouTube](https://www.youtube.com/@driftwoodtv) · [Instagram](https://www.instagram.com/nickdriftwood/) · [Website](https://www.nickdriftwood.com/)

**1. Look & aesthetic.** Nick Driftwood's free transform LUTs that convert Lumix S5 II / S-series V-Log into ARRI LogC3, so ARRI LogC3 LUTs and looks can be used on S5 II footage. He also publishes 35 free Real Time LUTs for V-Log (listed separately).

**2. Expected input profile:** `V-Log → ARRI LogC3`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log → ARRI LogC3. Use an ARRI LogC3 LUT after the transform, never an ARRI LogC4 LUT.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=azX53Njgpcs).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: V-Log → ARRI LogC3 first, then an ARRI LogC3 LUT → Rec.709. Not for ARRI LogC4 LUTs. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as the first transform. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 before converting to LogC3; check skin after the ARRI LUT.
- **Note:** Not a public direct download: the demo video (link below) says the transform LUTs are in the Files menu of Nick Driftwood's 'S Series for Video' Facebook group, so a Facebook account and group join are needed. Grid size, file names and licence are not verified here. Alternative: Nuru VLOGLOGC.cube or LUTCalc. fetch-luts.sh does not download it.

### ARRI & Alexa Looks (9 entries)

#### 112. CameraRig ARRI Like Real-Time LUT

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Real-Time LUT)`  
**Format:** .cube (grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/587029) · **Download / source:** https://buymeacoffee.com/camerarig/e/587029
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** ARRI Like Real-Time LUT: an ARRI-style colour and highlight response for Lumix Real Time LUT use. The paid 65-point version is listed separately.

**2. Expected input profile:** `Not stated on product page (Real-Time LUT)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=aXHsY1XfGEE).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; protect skin highlights.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 114. CameraRig ARRI Like 65-point LUT

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Paid ($9.90) · **Required base profile:** `Not stated on product page (65-point LUT)`  
**Format:** .cube 65-point  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/587031) · **Download / source:** https://buymeacoffee.com/camerarig/e/587031
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Paid 65-point ARRI-style LUT from CameraRig for DaVinci Resolve and post grading, with a finer 65-point grid than the free Real-Time LUT version.

**2. Expected input profile:** `Not stated on product page (65-point LUT)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://buymeacoffee.com/camerarig/e/587031).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid Buy Me a Coffee product; not downloaded by fetch-luts.sh. Grid size and base profile follow the product page description; confirm before buying.

#### 173. ARRI Look Library LogC3 (to Rec.709)

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Free · **Required base profile:** `ARRI LogC3 / AWG3`  
**Format:** .cube 33-point (87 looks in ZIP)  
**Source:** [ARRI](https://www.arri.com/en/learn/image-science/arri-look-files) · **Download / source:** https://arri.canto.de/direct/other/ek5u0jngad2nl4u8tt5gjn241j/N6oQiad-Iu8vcpK40wySOAMP8F0/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28to+Rec709%29+3D-LUTs_data.zip
**Creator:** ARRI · [Website](https://www.arri.com/)

**1. Look & aesthetic.** Official ARRI Look Library for LogC3 cameras (ALEXA, AMIRA, ALEXA Mini), rendered straight to Rec.709: 87 numbered looks covering black-and-white, commercial, fashion, nature, city, period and cross-process styles (for example 1110 Black and White, 2110 Commercial, 3250 Cross, 3211 Vintage, 8170 70s).

**2. Expected input profile:** `ARRI LogC3 / AWG3`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI Look Library LogC3 → Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn/image-science/arri-look-files).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** LogC3 EI 800 exposure. Expose V-Log normally (+0.7 to +1.0 EV over Rec.709) before the V-Log → LogC3 conversion; trim shots after the look.
- **Note:** Official ARRI Look Library (ZIP verified: 87 cubes, 33-point, direct LogC3 → Rec.709 render). Free of charge from ARRI; no explicit redistribution licence was found, so fetch-luts.sh does not bundle it. Do not use with V-Log or LogC4 directly.

#### 174. ARRI Look Library LogC3 (log-to-log)

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Free · **Required base profile:** `ARRI LogC3 / AWG3`  
**Format:** .cube 33-point (87 looks in ZIP)  
**Source:** [ARRI](https://www.arri.com/en/learn/image-science/arri-look-files) · **Download / source:** https://arri.canto.de/direct/other/27l7vgn15p6kj0or4labq57f5g/nPgi_Ik_Qd6Z-rpv0-hJ4jopbSA/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28log-to-log%29+3D+LUTs_data.zip
**Creator:** ARRI · [Website](https://www.arri.com/)

**1. Look & aesthetic.** Official ARRI Look Library LogC3 log-to-log set: the same 87 numbered ARRI looks as log-to-log grades, so you can apply a look and then choose your own ARRI LogC3-to-Rec.709 display transform (gamma 2.4, P3 or Rec.2020) from the ARRI LogC3 LUT Package.

**2. Expected input profile:** `ARRI LogC3 / AWG3`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** S5 II workflow: V-Log → LogC3 → Look Library log-to-log → ARRI LogC3-to-Rec.709 display LUT. Keep LogC3/LogC4 LUTs matched to their input.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn/image-science/arri-look-files).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Expose V-Log normally; keep the LogC3 display transform last and do not stack a second LogC3 conversion.
- **Note:** Official ARRI Look Library log-to-log set (ZIP verified: 87 cubes, 33-point). Pair it with an ARRI LogC3 display transform; on its own it is not Rec.709. Free of charge from ARRI; no explicit redistribution licence found, so fetch-luts.sh does not bundle it.

#### 175. ARRI Look Library LogC4 (log-to-log)

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Free · **Required base profile:** `ARRI LogC4 / AWG4`  
**Format:** .cube 65-point (87 looks in ZIP)  
**Source:** [ARRI](https://www.arri.com/en/learn/image-science/arri-look-files) · **Download / source:** https://arri.canto.de/direct/other/24en8gaop944b81avg0hb4fk7l/zr0DY5v-l0AjPX-Lhz17qg5n150/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC4+%28log-to-log%29+3D-LUTs_data.zip
**Creator:** ARRI · [Website](https://www.arri.com/)

**1. Look & aesthetic.** Official ARRI Look Library for LogC4 cameras (ALEXA 35): 87 numbered log-to-log looks in 65-point cubes, for use with ARRI LogC4 footage and an ARRI LogC4 display render transform.

**2. Expected input profile:** `ARRI LogC4 / AWG4`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Creator recommendation (profile / exposure / settings):** Needs LogC4 input: ARRI LogC4 LUTs cannot be used with LogC3 images. On S5 II stay in LogC3 unless you convert to LogC4 in post.

**Visual preview / reference:** [Open preview or reference page](https://www.arri.com/en/learn/image-science/arri-look-files).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** LogC4 exposure; on S5 II do not feed LogC4 LUTs with V-Log or LogC3 footage.
- **Note:** Official ARRI Look Library for LogC4 (ZIP verified: 87 cubes, 65-point — post-only on S5 II unless converted to 33-point). Not usable with LogC3 images or V-Log directly. Free of charge from ARRI; no explicit redistribution licence found, so fetch-luts.sh does not bundle it.

#### 176. V-Log Alchemy ARRI Classic 709 (V-Log)

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `ARRI_Classic709_VLog.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE VLOG)  
**Source:** [V-Log Alchemy](https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri) · **Download / source:** https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Arri/ARRI_LogC2Video_Classic709_VLog.cube
**Creator:** V-Log Alchemy · [Website](https://github.com/shenmintao/V-Log-Alchemy)

**1. Look & aesthetic.** Free ARRI Classic 709 look on V-Log input from the V-Log Alchemy project: an ARRI LogC2Video / Alexa Classic-style Rec.709 colour render for Panasonic V-Log, ready for Real Time LUT on the S5 II.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log (file header #LUMIXPHOTOSTYLE VLOG). Expose V-Log +0.7 to +1.0 EV; use in Real Time LUT or post.

**Visual preview / reference:** [Open preview or reference page](https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log base: Real Time LUT (or My Photo Style V-Log + LUT) or post on V-Log. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; skin ≈ 60–65 IRE after the LUT.
- **Note:** Free, Apache-2.0 repository (raw .cube verified: 33-point, #LUMIXPHOTOSTYLE VLOG). It is an independent project by shenmintao, not affiliated with ARRI; it is a look, not a LogC3 conversion. Installed by fetch-luts.sh into ARRI & Alexa as ARRI_Classic709_VLog.cube — rename to 8 characters or fewer for SD.

#### 177. Phantom LUTs ARRI Look 5 Pack for Panasonic

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Paid ($49; $79 with 11-LUT bundle) · **Required base profile:** `V-Log + V-Gamut (Panasonic S5 II / S5 II X included)`  
**Format:** .cube 33-point (in-camera/monitoring) and 65-point (editing)  
**Source:** [Joel Famularo (Phantom LUTs)](https://www.joelfamularo.com/colour-panasonic) · **Download / source:** https://transactions.sendowl.com/packages/838718/52333CB7/add_to_cart
**Creator:** Joel Famularo (Phantom LUTs) · [YouTube](https://www.youtube.com/@phantomluts) · [Instagram](https://www.instagram.com/phantomluts/) · [Website](https://www.joelfamularo.com/)

**1. Look & aesthetic.** Joel Famularo's ARRI Look 5 Pack for Panasonic (Phantom LUTs): Neutral (ARRI Alexa Rec.709 emulation), Tungsten, Ice Blue, Jamaica and Utopia, built for Panasonic V-Log + V-Gamut cameras including the S5 II / S5 II X.

**2. Expected input profile:** `V-Log + V-Gamut (Panasonic S5 II / S5 II X included)`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log + V-Gamut. Use the 33-point files in-camera and the 65-point files for editing; expose V-Log +0.7 to +1.0 EV.

**Visual preview / reference:** [Open preview or reference page](https://www.joelfamularo.com/colour-panasonic).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log base: Real Time LUT with the 33-point files, or post with the 65-point editing files. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (reduce to taste for a softer look). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; 18% grey V-Log ≈ 42 IRE. Follow the Phantom LUTs PDF for camera exposure notes.
- **Note:** Paid checkout ($49 for the 5-LUT ARRI Look Pack, $79 for the 11-LUT bundle per the page); files not downloaded here. 33-point in-camera and 65-point editing grids per the product page. Add to cart goes through SendOwl.

#### 178. Filmkit Panasonic Lumix V-Log LUTs

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Paid ($9.95) · **Required base profile:** `V-Log (S5 II and S5 II X named on the page)`  
**Format:** .cube (8 LUTs; grid not stated)  
**Source:** [Filmkit](https://filmkit.gumroad.com/l/panasonic-v-log-luts) · **Download / source:** https://filmkit.gumroad.com/l/panasonic-v-log-luts
**Creator:** Filmkit · [Website](https://www.filmkit.net/)

**1. Look & aesthetic.** Eight paid V-Log LUTs for Panasonic Lumix from Filmkit, including Cinea and Cinea Teal, described as Alexa-like colour for V-Log. The product page names the S5 Mark II and S5 Mark II X as supported cameras.

**2. Expected input profile:** `V-Log (S5 II and S5 II X named on the page)`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://filmkit.gumroad.com/l/panasonic-v-log-luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log base per the product page; use in Real Time LUT or post. Check the pack README for the base and grid. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709.
- **Note:** Paid Gumroad checkout ($9.95); files not downloaded here. Grid size, file names and licence are not stated on the page, and the linked filmkit.net article returned HTTP 404 during the check on 2026-12-28.

#### 179. Emotive Color GHAlex (Panasonic V-Log → ARRI LogC / Alexa match)

**Category:** ARRI & Alexa Looks · **Type:** LUT · **Cost:** Paid (price not shown on the page read; checkout-gated) · **Required base profile:** `V-Log (S5 II / S5 II X selectable) → ARRI LogC camera match`  
**Format:** .cube 33-point (Core) or 33-point + 65-point (Complete) per the Buy page  
**Source:** [Emotive Color (GHAlex)](https://emotivecolor.com/buy) · **Download / source:** https://e-junkie.com/ecom/gb.php?c=cart&ejc=2&cl=329756&i=1610178
**Creator:** Emotive Color (GHAlex) · [Website](https://emotivecolor.com/)

**1. Look & aesthetic.** GHAlex camera-match LUTs from Emotive Color: white-balanced Panasonic V-Log footage (Lumix S5 II and S5 IIx are selectable on the Buy page) matched to an Alexa-style ARRI LogC response, with a LogC variation for ARRI-issued or other LogC display LUTs and direct theatrical/Rec.709 variations.

**2. Expected input profile:** `V-Log (S5 II / S5 II X selectable) → ARRI LogC camera match`. Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. ARRI and PowerGrade items are post-only on the S5 II.

**Visual preview / reference:** [Open preview or reference page](https://emotivecolor.com/buy).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post: pick the S5 II version, then the LogC variation before an ARRI LogC display LUT, or a direct Rec.709 variation. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (use the package's variation for how much of the match you want). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; white balance in camera as instructed in the GHAlex documentation PDF.
- **Note:** Paid, checkout-gated (E-junkie cart); the price and file list are not shown in the page content read for this entry, so confirm both at checkout. It is a measured camera match to ARRI LogC, not a pure V-Log → LogC3/LogC4 specification transform. Documentation: emotivecolor.com/files/pdf/GHAlex_Documentation.pdf. Files not downloaded here.

### Film Emulation (37 entries)

#### 11. Portra 400

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Portra 400.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm, soft skin tones with gentle contrast, creamy highlights and restrained greens and blues. A dependable portrait and everyday colour negative look.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 12. Kodak Gold 200

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Kodak Gold 200.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Golden highlights, amber midtones and punchy reds and yellows. Nostalgic summer daylight and family snapshots.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 13. Ektar 100

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Ektar 100.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Vivid saturated colour, fine contrast and strong blues and reds. Crisp landscapes, travel and bright daylight.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 14. CineStill 800T

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `CineStill 800T.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Tungsten-balanced cool cyan shadows with warm red bloom and neon-friendly colour. Night streets, tungsten interiors and neon portraits.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 15. Classic Chrome

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Chrome.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Restrained saturation, cool shadows and muted foliage with documentary calm. Street, reportage and overcast days.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 16. Classic Chrome Warm

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Chrome Warm.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** The Classic Chrome palette with amber midtones and friendlier skin. Street and documentary in late-day light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 17. Classic Neg

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Neg.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** High contrast, magenta-red highlights and deep shadows. Nostalgic street and urban colour with strong mood.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 18. Provia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Provia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Balanced vivid standard slide film: clean contrast, accurate skin and dependable colour in mixed light. General-purpose daylight.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 19. Astia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Astia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Soft contrast, flattering skin and muted-but-rich colour. Portraits, weddings and harsh midday light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 20. Velvia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Velvia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Punchy saturation, deep greens and blues and strong contrast. Landscapes, sunsets and foliage.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 21. Pro Neg Std

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Pro Neg Std.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Low-contrast muted negative with soft skin and open shadows. Portraits and flat overcast light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 22. Pro Neg Hi

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Pro Neg Hi.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Higher-contrast portrait negative with crisp skin and warm neutrals. Editorial portraits and contrasty light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 23. Nostalgic Neg

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Nostalgic Neg.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Amber highlights, cyan-green shadows and high saturation. Retro street, travel and sunset colour.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 24. Reala Ace

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Reala Ace.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Neutral, accurate colour with gentle contrast. Clean commercial, wedding and product work.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 25. Eterna

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Eterna.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing
**Creator:** PhotosByZack (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Low-contrast muted cinema colour with soft highlights and desaturated greens. Narrative film, interviews and flat light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Like709. Camera settings: noise reduction −1, sharpness −1, grain Low, colour noise Off.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

#### 26. Everyday 400

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `Everyday400.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/everyday-400.html) · **Download / source:** https://lumiluts.com/everyday-400.html
**Creator:** LumiLUTs (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Portra 400-style everyday negative: soft contrast, warm skin and gentle greens. Paid single LUT or part of the $39 bundle.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Standard / Rec.709. Opacity 80–90% for a natural blend.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/everyday-400.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

#### 27. Amber 200

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `Amber200.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/amber-200.html) · **Download / source:** https://lumiluts.com/amber-200.html
**Creator:** LumiLUTs (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Kodak Gold 200-style warmth: amber highlights, golden skin and nostalgic summer colour. A free warm version is offered on the LumiLUTs free page.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Standard / Rec.709. Opacity 80–90% for a natural blend.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/amber-200.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

#### 28. Vintage Summer

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `VintageSummer.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/vintage-summer.html) · **Download / source:** https://lumiluts.com/vintage-summer.html
**Creator:** LumiLUTs (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Sun-washed warm slides with cyan shadows and punchy reds. Beach, travel and golden-hour memories.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Standard / Rec.709. Opacity 80–90% for a natural blend.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/vintage-summer.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

#### 29. North Light

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `NorthLight.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/north-light.html) · **Download / source:** https://lumiluts.com/north-light.html
**Creator:** LumiLUTs (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool Nordic negative: restrained saturation, soft contrast and pale skin. Overcast coast, winter and quiet street scenes.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Profile: Standard / Rec.709. Opacity 80–90% for a natural blend.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/north-light.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

#### 30. Kodak Vision3 50D (2383 print)

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sf-kodak-vision3-50d · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sf-kodak-vision3-50d/) · **Download / source:** https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Daylight cinema negative printed on Kodak Vision 2383: fine grain, rich daylight colour and a contrasty print shoulder. Bright exteriors and travel.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 31. Kodak Vision3 250D (2383 print)

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sf-kodak-vision3-250d · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sf-kodak-vision3-250d/) · **Download / source:** https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Versatile daylight/tungsten hybrid cine stock: natural skin, gentle contrast and slightly warm highlights. Narrative and documentary.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 32. Kodak Vision3 500T

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-vision3-500t · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-vision3-500t/) · **Download / source:** https://borngraded.com/luts/sl-vision3-500t/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Tungsten cinema stock: cool teal shadows, deep blacks and warm practical highlights. Night exteriors and neon.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-vision3-500t/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 33. Fujifilm Eterna 500

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-eterna500 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-eterna500/) · **Download / source:** https://borngraded.com/luts/sl-eterna500/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Fuji cinema negative: low contrast, muted greens and cyan-teal shadows. Soft light, drama and interviews.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-eterna500/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 34. Fujifilm Eterna Vivid 500

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-eterna500-vivid · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-eterna500-vivid/) · **Download / source:** https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Eterna with stronger contrast and richer reds while keeping soft greens. Narrative scenes that need more bite.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 35. Kodak Portra 800

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-portra800 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-portra800/) · **Download / source:** https://borngraded.com/luts/sl-portra800/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** High-speed portrait negative: warm skin, lifted shadows and soft grain. Low light, weddings and indoor portraits.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-portra800/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

#### 113. CameraRig Kodak Real-Time LUTs

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Real-Time LUTs)`  
**Format:** .cube (Kodak Gold 200, Portra 400, Pro Image 100, Ultramax 400, Ektachrome per creator video)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/593552) · **Download / source:** https://buymeacoffee.com/camerarig/e/593552
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Five Kodak film-stock looks for Real Time LUT: Kodak Gold 200, Portra 400, Pro Image 100, Ultramax 400 and Ektachrome, as shown in the linked CameraRig video.

**2. Expected input profile:** `Not stated on product page (Real-Time LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=5t-ESWqBWIE).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; expose for the film stock you choose.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 115. CameraRig Kodak 65-point LUTs

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($10) · **Required base profile:** `Not stated on product page (65-point LUTs)`  
**Format:** .cube 65-point  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/593559) · **Download / source:** https://buymeacoffee.com/camerarig/e/593559
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Paid 65-point Kodak film-stock LUT set from CameraRig for post grading in DaVinci Resolve, matching the Kodak Real-Time looks on a finer grid.

**2. Expected input profile:** `Not stated on product page (65-point LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://buymeacoffee.com/camerarig/e/593559).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid Buy Me a Coffee product; not downloaded by fetch-luts.sh. Grid size and base profile follow the product page description; confirm before buying.

#### 124. 1992

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Vivid (VIVD)`  
**File(s):** `1992-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/1992) · **Download / source:** https://www.rossandhisjpegs.com/s/1992-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Cool retro colour-negative look with a focus on blues and magentas, inspired by a colour negative film praised for its retro charm.

**2. Expected input profile:** `Vivid (VIVD)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/1992).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Vivid (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: VIVD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 125. Firebird

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Vivid (VIVD)`  
**File(s):** `Firebird-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/firebird) · **Download / source:** https://www.rossandhisjpegs.com/s/Firebird-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Inspired by an experimental colour negative film: lots of contrast, intense fiery reds and greens that explode.

**2. Expected input profile:** `Vivid (VIVD)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/firebird).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Vivid (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: VIVD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 126. Daisy

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Standard (STD)`  
**File(s):** `Daisy-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/daisy) · **Download / source:** https://www.rossandhisjpegs.com/s/Daisy-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Pastel Head-Stock look: pale-blue highlights, minty greens and a touch of red in the shadows for halation. Warm and cool at once; best exposed correctly or slightly over.

**2. Expected input profile:** `Standard (STD)`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Creator recommendation (profile / exposure / settings):** Expose correctly or slightly over.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/daisy).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: STD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 128. Earth

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Landscape (LAND)`  
**File(s):** `Earth-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/earth) · **Download / source:** https://www.rossandhisjpegs.com/s/Earth-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Bold, punchy and contrasty Head-Stock LUT with green and blue as its focus.

**2. Expected input profile:** `Landscape (LAND)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/earth).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Landscape (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: LAND. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 129. Hibiscus

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Portrait (PORT)`  
**File(s):** `Hibiscus-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/hibiscus) · **Download / source:** https://www.rossandhisjpegs.com/s/Hibiscus-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Head-Stock LUT leaning on magenta and green with soft natural contrast and a pinch of green in the shadows. Works across landscapes and portraits.

**2. Expected input profile:** `Portrait (PORT)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/hibiscus).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Portrait (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: PORT. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 132. Kitaura

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Standard (STD)`  
**File(s):** `Kitaura-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/kitaura) · **Download / source:** https://www.rossandhisjpegs.com/s/Kitaura-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Lake LUT that recreates the feeling of film photography from Japan.

**2. Expected input profile:** `Standard (STD)`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/kitaura).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: STD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 133. Ontario

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Natural (NAT)`  
**File(s):** `Ontario-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/ontario) · **Download / source:** https://www.rossandhisjpegs.com/s/Ontario-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Lake LUT inspired by Kodak film colour; shines on days with blue skies.

**2. Expected input profile:** `Natural (NAT)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/ontario).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Natural (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: NAT. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 161. Fennomenal X1

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (Fennomenal X1; per page)`  
**Format:** .cube (grid not stated)  
**Source:** [Jamie Fenn](https://www.jamiefenn.com/p/free-fenn-x-lut) · **Download / source:** https://www.jamiefenn.com/p/free-fenn-x-lut
**Creator:** Jamie Fenn · [YouTube](https://youtube.com/@JamieFenn) · [Instagram](https://instagram.com/jamie_fenn) · [Website](https://www.jamiefenn.com/color)

**1. Look & aesthetic.** Fennomenal X1: Jamie Fenn's free Rec.709 colour look, offered at $0 with an optional paid tier. The same page also lists BLISS (DWG).

**2. Expected input profile:** `Rec.709 (Fennomenal X1; per page)`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.jamiefenn.com/p/free-fenn-x-lut).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or post on a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** $0 Sellfy checkout. BLISS on the same page is a DaVinci Wide Gamut (DWG) LUT, not for S5 II V-Log. Grid size not verified; fetch-luts.sh does not download it.

#### 162. Jamie Fenn Kodak 2383 & Fuji 351 DWG Film Emulation LUTs

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `DaVinci Wide Gamut (DWG) — post only`  
**Format:** .cube (6 film emulation LUTs; grid not stated)  
**Source:** [Jamie Fenn](https://www.jamiefenn.com/p/free-dwg-film-emulation-luts) · **Download / source:** https://www.jamiefenn.com/p/free-dwg-film-emulation-luts
**Creator:** Jamie Fenn · [YouTube](https://youtube.com/@JamieFenn) · [Instagram](https://instagram.com/jamie_fenn) · [Website](https://www.jamiefenn.com/color)

**1. Look & aesthetic.** Free 6-LUT film emulation pack from Jamie Fenn with Kodak 2383 print-film and Fuji 351 looks, built for DaVinci Wide Gamut in post.

**2. Expected input profile:** `DaVinci Wide Gamut (DWG) — post only`. Needs DaVinci Wide Gamut in post. On S5 II V-Log or Rec.709 it shifts colour and contrast; convert to DWG in Resolve, apply the LUT, then convert to Rec.709. It is not for the S5 II LUT Library.

**Creator recommendation (profile / exposure / settings):** Post only: convert to DaVinci Wide Gamut in Resolve, apply the LUT, then convert to Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://www.jamiefenn.com/p/free-dwg-film-emulation-luts).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Expose normally for Rec.709 before the DWG transform.
- **Note:** $0 Sellfy checkout; DaVinci Wide Gamut (DWG) base means post-only on the S5 II. fetch-luts.sh does not download it.

#### 163. Cullen Kelly Kodak 2383 PFE LUT

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on page (Kodak 2383 print-film emulation; check README)`  
**Format:** .cube (grid not stated)  
**Source:** [Cullen Kelly](https://cullenkellycolor.com/toolkit/all) · **Download / source:** https://cullenkellycolor.com/toolkit/all
**Creator:** Cullen Kelly · [YouTube](https://youtube.com/@CullenKelly) · [Instagram](https://instagram.com/cullenkellycolor/) · [Website](https://cullenkellycolor.com/toolkit/all)

**1. Look & aesthetic.** Free Kodak 2383 print-film emulation LUT from colourist Cullen Kelly, offered through his free LUT page alongside his paid Voyager packs.

**2. Expected input profile:** `Not stated on page (Kodak 2383 print-film emulation; check README)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://cullenkellycolor.com/toolkit/all).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the README for the base; test in post on a Rec.709/709-converted image. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** The free LUT is offered through Cullen Kelly's landing page (freelut.cullenkellycolor.com did not respond during the check on 2026-12-28); use the toolkit page for the current free download. Base profile and grid size are not verified here. fetch-luts.sh does not download it.

### Cinematic & Moody (35 entries)

#### 36. Anamorphic Night

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `anamorphic-night.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/anamorphic-night.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deep navy shadows, amber practicals and soft blue highlights. Night exteriors, neon and anamorphic-style widescreen mood.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=anamorphic-night).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 37. Cinematic Dark

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `cinematic-dark.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/cinematic-dark.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Low-key contrast, crushed blacks and desaturated midtones. Thrillers, night interiors and moody music videos.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=cinematic-dark).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 38. Desert Epic

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `desert-epic.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/desert-epic.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm ochre sand, burnt-orange highlights and cool teal skies with high contrast. Desert landscapes and epic wide shots.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=desert-epic).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 39. Noir Teal

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `noir-teal.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/noir-teal.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool teal shadows, reduced saturation and hard contrast. Crime, noir and rain-soaked streets.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=noir-teal).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 40. Sci-Fi Cyan

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `scifi-cyan.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/scifi-cyan.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cyan-steel tint, cold highlights and clean contrast. Tech commercials, sci-fi interiors and clinical corridors.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=scifi-cyan).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 41. Steel Blockbuster

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `steel-blockbuster.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/steel-blockbuster.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool steel midtones with orange highlights and high contrast. Action, trailers and large-scale drama.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=steel-blockbuster).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 42. Teal & Orange Punch

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `teal-orange-punch.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/teal-orange-punch.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Strong complementary split tone with boosted contrast and warm skin. Commercials, travel and social edits that need instant punch.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange-punch).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 43. Teal & Orange

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `teal-orange.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/teal-orange.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Balanced teal shadows and warm skin at moderate saturation. A reliable general cinematic look.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 44. Thriller Green

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `thriller-green.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/thriller-green.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Green-yellow cast in shadows and mids. Tense thrillers, forest scenes and uneasy character moments.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=thriller-green).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 45. Bleach Bypass

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `bleach-bypass.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/bleach-bypass.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Desaturated silver look with high contrast and hard edges. War, action, gritty urban stories and flashbacks.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=bleach-bypass).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 46. Cold Shadows

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `cold-shadows.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/cold-shadows.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool blue shadows and neutral highlights. Winter, grief, isolation and moody exteriors.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=cold-shadows).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 47. Dark Academia

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `dark-academia.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/dark-academia.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm brown shadows, muted greens and low brightness. Libraries, autumn interiors and vintage tailoring.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=dark-academia).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 48. Dark Moody

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `dark-moody.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/dark-moody.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Heavy shadows, rich contrast and muted colour. Moody portraits, low-key still life and night scenes.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=dark-moody).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 49. Ember

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `ember.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/ember.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Orange-red warmth in highlights and mids with deep shadows. Firelight, sunset drama and intense close-ups.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=ember).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 50. Midnight Blue

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `midnight-blue.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/midnight-blue.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deep blue cast, reduced saturation and dark mids. Twilight, city night and dream sequences.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=midnight-blue).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 51. Day for Night (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Day for Night.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/DAY_FOR_NIGHT_Jon_Simo.zip
**Creator:** Jon Simo (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Turns daylight V-Log footage into a believable moonlit blue night: cool exposure, lifted blue shadows and controlled highlights. For shooting day-for-night safely on the S5 II.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 52. Gritty Cinema (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Gritty Cinema.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/GRITTY_CINEMA_Jon_Simo.zip
**Creator:** Jon Simo (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Harder contrast, textured shadows and desaturated gritty colour. Urban drama, street stories and tense character pieces.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 53. Vintage Vibes (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Vintage Vibes.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/VINTAGE_VIBES_Jon_Simo.zip
**Creator:** Jon Simo (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm faded vintage palette with soft highlights and muted colour. Retro travel, period mood and casual lifestyle.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 54. Dark Floral (Devon Williams)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Dark Floral.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Dark_Floral_Devon_Williams.zip
**Creator:** Devon Williams (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deep, dark botanical mood with muted greens and rich shadow colour. Low-key florals, still life and shadowed foliage.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

#### 55. Faded Summer (Caleb Hoover)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (after V-Log→709)`  
**File(s):** `Faded Summer.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Faded_Summer_Caleb_Hoover.zip
**Creator:** Caleb Hoover · [YouTube](https://www.youtube.com/@CalebHoover) · [Instagram](https://instagram.com/hhm_caleb) · [Website](https://www.hooverheightsmedia.com/store)

**1. Look & aesthetic.** Washed warm highlights, lifted blacks and soft pastel colour. Sun-bleached travel, beach memories and dreamy summer footage.

**2. Expected input profile:** `Rec.709 (after V-Log→709)`. Apply only after a V-Log→Rec.709 conversion, or on Rec.709/Standard media. On V-Log directly it is too bright and thin; on Cinelike D2/V2 it works at 80–100% if white balance matches.

**Creator recommendation (profile / exposure / settings):** Apply after a V-Log→Rec.709 conversion (or on a Rec.709/Standard base). On Cinelike D2/V2 it works at 80–100% when white balance matches.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT after V-Log→709 (Rec.709 base), or post after conversion. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure after conversion; protect highlights.
- **Two-stage for V-Log:** in post, apply V-Log→Rec.709 first, then this LUT; in-camera use Rec.709/Standard base for this LUT after converting, or leave it for post.
- **Note:** Creator's page says this LUT is designed to be applied to V-Log footage AFTER a V-Log→Rec.709 conversion LUT. Nuru's fetch script runs it as a normal Rec.709 creative LUT on a 709 base.

#### 108. CameraRig Night Real-Time LUTs

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (night Real-Time LUTs)`  
**Format:** .cube (NightSoft, NightMedium, NightStrong, NightVision Black & White, NightVision Green per creator video)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/549322) · **Download / source:** https://buymeacoffee.com/camerarig/e/549322
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Night Real-Time LUT set: NightSoft, NightMedium and NightStrong for low-light colour, plus NightVision Black & White and NightVision Green for night-vision looks.

**2. Expected input profile:** `Not stated on product page (night Real-Time LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=0Sz6wtvv57o).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose for night footage; check noise in the shadows before baking.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 138. IWLTBAP 6500

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `X-6500-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Faded dream blueish look from the free IWLTBAP Color Grading Pack, per the pack changelog description.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 139. IWLTBAP 6800

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `F-6800-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Very cinematic look with strong contrast and vivid colours, per the IWLTBAP changelog.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 140. IWLTBAP 8120

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `C-8120-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** C-8120 V-Log L look listed beside C-8110 (inspired by Minority Report, 2002) in the IWLTBAP changelog, which gives no separate description for 8120.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 141. IWLTBAP 8370

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `W-8370-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Desaturated look with a bronze tint, per the IWLTBAP changelog.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 142. IWLTBAP 8700

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `F-8700-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Original F-8700 V-Log L look from the free pack; IWLTBAP later added an F-8700-V2 without describing either in the changelog.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 143. IWLTBAP 8700-V2

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `F-8700-V2-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Second version (V2) of the F-8700 V-Log L look in the free IWLTBAP pack; see the store previews and changelog.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 144. IWLTBAP 9110

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `H-9110-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** Intense blue sky with green vegetation turned atomic orange; the author suggests trying it at 50%.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Try it at 50% opacity (author's suggestion).

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 145. IWLTBAP 9400

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `X-9400-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** The older X-9400 look that IWLTBAP cites as the base for X-9810 (which adds better contrast and skin tones).

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 146. IWLTBAP 9730

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `C-9730-VLOG.cube` · **Format:** .cube 33-point (V-Log L)  
**Source:** [IWLTBAP](https://luts.iwltbap.com/) · **Download / source:** https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
**Creator:** IWLTBAP (Benjamin IWLTBAP) · [YouTube](https://www.youtube.com/@BenjaminIWLTBAP) · [Instagram](https://www.instagram.com/luts/) · [Website](https://luts.iwltbap.com/)

**1. Look & aesthetic.** C-9730 V-Log L look from the free IWLTBAP Color Grading Pack; the changelog gives no separate description.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://luts.iwltbap.com/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Free pack licence (file header): cannot be resold, shared or otherwise redistributed. fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that are not installed).

#### 149. Tatashe Cinematic LUT Pack Vol 1

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Paid ($15) · **Required base profile:** `Rec.709`  
**Format:** .cube (13 LUTs; grid not stated)  
**Source:** [Sirmee](https://iworsamuel.com/resources) · **Download / source:** https://nestuge.com/9mwkyn7kd
**Creator:** Sirmee (Samuel Iwor) · [YouTube](https://youtube.com/@sirmee_) · [Instagram](https://instagram.com/_sirmee) · [Website](https://iworsamuel.com/resources)

**1. Look & aesthetic.** Paid 13-LUT cinematic pack from Sirmee named after the Nigerian tatashe pepper, aimed at richer, warmer colour for narrative and portrait footage. Page lists Rec.709 LUTs.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://iworsamuel.com/resources).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or post on a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid Nestuge checkout ($15); page lists Rec.709 LUTs and 13 files, grid size not stated. Not a free download and not fetched by fetch-luts.sh.

#### 153. Teal & Orange LUTs (Slammy)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/3t9791
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Free teal-and-orange LUT listed on Slammy Photography's Selar store for cinematic colour contrast.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/3t9791).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Selar listing (checkout/email may be required); file names, grid size and base profile are not stated on the store page. fetch-luts.sh does not download it.

#### 158. Qazi's Insider Looks LUT Pack

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on page (check pack README)`  
**Format:** LUT pack (contents not listed on page)  
**Source:** [Waqas Qazi](https://courses.waqasqazi.com/qazi-s-insider-looks) · **Download / source:** https://courses.waqasqazi.com/qazi-s-insider-looks
**Creator:** Waqas Qazi · [YouTube](https://youtube.com/channel/UCZ_4tLOd-iu4zBDApQsZZTw) · [Instagram](https://www.instagram.com/theqazman) · [Website](https://waqasqazi.com/)

**1. Look & aesthetic.** Qazi's Insider Looks LUT Pack from colourist Waqas Qazi, offered free on his course site as an introduction to his grading looks.

**2. Expected input profile:** `Not stated on page (check pack README)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://courses.waqasqazi.com/qazi-s-insider-looks).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Free account/checkout on the Waqas Qazi course site; pack contents, grid size and base profile are not verified here. fetch-luts.sh does not download it.

#### 159. Caleb Hoover Free YouTube LUT Pack

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on landing page (check pack)`  
**Format:** LUT pack (email-gated; contents not listed)  
**Source:** [Caleb Hoover](https://www.hooverheightsmedia.com/caleb-hoover-free-youtube-luts) · **Download / source:** https://thevideolab.ck.page/freelutpack
**Creator:** Caleb Hoover · [YouTube](https://www.youtube.com/@CalebHoover) · [Instagram](https://instagram.com/hhm_caleb) · [Website](https://www.hooverheightsmedia.com/store)

**1. Look & aesthetic.** Caleb Hoover's free LUT pack for YouTube creators, delivered through an email signup from Hoover Heights Media.

**2. Expected input profile:** `Not stated on landing page (check pack)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.hooverheightsmedia.com/caleb-hoover-free-youtube-luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Email signup required (ConvertKit). Faded Summer from this creator is also in Panasonic Creator's LUTs and is installed by fetch-luts.sh. Pack contents and base profile are not verified here.

#### 180. Nick Driftwood Free Real Time LUT Pack (35 LUTs)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log (file headers: INPUT V-Log, OUTPUT sRGB)`  
**Format:** .cube 33-point (35 cubes in ZIP)  
**Source:** [Nick Driftwood](https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack) · **Download / source:** https://www.nickdriftwood.com/wp-content/uploads/2024/11/FREE-Real-Time-LUT-PAck-from-Nick-Driftwood.zip
**Creator:** Nick Driftwood · [YouTube](https://www.youtube.com/@driftwoodtv) · [Instagram](https://www.instagram.com/nickdriftwood/) · [Website](https://www.nickdriftwood.com/)

**1. Look & aesthetic.** Free 35-LUT Real Time LUT pack from Nick Driftwood for Lumix V-Log cameras: film stocks (1969, Kodakrome64, Kodakrome64v2, Velvia50, Eterna, EternaFilm, Eternal, EternalFilm), cinematic looks (Bladerunner, SE7EN7/70/8/9Lt/X/X2, Bollywood1, BollySe7En7mix, Rollerball, GoldenEye007, ApocNow1, Apocalypse_Now14, The Face, The Smile), base looks (CineBase01, CineBasePortra, LikePhoto/2/3) and colour looks (Arklight, Driftwood, Melegis, MovietoneN, Popastel, ReelScene1, VelvetDriftwood).

**2. Expected input profile:** `V-Log (file headers: INPUT V-Log, OUTPUT sRGB)`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log (INPUT: V-Log, OUTPUT: sRGB per the file header). 33-point cubes for Real Time LUT on the S5 II; rename to 8 characters or fewer for the SD card.

**Visual preview / reference:** [Open preview or reference page](https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on V-Log base (file header: INPUT V-Log, OUTPUT sRGB), or post on V-Log. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; skin ≈ 60–65 IRE after the LUT.
- **Note:** Free ZIP verified: 35 cubes, all 33-point, headers read 'For Lumix V-Log Cameras … INPUT: V-Log OUTPUT: sRGB'. Installed by fetch-luts.sh into the Cinematic folder — rename each file to 8 characters or fewer before copying to an SD card (several names are long). No per-LUT previews; looks were not reviewed on S5 II footage.

### Travel, Street & Everyday (21 entries)

#### 56. Golden Hour

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `golden-hour.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/golden-hour.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm amber sunlight, glowing highlights and soft shadows. Portraits and landscapes at sunrise or sunset.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=golden-hour).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 57. Sunset Punch

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `sunset-punch.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/sunset-punch.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Boosted magenta-orange sunsets with stronger contrast and saturation. Dramatic skies and travel posts.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=sunset-punch).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 58. Tropical

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `tropical.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/tropical.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Lush saturated greens, turquoise water and bright airy midtones. Beaches, rainforest and resort content.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=tropical).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 59. Alpine

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `alpine.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/alpine.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Crisp cool blues, clean whites and punchy contrast. Snow, mountains and clear high-altitude light.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=alpine).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 60. Lush Green

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `lush-green.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/lush-green.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deepened greens with natural skin and balanced contrast. Parks, gardens and jungle.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=lush-green).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 61. Desert Sand

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `desert-sand.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/desert-sand.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm sand tones, soft contrast and muted blues. Dunes, canyons and dry heat.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=desert-sand).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 62. City Lights

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `city-lights.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/city-lights.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Night-city contrast with warm highlights and deep blue shadows. Neon, traffic and street scenes after dark.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=city-lights).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 63. Autumn

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `autumn.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/autumn.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Amber-orange foliage, warm midtones and rich browns. Fall forests, markets and knitwear portraits.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=autumn).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 64. Ocean Blue

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `ocean-blue.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/ocean-blue.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool aqua and blue with clean contrast and bright whites. Coast, surf and poolside.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=ocean-blue).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 65. Nordic

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `nordic.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/nordic.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Cool, desaturated and clean with soft contrast and pale skin. Overcast coast, minimal architecture and winter.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=nordic).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 66. Documentary

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `documentary.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/documentary.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Natural restrained colour, gentle contrast and honest skin. Reportage, street and everyday life.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=documentary).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 67. Vivid Sky

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `vivid-sky.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/vivid-sky.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Stronger blue and cyan skies with punchy landscape colour. Big skies, mountains and travel wides.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=vivid-sky).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 68. Clean Neutral

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `clean-neutral.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/clean-neutral.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Neutral white balance, clean contrast and faithful colour. Commercial, product and interview setups.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=clean-neutral).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 69. Warm Lifestyle

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `warm-lifestyle.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/warm-lifestyle.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm airy skin, soft contrast and inviting highlights. Interiors, cafés and lifestyle content.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=warm-lifestyle).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 70. Fresh Food

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `fresh-food.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/fresh-food.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Bright whites and boosted oranges and greens with appetising contrast. Food, markets and tabletop.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=fresh-food).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

#### 111. CameraRig Realistic Colors

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (check pack README)`  
**Format:** .cube (grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/582158) · **Download / source:** https://buymeacoffee.com/camerarig/e/582158
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Realistic Colors: CameraRig's natural, true-to-life colour LUT for everyday footage, shown in the linked CameraRig video.

**2. Expected input profile:** `Not stated on product page (check pack README)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=-2AlqIO17WQ).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 130. BONBOA

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Vivid (VIVD)`  
**File(s):** `BONBOA-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/bonboa) · **Download / source:** https://www.rossandhisjpegs.com/s/BONBOA-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Warm, dreamy, peachy LUT inspired by Portugal, with pastel colour and a film-like tone. Author uses a Vivid base, or Natural/Standard at about 70% opacity.

**2. Expected input profile:** `Vivid (VIVD)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Creator recommendation (profile / exposure / settings):** Profile: Vivid (or Natural/Standard at about 70% opacity). Warm up White Balance and adjust Contrast to taste.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/bonboa).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Vivid (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: VIVD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 131. Neagh

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Vivid (VIVD)`  
**File(s):** `Neagh-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/neagh) · **Download / source:** https://www.rossandhisjpegs.com/s/Neagh-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Lake LUT that highlights the natural colours of Ireland, named after Lough Neagh.

**2. Expected input profile:** `Vivid (VIVD)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/neagh).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Vivid (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: VIVD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 134. Ross's Autumn

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Landscape (author's choice; no base tag in file)`  
**File(s):** `Autumn_rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/autumn) · **Download / source:** https://www.rossandhisjpegs.com/s/Autumn_rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Rust-coloured autumn look with a slight emerald tint in the highlights and brown shadows. Author uses a Landscape base and warns against over- or under-exposure.

**2. Expected input profile:** `Landscape (author's choice; no base tag in file)`. Match the input profile to the base shown; preview at 80% opacity before baking.

**Creator recommendation (profile / exposure / settings):** Profile: Landscape. Expose carefully — over- or under-exposure looks muddy.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/autumn).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Landscape (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: author's choice; no base tag in file. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 136. Spring

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated in file header (check on camera)`  
**File(s):** `Spring_rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/spring) · **Download / source:** https://www.rossandhisjpegs.com/s/Spring_rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Season LUT designed to capture the feeling of a fresh spring morning with cool tones.

**2. Expected input profile:** `Not stated in file header (check on camera)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/spring).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Not stated in file header (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: check on camera. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 137. Summer

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated in file header (check on camera)`  
**File(s):** `Summer_rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/summer) · **Download / source:** https://www.rossandhisjpegs.com/s/Summer_rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Season LUT made as a warm all-rounder with bold colours.

**2. Expected input profile:** `Not stated in file header (check on camera)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/summer).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Not stated in file header (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: check on camera. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

### Black & White (12 entries)

#### 71. Mono Contrast (Street B&W)

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-contrast.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-contrast.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** High-contrast black and white with crushed blacks and bright whites. Grain-friendly street and architecture.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=mono-contrast).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 72. Mono Noir

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-noir.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-noir.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deep blacks and low-key shadows with hard highlights. Noir portraits, alleys and night street.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=mono-noir).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 73. Mono Film

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-film.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-film.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Filmic black and white with a soft shoulder and gently lifted blacks. Reportage, portraits and documentary.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=mono-film).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 74. Mono Red Filter

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-red-filter.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-red-filter.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Red-filter rendering in black and white: darker skies, brighter skin and dramatic contrast. Landscapes and bold portraits.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=mono-red-filter).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 75. Mono Green Filter

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-green-filter.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-green-filter.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Green-filter rendering: smoother skin, darker lips and natural foliage tonality. Portraits outdoors.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=mono-green-filter).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 76. Selenium Tone

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `selenium-tone.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/selenium-tone.cube
**Creator:** EditClips (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Black and white with a subtle warm selenium tint in the shadows and midtones. Exhibitions, prints and portraiture.

**2. Expected input profile:** `Rec.709 (or monochrome base)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=selenium-tone).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.

#### 77. VARICAM BandW HiCon

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `BandW HiCon 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip
**Creator:** Panasonic VARICAM (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Official VARICAM high-contrast black and white from V-Log: hard highlights, deep blacks and clean monochrome separation. Music videos, fashion and dramatic B&W.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Use BandW HiCon for hard contrast; for a flatter B&W start use BandW LoCon from the same VARICAM ZIP.

**Visual preview / reference:** [Open preview or reference page](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Official Panasonic VARICAM LUT; 33-point cube verified. For a flatter B&W start use BandW LoCon from the same zip.

#### 78. Ilford HP5 Plus 400 (Fotufilm)

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `ff-hp5plus400 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/ff-hp5plus400/) · **Download / source:** https://borngraded.com/luts/ff-hp5plus400/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Classic 400 ISO black and white: visible grain, forgiving midtones and natural contrast. Street, reportage and portraits.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/ff-hp5plus400/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

#### 79. Kodak Tri-X 400

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-trix400 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-trix400/) · **Download / source:** https://borngraded.com/luts/sl-trix400/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Gritty high-contrast black and white with deep blacks and strong grain character. Street, photojournalism and night flash.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-trix400/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

#### 80. Kodak Double-X 5222

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-doublex5222 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-doublex5222/) · **Download / source:** https://borngraded.com/luts/sl-doublex5222/?version=vlog
**Creator:** Born Graded (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Classic cine black and white: contrasty, fine-grained and dramatic. Narrative film and stark portraiture.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Creator recommendation (profile / exposure / settings):** Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log +0.7 to +1.0 EV over Rec.709.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-doublex5222/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

#### 127. Ash

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `L.Monochrome D (LMONOD)`  
**File(s):** `Ash-by-rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/ash) · **Download / source:** https://www.rossandhisjpegs.com/s/Ash-by-rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Black-and-white Head-Stock LUT built on L.Monochrome D: deep blacks, vibrant whites and fine grain. Author uses Sharpness around 0 and Grain Low.

**2. Expected input profile:** `L.Monochrome D (LMONOD)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Creator recommendation (profile / exposure / settings):** Profile: L.Monochrome D. Sharpness around 0; Grain Low.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/ash).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on L.Monochrome D (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: LMONOD. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

#### 135. Winter

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Leica Monochrome (author's choice; no base tag in file)`  
**File(s):** `Winter_rossandhisjpegs.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE tag)  
**Source:** [Ross & His JPEGs](https://www.rossandhisjpegs.com/luts/winter) · **Download / source:** https://www.rossandhisjpegs.com/s/Winter_rossandhisjpegs.cube
**Creator:** Ross & His JPEGs (Ross McConaghy) · [YouTube](https://www.youtube.com/@rossandhisjpegs) · [Instagram](https://www.instagram.com/rossandhisjpegs/) · [Website](https://www.rossandhisjpegs.com/luts)

**1. Look & aesthetic.** Filmic black-and-white look with a raised black point and lowered whites, made to pair with grain. Author uses Leica Monochrome as the base Photo Style.

**2. Expected input profile:** `Leica Monochrome (author's choice; no base tag in file)`. Works as a black-and-white render on Rec.709/Standard, or as a baked look on a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.

**Creator recommendation (profile / exposure / settings):** Profile: Leica Monochrome (fw 3.1+). Pair with film grain in-camera or in post.

**Visual preview / reference:** [Open preview or reference page](https://www.rossandhisjpegs.com/luts/winter).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Leica Monochrome (baked JPEG) or post on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (author suggests trying a lower opacity for subtle results). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose correctly or slightly over; keep skin below clipping.
- **Note:** Free from Ross & His JPEGs; an optional tip jar is on the site. File header base tag: author's choice; no base tag in file. Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card.

### Skin Tone & Melanin (24 entries)

#### 101. CameraRig SkinTone Checker, WB & False-Color LUTs

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (checker, white-balance and false-colour LUTs)`  
**Format:** .cube (count and grid not stated on product page)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/297310) · **Download / source:** https://buymeacoffee.com/camerarig/e/297310
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Check and monitor pack: skin-tone checker, white-balance and false-colour LUTs for judging exposure and skin before a creative look. Not a finished colour grade.

**2. Expected input profile:** `Not stated on product page (checker, white-balance and false-colour LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=5O1NLCv5yL4).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post or monitor use (checking tools, not a creative look). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% for checking; never bake into a final grade. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Use to judge exposure and white balance before applying a creative LUT.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 102. CameraRig Lumix SkinTone Balance LUT & Monitor V2

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Lumix skin-tone balance + monitor pack)`  
**Format:** .cube (balance LUT + monitor LUT; grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/522457) · **Download / source:** https://buymeacoffee.com/camerarig/e/522457
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Lumix skin-tone balance LUT plus a monitor LUT (V2). Corrects skin balance when a shot is slightly off, with a monitoring version for judging the result on set.

**2. Expected input profile:** `Not stated on product page (Lumix skin-tone balance + monitor pack)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=ItdrvMBExj4).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; use the monitor LUT for viewing and test before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% for monitoring; test 80–100% before baking. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose as the creator shows in the linked video; keep skin around 60–65 IRE after the LUT.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 103. CameraRig DaVinci SkinTone LUT (65-point)

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (DaVinci Resolve skin-tone LUT)`  
**Format:** .cube 65-point  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/523168) · **Download / source:** https://buymeacoffee.com/camerarig/e/523168
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** DaVinci Resolve version of the CameraRig skin-tone LUT: balances skin colour in post. The file is 65-point, so it is for Resolve/Nuru grading rather than the S5 II LUT Library.

**2. Expected input profile:** `Not stated on product page (DaVinci Resolve skin-tone LUT)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=ItdrvMBExj4).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0. 65-point per the creator's video.

#### 104. CameraRig Lumix SkinTone Style LUTs + NaturalV2

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Lumix Real Time LUT styles)`  
**Format:** .cube (NaturalV2 plus monitor and style LUTs: bright, bronze, rich, porcelain, vibrant per creator videos)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/524538) · **Download / source:** https://buymeacoffee.com/camerarig/e/524538
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Lumix Real Time LUT skin styles: NaturalV2 for a clean natural base, plus bright, bronze, rich, porcelain and vibrant skin-tone styles with a monitor LUT.

**2. Expected input profile:** `Not stated on product page (Lumix Real Time LUT styles)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=-NEt8bkx9ds).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 105. CameraRig DaVinci SkinTone Style LUTs + NaturalV2 (65-point)

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (DaVinci Resolve 65-point skin-tone style LUTs)`  
**Format:** .cube 65-point  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/524542) · **Download / source:** https://buymeacoffee.com/camerarig/e/524542
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** DaVinci Resolve version of the CameraRig skin-tone style pack: NaturalV2 plus the bright, bronze, rich, porcelain and vibrant styles as 65-point cubes for post grading.

**2. Expected input profile:** `Not stated on product page (DaVinci Resolve 65-point skin-tone style LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://buymeacoffee.com/camerarig/e/524542).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0. 65-point per the product title/description.

#### 106. CameraRig Dynamic Range & Skin Tone Optimization

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Lumix Real-Time LUTs 1–10 + Night LUT Num11)`  
**Format:** .cube (Real-Time LUTs 1–10 and Night LUT Num11 per creator videos)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/532275) · **Download / source:** https://buymeacoffee.com/camerarig/e/532275
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** Ten numbered Real-Time LUTs (1–10) for dynamic-range and skin-tone optimisation, plus Night LUT Num11 for low light. The series is shown across three CameraRig videos.

**2. Expected input profile:** `Not stated on product page (Lumix Real-Time LUTs 1–10 + Night LUT Num11)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=KU_ROFWt3-s).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; try the numbered LUTs from 1 upward to match the scene.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 107. CameraRig Standard Like Real-Time LUT

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on product page (Standard-like Real-Time LUT)`  
**Format:** .cube (grid not stated)  
**Source:** [CameraRig](https://buymeacoffee.com/camerarig/e/547072) · **Download / source:** https://buymeacoffee.com/camerarig/e/547072
**Creator:** CameraRig (Sven Bayer) · [YouTube](https://www.youtube.com/@CameraRig) · [Instagram](https://www.instagram.com/camera.rig.sven/) · [Website](https://linktr.ee/camerarig)

**1. Look & aesthetic.** CameraRig's Standard Like Real-Time LUT: a natural, Standard-leaning base look for Lumix Real Time LUT use, shown in the linked CameraRig video.

**2. Expected input profile:** `Not stated on product page (Standard-like Real-Time LUT)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=tIQK19Zg9v8).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Follow the pack README for the base; Real Time LUT or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure.
- **Note:** $0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs its cart/checkout, so file names, grid size and base profile could not be verified here. Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and check out at $0.

#### 116. GB Blue Mahoe

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `GB LUT_BlueMahoe.cube` · **Format:** .cube 65-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Blue Mahoe is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Cinnamon and Hazelnut), named after the Jamaican national tree. A 65-point Blackmagic RAW → Rec.709 LUT for rich, natural skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 65-point .cube — convert to 33-point in Resolve before loading in the camera; Nuru fetch-luts.sh installs only the 33-point GB files. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 117. GB Cinnamon

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `GB LUT_Cinnamon.cube` · **Format:** .cube 65-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Cinnamon is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Blue Mahoe and Hazelnut). A 65-point Blackmagic RAW → Rec.709 LUT for warm, natural skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 65-point .cube — convert to 33-point in Resolve before loading in the camera; Nuru fetch-luts.sh installs only the 33-point GB files. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 118. GB Hazelnut

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `GB LUT_Hazelnut.cube` · **Format:** .cube 65-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Hazelnut is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Blue Mahoe and Cinnamon). A 65-point Blackmagic RAW → Rec.709 LUT for deep, natural skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 65-point .cube — convert to 33-point in Resolve before loading in the camera; Nuru fetch-luts.sh installs only the 33-point GB files. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 119. GB Dark Pecan

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `Dark Pecan.cube` · **Format:** .cube 33-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Dark Pecan is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack (with Dark Pecan II, Dark Syrup and Tawny). Built for Blackmagic RAW → Rec.709 with rich skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in post; 80–100% if matching S5 II footage. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 33-point cube. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 120. GB Dark Pecan II

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `Dark Pecan II.cube` · **Format:** .cube 33-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Dark Pecan II is the second Dark Pecan look from Gabrielle Blackwood's original 2021 GB LUTs pack. A 33-point Blackmagic RAW → Rec.709 LUT made for deep skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in post; 80–100% if matching S5 II footage. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 33-point cube. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 121. GB Dark Syrup

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `Dark Syrup.cube` · **Format:** .cube 33-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Dark Syrup is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack. Built for Blackmagic RAW → Rec.709 with rich, natural skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in post; 80–100% if matching S5 II footage. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 33-point cube. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 122. GB Tawny

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `Tawny.cube` · **Format:** .cube 33-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Tawny is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack. Built for Blackmagic RAW → Rec.709 with warm skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in post; 80–100% if matching S5 II footage. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 33-point cube. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 123. GB Caramel

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`  
**File(s):** `GB LUT_Caramel.cube` · **Format:** .cube 33-point  
**Source:** [Gabrielle Blackwood](https://www.gabrielleblackwood.com/) · **Download / source:** https://gabrielleblackwood.com/wp-content/uploads/2022/03/GB-LUT_Caramel.cube_.zip
**Creator:** Gabrielle Blackwood · [Instagram](https://www.instagram.com/gabrielle_blackwood/) · [Website](https://www.gabrielleblackwood.com/)

**1. Look & aesthetic.** Caramel is a 33-point GB LUT from Gabrielle Blackwood's 2022 release, built for Blackmagic RAW → Rec.709 with natural skin tones.

**2. Expected input profile:** `Blackmagic RAW (Gen 4/5) → Rec.709`. Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.

**Visual preview / reference:** [Open preview or reference page](https://www.gabrielleblackwood.com/home/downloads).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% in post; 80–100% if matching S5 II footage. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Rec.709 exposure after converting BRAW or V-Log→709.
- **Note:** Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. 33-point cube. (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)

#### 147. Kobbyshots INDOOR SKIN LUT (ISL)

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated in file (indoor skin-tone LUT; test on Rec.709/Standard or after V-Log→709)`  
**File(s):** `ISL.cube` · **Format:** .cube 16-point  
**Source:** [Kobbyshots](https://www.youtube.com/watch?v=ZSvz2JcvmOQ) · **Download / source:** https://drive.google.com/file/d/1jEjwmAnfys2X9Vd3qtZyFG5ImFmIgTkA/view?usp=sharing
**Creator:** Kobbyshots · [YouTube](https://www.youtube.com/@Kobbyshots) · [Instagram](https://www.instagram.com/kobbyshots/)

**1. Look & aesthetic.** Indoor skin-tone look (ISL) released free with Kobbyshots' dark-skin colour-grading tutorial. Apply to indoor portrait footage with skin in the frame; the Google Drive ZIP contains this one 16-point cube plus two MP4 test clips.

**2. Expected input profile:** `Not stated in file (indoor skin-tone LUT; test on Rec.709/Standard or after V-Log→709)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://www.youtube.com/watch?v=ZSvz2JcvmOQ).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on a Rec.709/neutral base or post; test on Standard/Natural first. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** No #LUMIXPHOTOSTYLE tag or base notes in the file. The Google Drive ZIP is about 268 MB and contains two MP4 test files; only ISL.cube is the LUT. It is a 16-point cube, which the S5 II accepts (2–33 points). fetch-luts.sh does not download this large ZIP.

#### 148. Sirmee Free Dark Skin Tone LUT Pack (8 LUTs)

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on page (check the pack README)`  
**Format:** .cube (8 LUTs; grid not stated)  
**Source:** [Sirmee](https://iworsamuel.com/resources) · **Download / source:** https://nestuge.com/z8yckpncc
**Creator:** Sirmee (Samuel Iwor) · [YouTube](https://youtube.com/@sirmee_) · [Instagram](https://instagram.com/_sirmee) · [Website](https://iworsamuel.com/resources)

**1. Look & aesthetic.** Free 8-LUT dark-skin-tone pack from Sirmee (Samuel Iwor): skin-tone looks made for dark skin and melanin-rich portraits, offered at $0 on the creator's resources page.

**2. Expected input profile:** `Not stated on page (check the pack README)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://iworsamuel.com/resources).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Nestuge checkout; individual LUT names, grid size and base profile are not stated on the store page. fetch-luts.sh does not download it.

#### 150. Rich Melanin Skintone LUTs

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/76916u
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Free Rich Melanin skin-tone LUTs listed on Slammy Photography's Selar store, made for dark skin and melanin-rich portraits.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/76916u).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Selar listing (checkout/email may be required); file names, grid size and base profile are not stated on the store page. fetch-luts.sh does not download it.

#### 151. Chocolate Skin Tone LUTs

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/721016
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Free chocolate skin-tone LUTs on Slammy's Selar store, aimed at deep brown skin tones.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/721016).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Selar listing (checkout/email may be required); file names, grid size and base profile are not stated on the store page. fetch-luts.sh does not download it. The listing returned HTTP 503 during the check on 2026-12-28; try again later.

#### 152. Light Skin Tone LUTs

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Free · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/272261
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Free light skin-tone LUTs listed on Slammy's Selar store for fair and light skin.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/272261).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** $0 Selar listing (checkout/email may be required); file names, grid size and base profile are not stated on the store page. fetch-luts.sh does not download it.

#### 154. Amazing Skin Tone LUTs

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Paid ($8.28) · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/aaun
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Paid skin-tone LUT pack from Slammy Photography on Selar for natural skin in portraits and video.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/aaun).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** Paid Selar checkout; file names, grid size and base profile are not stated on the store page. Not a free download and not fetched by fetch-luts.sh.

#### 155. Light Skin Tone LUTs Pack

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Paid ($9.03) · **Required base profile:** `Not stated on Selar page`  
**Format:** LUT download (format not stated on Selar page)  
**Source:** [Slammy Photography](https://selar.com/m/SlammyPhotography) · **Download / source:** https://selar.com/nyhf
**Creator:** Slammy Photography · [YouTube](https://www.youtube.com/@slammyphotography) · [Website](https://selar.com/m/SlammyPhotography)

**1. Look & aesthetic.** Paid Light Skin Tone LUTs pack from Slammy Photography on Selar, a larger companion to the free light-skin listing.

**2. Expected input profile:** `Not stated on Selar page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://selar.com/nyhf).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; check skin after the LUT.
- **Note:** Paid Selar checkout; file names, grid size and base profile are not stated on the store page. Not a free download and not fetched by fetch-luts.sh.

#### 156. Natural Skin Tone LUTs For Dark Skin

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Paid ($25) · **Required base profile:** `Not stated on Sellfy page (Photoshop LUT pack of 8 LUTs)`  
**Format:** LUT pack (8 LUTs; file format not stated on page)  
**Source:** [Prince Meyson](https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/) · **Download / source:** https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/
**Creator:** Prince Meyson · [YouTube](https://www.youtube.com/@PrinceMeyson) · [Instagram](https://www.instagram.com/princemeyson) · [Website](https://www.princemeyson.com/about-me)

**1. Look & aesthetic.** Paid 8-LUT pack for dark skin from Prince Meyson: natural skin-tone correction and colour for portraits, sold as a Photoshop LUT pack.

**2. Expected input profile:** `Not stated on Sellfy page (Photoshop LUT pack of 8 LUTs)`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the pack notes for the base; confirm .cube support before use on the S5 II. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid Sellfy checkout ($25). The page calls it a Photoshop LUT pack: confirm .cube support, grid size and base profile before buying for the S5 II. Not a free download and not fetched by fetch-luts.sh.

#### 157. Ultimate Skin Tone LUT Bundle

**Category:** Skin Tone & Melanin · **Type:** LUT · **Cost:** Paid ($59 regular; $29.50 sale) · **Required base profile:** `Not stated on Sellfy page`  
**Format:** LUT bundle (contents and format not fully listed on page)  
**Source:** [Prince Meyson](https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/) · **Download / source:** https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/
**Creator:** Prince Meyson · [YouTube](https://www.youtube.com/@PrinceMeyson) · [Instagram](https://www.instagram.com/princemeyson) · [Website](https://www.princemeyson.com/about-me)

**1. Look & aesthetic.** Ultimate Skin Tone LUT Bundle from Prince Meyson: the creator's paid skin-tone LUT packs combined for portraits and video edits.

**2. Expected input profile:** `Not stated on Sellfy page`. The file header or product page checked here does not state a base profile. Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log for the DJI conversions) before baking. Do not assume V-Log.

**Visual preview / reference:** [Open preview or reference page](https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Check the pack notes for the base; confirm .cube support before use on the S5 II. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid Sellfy checkout ($59 regular, $29.50 sale at check). Pack contents, grid size and base profile are not fully listed on the page; not a free download and not fetched by fetch-luts.sh.

### Lightroom Presets & Grades (11 entries)

#### 181. ALLRAD FILM_Pacific (Free LUT + Lightroom Preset)

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Free · **Required base profile:** `Lightroom XMP preset + .cube photo LUT (S5 II / S5 II X listed among Real Time LUT cameras)`  
**Format:** .xmp Lightroom preset + .cube photo LUT + guide (NZ$0.00 checkout)  
**Source:** [ALLRAD](https://www.allrad.nz/products/allrad-free-lut-film-pacific) · **Download / source:** https://www.allrad.nz/products/allrad-free-lut-film-pacific
**Creator:** Piotr Kwasnik (ALLRAD) · [YouTube](https://www.youtube.com/@masterofcamera) · [Instagram](https://www.instagram.com/masterofcamera/) · [Website](https://www.allrad.nz/)

**1. Look & aesthetic.** Free FILM_Pacific pack from ALLRAD (Piotr Kwasnik): a Pacific-film-inspired photo look delivered as both a Lightroom .xmp preset and a .cube photo LUT, with a short guide. The page lists the S5 II and S5 II X among cameras that can use the Real Time LUT.

**2. Expected input profile:** `Lightroom XMP preset + .cube photo LUT (S5 II / S5 II X listed among Real Time LUT cameras)`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://www.allrad.nz/products/allrad-free-lut-film-pacific).

**3. How to use in the Lumix S5 II.**
- **Use:** Photos: .xmp preset in Lightroom on RAW; or the .cube as an in-camera Real Time LUT on S5 II / S5 II X (listed on page).
- **Required input / profile:** Lightroom XMP preset + .cube photo LUT (S5 II / S5 II X listed among Real Time LUT cameras). Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** 100% in Lightroom; 80–100% for the .cube in camera. **Exposure:** Normal photo exposure; protect highlights.
- **Note:** $0 checkout; the download is delivered by email, so no direct file URL is visible. The S5 II / S5 II X are listed as Real Time LUT cameras; the .xmp preset is not explicitly said to be tested on S5 II RAW. Grid size of the .cube is not stated. fetch-luts.sh does not download it.

#### 182. ALLRAD 27 LUMIX Lightroom Presets

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Paid (NZ$56) · **Required base profile:** `LUMIX RAW files in Lightroom (page names LUMIX RAW generally)`  
**Format:** .xmp (27 Lightroom presets) + PDF guide  
**Source:** [ALLRAD](https://allrad.nz/products/allrad-lightroom-preset-pack) · **Download / source:** https://allrad.nz/products/allrad-lightroom-preset-pack
**Creator:** Piotr Kwasnik (ALLRAD) · [YouTube](https://www.youtube.com/@masterofcamera) · [Instagram](https://www.instagram.com/masterofcamera/) · [Website](https://www.allrad.nz/)

**1. Look & aesthetic.** Twenty-seven Lightroom presets from ALLRAD (Piotr Kwasnik) built for LUMIX RAW files, covering film-inspired colour, black-and-white and portrait looks, with a PDF guide.

**2. Expected input profile:** `LUMIX RAW files in Lightroom (page names LUMIX RAW generally)`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://allrad.nz/products/allrad-lightroom-preset-pack).

**3. How to use in the Lumix S5 II.**
- **Use:** Lightroom / Lightroom Classic: apply the .xmp preset to LUMIX RAW files; not a .cube and not for Real Time LUT.
- **Required input / profile:** LUMIX RAW files in Lightroom (page names LUMIX RAW generally). Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** 100% (Lightroom preset); adjust the included sliders to taste. **Exposure:** Normal RAW photo exposure; tune exposure after applying the preset.
- **Note:** Paid checkout (NZ$56), email download; files not downloaded here. The page names LUMIX RAW generally, not the S5 II or RW2 by name. A Lightroom-only preset pack, not a LUT.

#### 183. PhotoEtMac Lumix S5 II / S5 II X Profiles

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Paid (€59; normally €79) · **Required base profile:** `S5 II / S5 II X RAW files in Lightroom Classic, Lightroom Cloud and ACR (does not work with JPEGs)`  
**Format:** 8 .xmp camera profiles (ZIP)  
**Source:** [PhotoEtMac](https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix) · **Download / source:** https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix
**Creator:** Jean-François Vibert (PhotoEtMac) · [Instagram](https://www.instagram.com/vibertphoto/) · [Website](https://photoetmac.com/)

**1. Look & aesthetic.** Eight .xmp colour/tonal camera profiles for the Lumix S5 II and S5 II X from PhotoEtMac (Jean-François Vibert): a Lightroom/ACR starting point that changes how S5 II RAW files are rendered, as an alternative to Adobe's default profiles.

**2. Expected input profile:** `S5 II / S5 II X RAW files in Lightroom Classic, Lightroom Cloud and ACR (does not work with JPEGs)`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix).

**3. How to use in the Lumix S5 II.**
- **Use:** Lightroom Classic 8.2.1+ / Lightroom Cloud 3.1+ / ACR: install the .xmp profiles, then apply to S5 II RAW files. Not a .cube.
- **Required input / profile:** S5 II / S5 II X RAW files in Lightroom Classic, Lightroom Cloud and ACR (does not work with JPEGs). Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** 100% (profile); combine with Lightroom sliders to taste. **Exposure:** Normal RAW exposure; these profiles target S5 II RAW rendering.
- **Note:** Paid checkout (€59 at check, normally €79); files not downloaded here. Camera profiles for RAW only — the page says they do not work with JPEGs. Not for LUMIX Real Time LUT.

#### 184. Fede Ranghino Kroma Pro DC-S5 II DNG Profiles

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Paid (€25 sale; normally €40) · **Required base profile:** `S5 II RAW (RW2 and/or DNG); 4 DCP/DNG colour profiles`  
**Format:** 4 DCP/DNG colour profiles (Linear, Flat, Neutral, Standard) + .xmp B&W presets + guide  
**Source:** [Fede Ranghino](https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii) · **Download / source:** https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii
**Creator:** Fede Ranghino · [Instagram](https://www.instagram.com/federanghino/) · [Website](https://www.federanghino.photo/)

**1. Look & aesthetic.** Kroma Pro DC-S5 II colour profiles from Fede Ranghino: four camera-matching DCP/DNG profiles in Linear, Flat, Neutral and Standard flavours for S5 II RAW files, plus .xmp black-and-white presets and a guide.

**2. Expected input profile:** `S5 II RAW (RW2 and/or DNG); 4 DCP/DNG colour profiles`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii).

**3. How to use in the Lumix S5 II.**
- **Use:** Lightroom / Camera Raw on S5 II RAW (RW2 or DNG): install the DNG profiles per the guide; not a .cube.
- **Required input / profile:** S5 II RAW (RW2 and/or DNG); 4 DCP/DNG colour profiles. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** 100% (profile); use the .xmp B&W presets at 100% and adjust. **Exposure:** Normal RAW exposure; the profiles render the S5 II sensor colour.
- **Note:** Paid checkout (€25 sale, normally €40 per the page); files not downloaded here. These are sensor colour calibration profiles, not film emulation LUTs. Supports S5 II RW2 and/or DNG RAW files; not for JPEG or in-camera LUT use.

#### 185. Visual Park LUMIX Color Palette

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Paid (US$129 / ¥19,800) · **Required base profile:** `LUMIX RAW photos + V-Log and ARRI LogC3 PowerGrades (mixed bundle; page does not name S5 II)`  
**Format:** 5 Lightroom presets, 2 Real Time LUTs, 4 LUTs, 2 Resolve PowerGrades (V-Log, ARRI LogC3)  
**Source:** [Visual Park](https://visualpark-shop.com/en/product/lumix-color-palette-2) · **Download / source:** https://visualpark-shop.com/en/product/lumix-color-palette-2
**Creator:** Visual Park (Akiya Tanaka) · [YouTube](https://youtube.com/@AKIYAMOVIE) · [Instagram](https://instagram.com/akiya0104/) · [Website](https://visualpark-shop.com/)

**1. Look & aesthetic.** Visual Park's LUMIX Color Palette bundle: 5 Lightroom presets with skin-tone variants, 2 Real Time LUTs, 4 LUTs and 2 DaVinci Resolve PowerGrades (one V-Log, one ARRI LogC3), built around a film-inspired colour palette for LUMIX cameras.

**2. Expected input profile:** `LUMIX RAW photos + V-Log and ARRI LogC3 PowerGrades (mixed bundle; page does not name S5 II)`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://visualpark-shop.com/en/product/lumix-color-palette-2).

**3. How to use in the Lumix S5 II.**
- **Use:** Mixed: Lightroom presets for photos, 2 Real Time LUTs for in-camera, 4 LUTs and 2 Resolve PowerGrades (V-Log and ARRI LogC3) for post.
- **Required input / profile:** LUMIX RAW photos + V-Log and ARRI LogC3 PowerGrades (mixed bundle; page does not name S5 II). Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** 100% preset/LUT; tune blend to taste. **Exposure:** Normal exposure; for the V-Log PowerGrade expose V-Log +0.7 to +1.0 EV over Rec.709.
- **Note:** Paid (US$129 / ¥19,800 per the page); files not downloaded here. The page names LUMIX cameras and RAW, not the S5 II by name, and does not list every file extension. A 14-day refund policy is linked; no separate commercial-use licence was verified.

#### 186. Monsieur Camera Lumix S5 II / X Photo Presets

**Category:** Lightroom Presets & Grades · **Type:** Preset · **Cost:** Paid (€19.99) · **Required base profile:** `In-camera Photo Style presets for S5 II / S5 II X / G9 II JPEGs only (not Lightroom)`  
**Format:** 5 in-camera photo presets + 2 video tutorials (exact file format not stated)  
**Source:** [Monsieur Camera](https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets) · **Download / source:** https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets
**Creator:** Monsieur Camera · [YouTube](https://youtube.com/c/MrCamera) · [Instagram](https://instagram.com/monsieurcamera/) · [Website](https://monsieurcamera.podia.com/)

**1. Look & aesthetic.** Five in-camera photo presets from Monsieur Camera for the Lumix S5 II / S5 II X (also G9 II): CineStill, Nostalgia, Across B&W, Classic Chrome and C200, with two tutorial videos. These are still-photo looks for in-camera JPEGs, not Lightroom presets or .cube LUTs.

**2. Expected input profile:** `In-camera Photo Style presets for S5 II / S5 II X / G9 II JPEGs only (not Lightroom)`. Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.

**Visual preview / reference:** [Open preview or reference page](https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets).

**3. How to use in the Lumix S5 II.**
- **Use:** In-camera photo presets on S5 II / S5 II X for JPEG stills only (page says not Lightroom). Check the pack instructions for the import file type.
- **Required input / profile:** In-camera Photo Style presets for S5 II / S5 II X / G9 II JPEGs only (not Lightroom). Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera photo preset), not a .cube. It does nothing in the S5 II LUT Library or in Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, or in-camera for JPEG stills); for video use a LUT instead.
- **Strength / blend:** N/A (in-camera preset); adjust in-camera to taste. **Exposure:** Normal photo exposure; protect highlights.
- **Note:** Paid checkout (€19.99); files not downloaded here. In-camera JPEG photo presets only — the page explicitly says they are not Lightroom presets, and they are not .cube LUTs for video.

#### 187. Juan Melara FilmUnlimited PowerGrades

**Category:** Lightroom Presets & Grades · **Type:** Grade · **Cost:** Paid (US$119.99; US$129.99 with in-camera LUTs) · **Required base profile:** `Panasonic V-Log / V-Gamut via Resolve Color Space Transform (not ACES-compatible)`  
**Format:** Resolve PowerGrades + optional in-camera LUTs; Resolve 17.2+ (YRGB or RCM), grain needs Studio  
**Source:** [Juan Melara](https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation) · **Download / source:** https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation
**Creator:** Juan Melara · [YouTube](https://www.youtube.com/@JuanMelara82) · [Instagram](https://www.instagram.com/juanmelara/) · [Website](https://juanmelara.com.au/)

**1. Look & aesthetic.** FilmUnlimited from colourist Juan Melara: a flexible Resolve PowerGrade film emulation with Kodak Vision3 250D and 500T negative stocks printed on Kodak 2383, with grain, halation and gate weave, plus an SDR Rec.709 output. Supports Panasonic V-Log / V-Gamut through a Colour Space Transform.

**2. Expected input profile:** `Panasonic V-Log / V-Gamut via Resolve Color Space Transform (not ACES-compatible)`. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.

**Visual preview / reference:** [Open preview or reference page](https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation).

**3. How to use in the Lumix S5 II.**
- **Use:** Post only: DaVinci Resolve 17.2+ PowerGrade; set input to Panasonic V-Log / V-Gamut with a CST. Not an in-camera LUT.
- **Required input / profile:** Panasonic V-Log / V-Gamut via Resolve Color Space Transform (not ACES-compatible). DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.
- **Strength / blend:** 100% for the PowerGrade; adjust the node tree output trim to taste. **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; balance exposure in the PowerGrade as shown in the manual.
- **Note:** Paid checkout (US$119.99; US$129.99 with in-camera LUTs); files not downloaded here. Requires Resolve 17.2+ (YRGB or RCM, not ACES-compatible); film grain needs Resolve Studio. PowerGrade grading only; in-camera LUTs are an optional extra.

#### 188. Tom Bolles CinePrint35 PowerGrades

**Category:** Lightroom Presets & Grades · **Type:** Grade · **Cost:** Paid (US$59) · **Required base profile:** `Panasonic V-Log cameras (Resolve PowerGrade)`  
**Format:** Resolve PowerGrade + monitoring LUTs + PDF guide  
**Source:** [Tom Bolles](https://www.tombolles.net/cineprint35/p/powergrade) · **Download / source:** https://shop.tombolles.net/buy?link=pAHad
**Creator:** Tom Bolles · [Instagram](https://instagram.com/tom_bolles) · [Website](https://www.tombolles.net/)

**1. Look & aesthetic.** CinePrint35 from Tom Bolles: a Resolve PowerGrade film emulation built around Kodak 500T, 250D and 160T stills stocks, with monitoring LUTs and a PDF guide. It lists Panasonic V-Log cameras among supported inputs.

**2. Expected input profile:** `Panasonic V-Log cameras (Resolve PowerGrade)`. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.

**Visual preview / reference:** [Open preview or reference page](https://www.tombolles.net/cineprint35/p/powergrade).

**3. How to use in the Lumix S5 II.**
- **Use:** Post only: DaVinci Resolve PowerGrade with the supplied monitoring LUTs. Not an in-camera LUT.
- **Required input / profile:** Panasonic V-Log cameras (Resolve PowerGrade). DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.
- **Strength / blend:** 100% for the PowerGrade; trim in Resolve to taste. **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; balance in the PowerGrade following the PDF guide.
- **Note:** Paid checkout (US$59; buy button goes to shop.tombolles.net); files not downloaded here. PowerGrade + monitoring LUTs, not an in-camera LUT; licence and refund terms were not found on the pages checked.

#### 189. HueCraft DCTL Film System PowerGrade

**Category:** Lightroom Presets & Grades · **Type:** Grade · **Cost:** Paid (US$99) · **Required base profile:** `V-Log (select the 'Panasonic | V-Log' camera version at purchase)`  
**Format:** Resolve PowerGrade node tree + DCTLs (Resolve Studio 18+; macOS/Windows)  
**Source:** [HueCraft](https://huecraft.io/products/huecraft-dctl-film-system-powergrade) · **Download / source:** https://huecraft.io/products/huecraft-dctl-film-system-powergrade
**Creator:** HueCraft · [YouTube](https://www.youtube.com/@huecraftcolor) · [Instagram](https://www.instagram.com/huecraft.io/) · [Website](https://huecraft.io/)

**1. Look & aesthetic.** HueCraft DCTL Film System: a Resolve Studio PowerGrade node tree driven by HueCraft's KodakKing and HueSculptor DCTLs for film colour, halation, diffusion, grain and vignette. Sold in camera-specific versions, including a Panasonic V-Log version.

**2. Expected input profile:** `V-Log (select the 'Panasonic | V-Log' camera version at purchase)`. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.

**Visual preview / reference:** [Open preview or reference page](https://huecraft.io/products/huecraft-dctl-film-system-powergrade).

**3. How to use in the Lumix S5 II.**
- **Use:** Post only: DaVinci Resolve Studio 18+ (macOS/Windows); choose the Panasonic | V-Log camera version at purchase. Not an in-camera LUT.
- **Required input / profile:** V-Log (select the 'Panasonic | V-Log' camera version at purchase). DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.
- **Strength / blend:** 100% for the node tree; tune each effect node to taste. **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709; balance exposure before the film node tree.
- **Note:** Paid checkout (US$99); files not downloaded here. Requires DaVinci Resolve Studio 18 or newer (DCTL support) on macOS/Windows. One camera version per purchase; check the licence on the product page.

#### 190. Filmy PowerGrade + LUTs

**Category:** Lightroom Presets & Grades · **Type:** Grade · **Cost:** Paid (US$79) · **Required base profile:** `Panasonic V-Log / V-Gamut`  
**Format:** .drx PowerGrade + .cube looks + monitoring LUTs + .dpx still (Resolve 19 Studio+)  
**Source:** [Filmy (Red Dog Films)](https://filmycolor.com/products/filmy-powergrade) · **Download / source:** https://filmycolor.com/products/filmy-powergrade
**Creator:** Filmy (Red Dog Films) · [Instagram](https://www.instagram.com/filmy.color/) · [Website](https://filmycolor.com/)

**1. Look & aesthetic.** Filmy's Resolve PowerGrade and LUT pack from Red Dog Films: a film-emulation node tree with .cube looks and monitoring LUTs, built for Panasonic V-Log / V-Gamut among other cameras, with a .dpx reference still.

**2. Expected input profile:** `Panasonic V-Log / V-Gamut`. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.

**Visual preview / reference:** [Open preview or reference page](https://filmycolor.com/products/filmy-powergrade).

**3. How to use in the Lumix S5 II.**
- **Use:** Post only: DaVinci Resolve 19 Studio or newer; apply the .drx PowerGrade or the .cube looks. Not an in-camera LUT.
- **Required input / profile:** Panasonic V-Log / V-Gamut. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.
- **Strength / blend:** 100% for the PowerGrade; adjust opacity to taste. **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709.
- **Note:** Paid checkout (US$79); files not downloaded here. Requires DaVinci Resolve 19 Studio or newer (the free Resolve version is not supported). Lists Panasonic V-Log / V-Gamut among supported inputs.

#### 191. GRAINLAB35 PowerGrade for Lumix V-Log

**Category:** Lightroom Presets & Grades · **Type:** Grade · **Cost:** Paid (€59) · **Required base profile:** `V-Log (Panasonic Lumix)`  
**Format:** Resolve PowerGrade + 10 LUTs + 3 film tones (per the seller)  
**Source:** [GRAINLAB35](https://payhip.com/b/78hQg) · **Download / source:** https://payhip.com/b/78hQg
**Creator:** GRAINLAB35 · [Website](https://grainlab35.com/)

**1. Look & aesthetic.** GRAINLAB35 PowerGrade for Lumix V-Log: a Resolve film-look package with one PowerGrade, 10 LUTs and 3 film tones, designed specifically for Lumix V-Log footage.

**2. Expected input profile:** `V-Log (Panasonic Lumix)`. DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.

**Visual preview / reference:** [Open preview or reference page](https://grainlab35.com/).

**3. How to use in the Lumix S5 II.**
- **Use:** Post only: DaVinci Resolve PowerGrade + supplied LUTs on V-Log; not an in-camera LUT.
- **Required input / profile:** V-Log (Panasonic Lumix). DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does nothing in-camera. Check the Resolve version and Studio requirement on the card.
- **Strength / blend:** 100% for the PowerGrade; blend LUTs to taste. **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709.
- **Note:** Paid Payhip checkout (€59); files not downloaded here. Single-user commercial licence, no redistribution or resale. A smaller seller: no named colourist, YouTube or Instagram was verified; site is grainlab35.com.

### In-Camera S5II Recipes (20 entries)

#### 81. Nairobi Chrome

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Classic Chrome for Nairobi: cool clean shadows, restrained lawn greens and slightly muted warm skin. Built for overcast street and neutral daylight in the city.

**2. Expected input profile:** `L.ClassicNeo`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.ClassicNeo |
| Contrast (−5…+5) | +2 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | -2 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | +1 |
| Filter Effect | — |
| Grain Effect | Low |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | B1 (slightly cool) |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 82. Kibera Classic Neg

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Punchy nostalgic street colour: magenta-red highlights, dense shadow separation and warm brown mids. Made for rusty metal, painted walls and strong afternoon light.

**2. Expected input profile:** `L.ClassicNeo`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.ClassicNeo |
| Contrast (−5…+5) | +3 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | -1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | -1 |
| Filter Effect | — |
| Grain Effect | Standard |
| Color Noise | On |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A2 M1 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 83. Watamu Portra

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Natural`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Soft coastal portrait negative: creamy warm skin, open shadows and gentle contrast with muted greens. Built for beach light, white walls and relaxed portraits.

**2. Expected input profile:** `Natural`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Natural |
| Contrast (−5…+5) | -1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | -1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 M1 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Natural base has no Grain Effect on the S5 II. For visible grain, push this look through My Photo Style + Real Time LUT or add grain in Kioo/Nuru/post. Original recipe; preview is the Photo Style reference.

#### 84. Maasai Gold

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Standard`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Nostalgic golden-hour warmth: amber highlights, golden skin and punchy reds and yellows. Built for late sun, dust and savannah colour.

**2. Expected input profile:** `Standard`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Standard |
| Contrast (−5…+5) | +1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | +1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | -1 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5900K |
| WB Shift (A/B, G/M) | A2 G0 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Standard base has no Grain Effect on the S5 II (add grain in post or via My Photo Style + LUT). Original recipe; preview is the Photo Style reference.

#### 85. Kilifi Faded

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Sun-bleached matte colour: lifted blacks, warm milky highlights and muted teal-green shadows. For washed-out seaside noon, old paint and lazy holiday frames.

**2. Expected input profile:** `L.ClassicNeo`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.ClassicNeo |
| Contrast (−5…+5) | -2 |
| Highlight (−5…+5) | -3 |
| Shadow (−5…+5) | +3 |
| Saturation (−5…+5) | -2 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | +1 |
| Filter Effect | — |
| Grain Effect | Low |
| Color Noise | On |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 6000K |
| WB Shift (A/B, G/M) | A1 M1 |
| Exposure Compensation | +2/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +2/3 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 86. Lamu Eterna

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Cinelike D2`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Quiet cinema colour for old stone streets: low contrast, muted greens, cool green-grey shadows and soft skin. Good for flat light, doorways and slow travel footage.

**2. Expected input profile:** `Cinelike D2`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Cinelike D2 |
| Contrast (−5…+5) | -2 |
| Highlight (−5…+5) | -3 |
| Shadow (−5…+5) | +2 |
| Saturation (−5…+5) | -2 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | +1 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | G1 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Cinelike D2 has no Grain Effect on the S5 II. Use My Photo Style + LUT or add grain in post. Original recipe; preview is the Photo Style reference.

#### 87. Karura Forest

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Landscape`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Deep natural greens, cooler shadow foliage and clean skin. A landscape-leaning recipe for canopy paths, ferns and dappled forest light.

**2. Expected input profile:** `Landscape`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Landscape |
| Contrast (−5…+5) | +1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | +1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | -2 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | G1 |
| Exposure Compensation | 0 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: 0 EV
- **Note:** Landscape base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.

#### 88. Hell's Gate Velvia

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Vivid`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Slide-film punch: saturated red rock, deep green vegetation, strong blue sky and crisp contrast. Built for bold landscapes in clean daylight.

**2. Expected input profile:** `Vivid`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Vivid |
| Contrast (−5…+5) | +2 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | +2 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | -1 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | B1 (slightly cool) |
| Exposure Compensation | -1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: -1/3 EV
- **Note:** Vivid base has no Grain Effect on the S5 II. Slight negative exposure protects saturated reds. Original recipe; preview is the Photo Style reference.

#### 89. Diani Astia

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Portrait`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Soft flattering portrait colour: gentle contrast, warm creamy skin and restrained but rich tones. Built for harsh beach light, white sand and people.

**2. Expected input profile:** `Portrait`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Portrait |
| Contrast (−5…+5) | -1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | -1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | +1 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -1 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 M1 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Portrait base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.

#### 90. Amboseli Reala

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Standard`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Accurate clean colour with gentle contrast and neutral skin. A low-risk everyday recipe for bright plains, mixed light and documentary travel.

**2. Expected input profile:** `Standard`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Standard |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | 0 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 G0 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Standard base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.

#### 91. Nanyuki Nostalgic

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Amber highlights, cyan-green shadows and faded contrast with stronger grain. Warm nostalgic street and highland town scenes.

**2. Expected input profile:** `L.ClassicNeo`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.ClassicNeo |
| Contrast (−5…+5) | +1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +2 |
| Saturation (−5…+5) | -2 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | +2 |
| Filter Effect | — |
| Grain Effect | Standard |
| Color Noise | On |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 6000K |
| WB Shift (A/B, G/M) | A2 G1 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 92. Mombasa Mono HP5

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Classic reportage black and white: slightly lifted blacks, open mids and visible grain. Built for hard street light, markets and candid portraits.

**2. Expected input profile:** `L.Monochrome`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.Monochrome |
| Contrast (−5…+5) | +1 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | +2 |
| Saturation (−5…+5) | N/A |
| Color Tone (mono only) | 0 |
| Hue (−5…+5) | N/A |
| Filter Effect | Yellow |
| Grain Effect | High |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | N/A (B&W) |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 93. Nairobi Noir Tri-X

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome D`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Gritty high-contrast black and white: deep blacks, hard highlights and heavy grain. Neon spill, wet asphalt and after-dark street portraits.

**2. Expected input profile:** `L.Monochrome D`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.Monochrome D |
| Contrast (−5…+5) | +2 |
| Highlight (−5…+5) | 0 |
| Shadow (−5…+5) | -1 |
| Saturation (−5…+5) | N/A |
| Color Tone (mono only) | 0 |
| Hue (−5…+5) | N/A |
| Filter Effect | Red |
| Grain Effect | High |
| Color Noise | Off |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | N/A (B&W) |
| Exposure Compensation | 0 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: 0 EV
- **Note:** Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style reference, not a sample of this exact recipe.

#### 94. Leica Lamu

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Leica Monochrome (fw 3.1+)`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Rounded Leica-style monochrome: gentle highlight roll-off, open shadows and rich midtone separation with low grain. Architecture, old town and quiet portraits.

**2. Expected input profile:** `Leica Monochrome (fw 3.1+)`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Leica Monochrome (fw 3.1+) |
| Contrast (−5…+5) | +1 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +2 |
| Saturation (−5…+5) | N/A |
| Color Tone (mono only) | 0 |
| Hue (−5…+5) | N/A |
| Filter Effect | Off |
| Grain Effect | Low |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -1 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | N/A (B&W) |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Leica Monochrome Photo Style requires S5 II firmware 3.1 or newer (released Oct 2024). Original recipe; preview is the Photo Style reference.

#### 95. Soft Skin S

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome S`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Creamy low-contrast monochrome made for people: bright open skin, gentle shadows and very smooth texture. Window light, beauty and relaxed portraits.

**2. Expected input profile:** `L.Monochrome S`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | L.Monochrome S |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +2 |
| Saturation (−5…+5) | N/A |
| Color Tone (mono only) | +1 |
| Hue (−5…+5) | N/A |
| Filter Effect | Green |
| Grain Effect | Low |
| Color Noise | Off |
| Sharpness (−5…+5) | -3 |
| Noise Reduction (−5…+5) | 0 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | N/A (B&W) |
| Exposure Compensation | +2/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +2/3 EV
- **Note:** L.Monochrome S softens facial lines by design; use a Green filter only if lips should stay natural. Original recipe; preview is the Photo Style reference.

#### 96. Teal & Orange D2

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Cinelike D2`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below
**Creator:** Original S5 II recipe (mirrored in Kioo) (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Restrained teal-orange using Panasonic's Cinelike D2 base: cool shadows, warm skin and smooth highlight roll-off without an extra LUT. Interviews, travel and hybrid video.

**2. Expected input profile:** `Cinelike D2`. Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not a V-Log transform, so do not mix it with V-Log View Assist.

**Visual preview / reference:** [Open preview or reference page](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | Cinelike D2 |
| Contrast (−5…+5) | +2 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | +1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | -1 |
| Filter Effect | — |
| Grain Effect | Off (N/A on this base) |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 G0 |
| Exposure Compensation | +1/3 EV |

**3. How to use in the Lumix S5 II.**
- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).
- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).
- Baked-in use: Photo Style menu / My Photo Style (bake to JPEG or video). LUT opacity: N/A (Photo Style); mirrored as a Kioo LabLook for post preview.
- Exposure: +1/3 EV
- **Note:** Cinelike D2 has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.

#### 97. Vintage Sengo

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_A/sengo_33.cube
**Creator:** LUMIX Color Lab (Changyun mirror) + S5II menus (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Warm vintage film fade with soft greens and gentle contrast, built as a V-Log LUT plus My Photo Style blend. Travel, markets and nostalgic portraits.

**2. Expected input profile:** `V-Log + LUT`. Works in-camera only as My Photo Style on a V-Log base with the LUT in the Real Time LUT slot. On Rec.709, Cinelike or Standard it crushes blacks and clips colour; on V-Log in post, load the .cube on the V-Log node. Kioo's LabLook mirrors the look parametrically, with simulated grain.

**Visual preview / reference:** [Open preview or reference page](https://lumix-base.jpn.panasonic.com/color-lab).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | My Photo Style 1–10 · V-Log + LUT |
| Real Time LUT | sengo_33.cube · opacity 80% |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | -1 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Low |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 M1 |
| Exposure Compensation | +0.7 EV |

**3. How to use in the Lumix S5 II.**
- Load the 33-point `.cube` once into **LUT Library** (SD card → **Custom → Image Quality → LUT Library**, or wireless via **LUMIX Lab**). Select **My Photo Style 1–10**, base **V-Log**, choose the LUT, set opacity and grain, then save.
- Or keep it in **Real Time LUT** with **V-Log** as the base Photo Style; grain/opacity in the LUT slot require firmware **3.1 or newer**.
- LUT opacity: 80%; mode: My Photo Style 1–10: V-Log base + LUT, grain and opacity (fw 3.1+).
- Exposure: Expose for the LUT preview (skin ≈ 60–65 IRE); unscaled V-Log needs +0.7 to +1.0 EV.
- File: `https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_A/sengo_33.cube` (33-point; convert 65-point files in DaVinci Resolve if you substitute another LUT).
- **Note:** File lives in the LUMIX BASE TOKYO Color Lab mirror as 33-point .cube; load it in LUMIX Lab/SD to reuse, or push from Nuru. Grain, opacity and dual-LUT My Photo Style need firmware 3.1 or newer. Preview link is the official Color Lab gallery (reference, not this recipe's sample).

#### 98. Blockbuster Night

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Dramatic_BlockBuster_33.cube
**Creator:** LUMIX Color Lab (Changyun mirror) + S5II menus (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** High-contrast teal-and-amber blockbuster grade for night exteriors and neon: deep cool shadows, warm practical lights. Uses the Color Lab Dramatic BlockBuster LUT at 85%.

**2. Expected input profile:** `V-Log + LUT`. Works in-camera only as My Photo Style on a V-Log base with the LUT in the Real Time LUT slot. On Rec.709, Cinelike or Standard it crushes blacks and clips colour; on V-Log in post, load the .cube on the V-Log node. Kioo's LabLook mirrors the look parametrically, with simulated grain.

**Visual preview / reference:** [Open preview or reference page](https://lumix-base.jpn.panasonic.com/color-lab).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | My Photo Style 1–10 · V-Log + LUT |
| Real Time LUT | Dramatic_BlockBuster_33.cube · opacity 85% |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | 0 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | 0 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Standard |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A1 |
| Exposure Compensation | +0.7 EV |

**3. How to use in the Lumix S5 II.**
- Load the 33-point `.cube` once into **LUT Library** (SD card → **Custom → Image Quality → LUT Library**, or wireless via **LUMIX Lab**). Select **My Photo Style 1–10**, base **V-Log**, choose the LUT, set opacity and grain, then save.
- Or keep it in **Real Time LUT** with **V-Log** as the base Photo Style; grain/opacity in the LUT slot require firmware **3.1 or newer**.
- LUT opacity: 85%; mode: My Photo Style 1–10: V-Log base + LUT, grain and opacity (fw 3.1+).
- Exposure: Expose for the LUT preview (skin ≈ 60–65 IRE); unscaled V-Log needs +0.7 to +1.0 EV.
- File: `https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Dramatic_BlockBuster_33.cube` (33-point; convert 65-point files in DaVinci Resolve if you substitute another LUT).
- **Note:** File lives in the LUMIX BASE TOKYO Color Lab mirror as 33-point .cube; load it in LUMIX Lab/SD to reuse, or push from Nuru. Grain, opacity and dual-LUT My Photo Style need firmware 3.1 or newer. Preview link is the official Color Lab gallery (reference, not this recipe's sample).

#### 99. Majestic Noir

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Majestic_Noir_33.cube
**Creator:** LUMIX Color Lab (Changyun mirror) + S5II menus (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Moody night-noir teal and blue with rich blacks and warm skin accents. Uses the Color Lab Majestic Noir LUT at 90% with Standard grain.

**2. Expected input profile:** `V-Log + LUT`. Works in-camera only as My Photo Style on a V-Log base with the LUT in the Real Time LUT slot. On Rec.709, Cinelike or Standard it crushes blacks and clips colour; on V-Log in post, load the .cube on the V-Log node. Kioo's LabLook mirrors the look parametrically, with simulated grain.

**Visual preview / reference:** [Open preview or reference page](https://lumix-base.jpn.panasonic.com/color-lab).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | My Photo Style 1–10 · V-Log + LUT |
| Real Time LUT | Majestic_Noir_33.cube · opacity 90% |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | -1 |
| Shadow (−5…+5) | 0 |
| Saturation (−5…+5) | 0 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Standard |
| Color Noise | On |
| Sharpness (−5…+5) | -1 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | B1 |
| Exposure Compensation | +0.7 EV |

**3. How to use in the Lumix S5 II.**
- Load the 33-point `.cube` once into **LUT Library** (SD card → **Custom → Image Quality → LUT Library**, or wireless via **LUMIX Lab**). Select **My Photo Style 1–10**, base **V-Log**, choose the LUT, set opacity and grain, then save.
- Or keep it in **Real Time LUT** with **V-Log** as the base Photo Style; grain/opacity in the LUT slot require firmware **3.1 or newer**.
- LUT opacity: 90%; mode: My Photo Style 1–10: V-Log base + LUT, grain and opacity (fw 3.1+).
- Exposure: Expose for the LUT preview (skin ≈ 60–65 IRE); unscaled V-Log needs +0.7 to +1.0 EV.
- File: `https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Majestic_Noir_33.cube` (33-point; convert 65-point files in DaVinci Resolve if you substitute another LUT).
- **Note:** File lives in the LUMIX BASE TOKYO Color Lab mirror as 33-point .cube; load it in LUMIX Lab/SD to reuse, or push from Nuru. Grain, opacity and dual-LUT My Photo Style need firmware 3.1 or newer. Preview link is the official Color Lab gallery (reference, not this recipe's sample).

#### 100. Romantic Memory

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Romantic_Memory_33.cube
**Creator:** LUMIX Color Lab (Changyun mirror) + S5II menus (no personal YouTube/Instagram/website verified)

**1. Look & aesthetic.** Soft dreamy pastel warmth with glowing highlights and gentle skin. Uses the Color Lab Romantic Memory LUT at 75% with Low grain for portraits and golden hour.

**2. Expected input profile:** `V-Log + LUT`. Works in-camera only as My Photo Style on a V-Log base with the LUT in the Real Time LUT slot. On Rec.709, Cinelike or Standard it crushes blacks and clips colour; on V-Log in post, load the .cube on the V-Log node. Kioo's LabLook mirrors the look parametrically, with simulated grain.

**Visual preview / reference:** [Open preview or reference page](https://lumix-base.jpn.panasonic.com/color-lab).

**Recipe parameters (Lumix S5 II):**

| Parameter | Setting |
| --- | --- |
| Base Photo Style | My Photo Style 1–10 · V-Log + LUT |
| Real Time LUT | Romantic_Memory_33.cube · opacity 75% |
| Contrast (−5…+5) | 0 |
| Highlight (−5…+5) | -2 |
| Shadow (−5…+5) | +1 |
| Saturation (−5…+5) | 0 |
| Color Tone (mono only) | N/A |
| Hue (−5…+5) | 0 |
| Filter Effect | — |
| Grain Effect | Low |
| Color Noise | Off |
| Sharpness (−5…+5) | -2 |
| Noise Reduction (−5…+5) | -2 |
| White Balance | Daylight 5600K |
| WB Shift (A/B, G/M) | A2 M1 |
| Exposure Compensation | +0.7 EV |

**3. How to use in the Lumix S5 II.**
- Load the 33-point `.cube` once into **LUT Library** (SD card → **Custom → Image Quality → LUT Library**, or wireless via **LUMIX Lab**). Select **My Photo Style 1–10**, base **V-Log**, choose the LUT, set opacity and grain, then save.
- Or keep it in **Real Time LUT** with **V-Log** as the base Photo Style; grain/opacity in the LUT slot require firmware **3.1 or newer**.
- LUT opacity: 75%; mode: My Photo Style 1–10: V-Log base + LUT, grain and opacity (fw 3.1+).
- Exposure: Expose for the LUT preview (skin ≈ 60–65 IRE); unscaled V-Log needs +0.7 to +1.0 EV.
- File: `https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Romantic_Memory_33.cube` (33-point; convert 65-point files in DaVinci Resolve if you substitute another LUT).
- **Note:** File lives in the LUMIX BASE TOKYO Color Lab mirror as 33-point .cube; load it in LUMIX Lab/SD to reuse, or push from Nuru. Grain, opacity and dual-LUT My Photo Style need firmware 3.1 or newer. Preview link is the official Color Lab gallery (reference, not this recipe's sample).

