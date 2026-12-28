# Nuru + Kioo — Panasonic Lumix S5 II LUT & Recipe Collection (v1, 100 entries)

Compiled 2026-12-28 for the Panasonic Lumix S5 II / S5 IIX. Every entry is a named, verified source or an original recipe; paid, login/checkout and client-generated downloads are marked.

## S5 II technical notes

- LUT Library accepts `.cube` (2–33 grid points) and `.vlt` (VARICAM 3D LUT format). Put files in the SD root with FAT32 names ≤ 8 characters (excluding extension) → **MENU → Custom → Image Quality → LUT Library**. LUMIX Lab app can transfer LUTs wirelessly.
- Firmware **3.1+** (Oct 2024): up to **39** LUT slots (older docs: 10), LUT opacity **10–100%**, dual LUT (LUT2(LUT1(image))), grain in Real Time LUT, Fn assignment, and Leica Monochrome Photo Style.
- **65-point `.cube` files are post-only on the S5 II** and must be converted to 33-point in DaVinci Resolve before loading (Bransford's ZIP ships both 33-point and 65-point files).
- For **V-Log**, expose +0.7 to +1.0 EV hotter than Rec.709 using waveforms (V-Log grey card ≈ 42 IRE; skin ≈ 60–65 IRE after the LUT). V-Log View Assist is monitoring only; Real Time LUT bakes.
- Photo Style sliders are **−5…+5**. **Color Noise** and **Grain Effect** availability depends on the Photo Style; Color Noise is unavailable for video recording. **Color Tone** is monochrome-only; colour styles use Saturation + Hue.
- A LUT's base Photo Style is read from its `#LUMIXPHOTOSTYLE` header tag; without a tag the S5 II assumes V-Log. Dual LUT needs firmware 3.1+ and LUT1 supplies the base.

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

## Detailed cards

### 1. Panasonic VLog to V709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `VLog_to_V709_forV35_ver100.cube` · **Format:** .cube 33-point + .vlt  
**Source:** [Panasonic](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html) · **Download / source:** https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip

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

### 2. Panasonic VLog RAW → V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `RAW (ProRes RAW)`  
**File(s):** `VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html) · **Download / source:** https://av.jpn.support.panasonic.com/support/share2/eww/com/dsc/lut/VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube

**1. Look & aesthetic.** Maps ProRes RAW (Ninja V / S1H-generation workflow) into V-Log/V-Gamut so V-Log LUTs and grades behave normally. Use it as the first node of a RAW finish.

**2. Expected input profile:** `RAW (ProRes RAW)`. Only for ProRes RAW (Ninja V). It is not an in-camera LUT. Run RAW → V-Log first, then apply V-Log LUTs or grade. On Rec.709 or V-Log input it shifts colour and contrast the wrong way.

**Visual preview / reference:** [Open preview or reference page](https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html).

**3. How to use in the Lumix S5 II.**
- **Post only:** do not load this file into the S5 II LUT Library. Apply it first in Nuru, DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.
- **Exposure / input:** Expose ProRes RAW on the Ninja V with waveform/false colour; no in-camera exposure shift.
- **Note:** For ProRes RAW files, not for internal V-Log footage. S5 II internal RAW output is not offered on the base S5 II.

### 3. VARICAM Nicest 709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Nicest 709 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip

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

### 4. VARICAM LoCon Neutral

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `LoCon Neu 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip

**1. Look & aesthetic.** Low-contrast neutral Rec.709 base that keeps highlight and shadow detail. Built for stacking a creative LUT or doing a quick grade in high-contrast scenes.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% as a base; 60–85% if stacked under another LUT. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 5. V-Log to Rec.709 (EditClips)

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `vlog-to-rec709.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/vlog-to-rec709.cube

**1. Look & aesthetic.** Clean 33-point V-Log to Rec.709 conversion with neutral white balance and a gentle toe and shoulder. A simple alternative to the Panasonic reference transform.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=vlog-to-rec709).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 6. Flat Log to Rec.709 (Universal)

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `Log / Flat`  
**File(s):** `log-to-rec709-universal.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/log-to-rec709-universal.cube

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

### 7. CINECOLOR Panasonic V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Panasonic .cube (full-frame) from the free pack` · **Format:** .cube (grid not stated on page; 33-point likely)  
**Source:** [CINECOLOR](https://cinecolor.io/products/lumix-v-log) · **Download / source:** https://cinecolor.io/products/lumix-v-log

**1. Look & aesthetic.** CINECOLOR's free full-frame Lumix V-Log conversion with natural contrast and a slightly filmic palette. Use the 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://cinecolor.io/products/lumix-v-log).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** $0 checkout/email required. Product page lists S1/S1H/S5, not S5 II by name, and does not state the grid size. The free pack has two .cube files; check LUT_3D_SIZE and convert a 65-point cube to 33-point in Resolve before loading on S5 II.

### 8. Bransford Media V-Log → Rec.709

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `BMVlogVgamutto709.cube` · **Format:** .cube 33-point (65-point in zip)  
**Source:** [Bransford Media](https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii) · **Download / source:** https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii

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

### 9. V-Log Alchemy S5II Standard → V-Log

**Category:** Official & Technical · **Type:** LUT · **Cost:** Free · **Required base profile:** `Standard (adapter)`  
**File(s):** `S5IIS2V.cube` · **Format:** .cube 33-point (#LUMIXPHOTOSTYLE STD)  
**Source:** [V-Log Alchemy](https://github.com/shenmintao/V-Log-Alchemy) · **Download / source:** https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Panasonic-Standard/Conversion/S5IIS2V.cube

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

### 10. Like709 (Photo Style)

**Category:** Official & Technical · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Like709`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** Built in: MENU → Photo Style → Like709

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

### 11. Portra 400

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Portra 400.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Warm, soft skin tones with gentle contrast, creamy highlights and restrained greens and blues. A dependable portrait and everyday colour negative look.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 12. Kodak Gold 200

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Kodak Gold 200.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Golden highlights, amber midtones and punchy reds and yellows. Nostalgic summer daylight and family snapshots.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 13. Ektar 100

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Ektar 100.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Vivid saturated colour, fine contrast and strong blues and reds. Crisp landscapes, travel and bright daylight.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 14. CineStill 800T

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `CineStill 800T.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Tungsten-balanced cool cyan shadows with warm red bloom and neon-friendly colour. Night streets, tungsten interiors and neon portraits.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 15. Classic Chrome

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Chrome.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Restrained saturation, cool shadows and muted foliage with documentary calm. Street, reportage and overcast days.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 16. Classic Chrome Warm

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Chrome Warm.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** The Classic Chrome palette with amber midtones and friendlier skin. Street and documentary in late-day light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 17. Classic Neg

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Classic Neg.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** High contrast, magenta-red highlights and deep shadows. Nostalgic street and urban colour with strong mood.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 18. Provia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Provia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Balanced vivid standard slide film: clean contrast, accurate skin and dependable colour in mixed light. General-purpose daylight.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 19. Astia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Astia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Soft contrast, flattering skin and muted-but-rich colour. Portraits, weddings and harsh midday light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 20. Velvia

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Velvia.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Punchy saturation, deep greens and blues and strong contrast. Landscapes, sunsets and foliage.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 21. Pro Neg Std

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Pro Neg Std.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Low-contrast muted negative with soft skin and open shadows. Portraits and flat overcast light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 22. Pro Neg Hi

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Pro Neg Hi.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Higher-contrast portrait negative with crisp skin and warm neutrals. Editorial portraits and contrasty light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 23. Nostalgic Neg

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Nostalgic Neg.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Amber highlights, cyan-green shadows and high saturation. Retro street, travel and sunset colour.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 24. Reala Ace

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Reala Ace.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Neutral, accurate colour with gentle contrast. Clean commercial, wedding and product work.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 25. Eterna

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `Like709 / Rec.709`  
**File(s):** `Eterna.cube (inside PhotosByZack 20-LUT pack)` · **Format:** .cube 33-point  
**Source:** [PhotosByZack](https://www.photosbyzack.com/luts) · **Download / source:** https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing

**1. Look & aesthetic.** Low-contrast muted cinema colour with soft highlights and desaturated greens. Narrative film, interviews and flat light.

**2. Expected input profile:** `Like709 / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://www.photosbyzack.com/luts).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Like709 (baked) or post with a 709 base. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.

### 26. Everyday 400

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `Everyday400.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/everyday-400.html) · **Download / source:** https://lumiluts.com/everyday-400.html

**1. Look & aesthetic.** Portra 400-style everyday negative: soft contrast, warm skin and gentle greens. Paid single LUT or part of the $39 bundle.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/everyday-400.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

### 27. Amber 200

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `Amber200.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/amber-200.html) · **Download / source:** https://lumiluts.com/amber-200.html

**1. Look & aesthetic.** Kodak Gold 200-style warmth: amber highlights, golden skin and nostalgic summer colour. A free warm version is offered on the LumiLUTs free page.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/amber-200.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

### 28. Vintage Summer

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `VintageSummer.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/vintage-summer.html) · **Download / source:** https://lumiluts.com/vintage-summer.html

**1. Look & aesthetic.** Sun-washed warm slides with cyan shadows and punchy reds. Beach, travel and golden-hour memories.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/vintage-summer.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

### 29. North Light

**Category:** Film Emulation · **Type:** LUT · **Cost:** Paid ($9) · **Required base profile:** `Standard / Rec.709`  
**File(s):** `NorthLight.cube (per LumiLUTs)` · **Format:** .cube 33-point  
**Source:** [LumiLUTs](https://lumiluts.com/north-light.html) · **Download / source:** https://lumiluts.com/north-light.html

**1. Look & aesthetic.** Cool Nordic negative: restrained saturation, soft contrast and pale skin. Overcast coast, winter and quiet street scenes.

**2. Expected input profile:** `Standard / Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://lumiluts.com/north-light.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT on Standard/Rec.709 (baked) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.
- **Note:** Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.

### 30. Kodak Vision3 50D (2383 print)

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sf-kodak-vision3-50d · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sf-kodak-vision3-50d/) · **Download / source:** https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog

**1. Look & aesthetic.** Daylight cinema negative printed on Kodak Vision 2383: fine grain, rich daylight colour and a contrasty print shoulder. Bright exteriors and travel.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sf-kodak-vision3-50d/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 31. Kodak Vision3 250D (2383 print)

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sf-kodak-vision3-250d · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sf-kodak-vision3-250d/) · **Download / source:** https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog

**1. Look & aesthetic.** Versatile daylight/tungsten hybrid cine stock: natural skin, gentle contrast and slightly warm highlights. Narrative and documentary.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sf-kodak-vision3-250d/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 32. Kodak Vision3 500T

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-vision3-500t · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-vision3-500t/) · **Download / source:** https://borngraded.com/luts/sl-vision3-500t/?version=vlog

**1. Look & aesthetic.** Tungsten cinema stock: cool teal shadows, deep blacks and warm practical highlights. Night exteriors and neon.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-vision3-500t/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 33. Fujifilm Eterna 500

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-eterna500 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-eterna500/) · **Download / source:** https://borngraded.com/luts/sl-eterna500/?version=vlog

**1. Look & aesthetic.** Fuji cinema negative: low contrast, muted greens and cyan-teal shadows. Soft light, drama and interviews.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-eterna500/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 34. Fujifilm Eterna Vivid 500

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-eterna500-vivid · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-eterna500-vivid/) · **Download / source:** https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog

**1. Look & aesthetic.** Eterna with stronger contrast and richer reds while keeping soft greens. Narrative scenes that need more bite.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-eterna500-vivid/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 35. Kodak Portra 800

**Category:** Film Emulation · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-portra800 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-portra800/) · **Download / source:** https://borngraded.com/luts/sl-portra800/?version=vlog

**1. Look & aesthetic.** High-speed portrait negative: warm skin, lifted shadows and soft grain. Low light, weddings and indoor portraits.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-portra800/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.

### 36. Anamorphic Night

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `anamorphic-night.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/anamorphic-night.cube

**1. Look & aesthetic.** Deep navy shadows, amber practicals and soft blue highlights. Night exteriors, neon and anamorphic-style widescreen mood.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=anamorphic-night).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 37. Cinematic Dark

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `cinematic-dark.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/cinematic-dark.cube

**1. Look & aesthetic.** Low-key contrast, crushed blacks and desaturated midtones. Thrillers, night interiors and moody music videos.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=cinematic-dark).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 38. Desert Epic

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `desert-epic.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/desert-epic.cube

**1. Look & aesthetic.** Warm ochre sand, burnt-orange highlights and cool teal skies with high contrast. Desert landscapes and epic wide shots.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=desert-epic).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 39. Noir Teal

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `noir-teal.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/noir-teal.cube

**1. Look & aesthetic.** Cool teal shadows, reduced saturation and hard contrast. Crime, noir and rain-soaked streets.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=noir-teal).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 40. Sci-Fi Cyan

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `scifi-cyan.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/scifi-cyan.cube

**1. Look & aesthetic.** Cyan-steel tint, cold highlights and clean contrast. Tech commercials, sci-fi interiors and clinical corridors.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=scifi-cyan).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 41. Steel Blockbuster

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `steel-blockbuster.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/steel-blockbuster.cube

**1. Look & aesthetic.** Cool steel midtones with orange highlights and high contrast. Action, trailers and large-scale drama.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=steel-blockbuster).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 42. Teal & Orange Punch

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `teal-orange-punch.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/teal-orange-punch.cube

**1. Look & aesthetic.** Strong complementary split tone with boosted contrast and warm skin. Commercials, travel and social edits that need instant punch.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange-punch).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 43. Teal & Orange

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `teal-orange.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/teal-orange.cube

**1. Look & aesthetic.** Balanced teal shadows and warm skin at moderate saturation. A reliable general cinematic look.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=teal-orange).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 44. Thriller Green

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `thriller-green.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/thriller-green.cube

**1. Look & aesthetic.** Green-yellow cast in shadows and mids. Tense thrillers, forest scenes and uneasy character moments.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=thriller-green).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 45. Bleach Bypass

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `bleach-bypass.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/bleach-bypass.cube

**1. Look & aesthetic.** Desaturated silver look with high contrast and hard edges. War, action, gritty urban stories and flashbacks.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=bleach-bypass).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 46. Cold Shadows

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `cold-shadows.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/cold-shadows.cube

**1. Look & aesthetic.** Cool blue shadows and neutral highlights. Winter, grief, isolation and moody exteriors.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=cold-shadows).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 47. Dark Academia

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `dark-academia.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/dark-academia.cube

**1. Look & aesthetic.** Warm brown shadows, muted greens and low brightness. Libraries, autumn interiors and vintage tailoring.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=dark-academia).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 48. Dark Moody

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `dark-moody.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/dark-moody.cube

**1. Look & aesthetic.** Heavy shadows, rich contrast and muted colour. Moody portraits, low-key still life and night scenes.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=dark-moody).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 49. Ember

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `ember.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/ember.cube

**1. Look & aesthetic.** Orange-red warmth in highlights and mids with deep shadows. Firelight, sunset drama and intense close-ups.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=ember).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 50. Midnight Blue

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `midnight-blue.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/midnight-blue.cube

**1. Look & aesthetic.** Deep blue cast, reduced saturation and dark mids. Twilight, city night and dream sequences.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=midnight-blue).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 51. Day for Night (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Day for Night.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/DAY_FOR_NIGHT_Jon_Simo.zip

**1. Look & aesthetic.** Turns daylight V-Log footage into a believable moonlit blue night: cool exposure, lifted blue shadows and controlled highlights. For shooting day-for-night safely on the S5 II.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 52. Gritty Cinema (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Gritty Cinema.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/GRITTY_CINEMA_Jon_Simo.zip

**1. Look & aesthetic.** Harder contrast, textured shadows and desaturated gritty colour. Urban drama, street stories and tense character pieces.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 53. Vintage Vibes (Jon Simo)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Vintage Vibes.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/VINTAGE_VIBES_Jon_Simo.zip

**1. Look & aesthetic.** Warm faded vintage palette with soft highlights and muted colour. Retro travel, period mood and casual lifestyle.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 54. Dark Floral (Devon Williams)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `Dark Floral.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Dark_Floral_Devon_Williams.zip

**1. Look & aesthetic.** Deep, dark botanical mood with muted greens and rich shadow colour. Low-key florals, still life and shadowed foliage.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.

### 55. Faded Summer (Caleb Hoover)

**Category:** Cinematic & Moody · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (after V-Log→709)`  
**File(s):** `Faded Summer.cube` · **Format:** .cube 33-point  
**Source:** [Panasonic Creator's LUTs](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html) · **Download / source:** https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/Faded_Summer_Caleb_Hoover.zip

**1. Look & aesthetic.** Washed warm highlights, lifted blacks and soft pastel colour. Sun-bleached travel, beach memories and dreamy summer footage.

**2. Expected input profile:** `Rec.709 (after V-Log→709)`. Apply only after a V-Log→Rec.709 conversion, or on Rec.709/Standard media. On V-Log directly it is too bright and thin; on Cinelike D2/V2 it works at 80–100% if white balance matches.

**Visual preview / reference:** [Open preview or reference page](https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT after V-Log→709 (Rec.709 base), or post after conversion. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100%. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure after conversion; protect highlights.
- **Two-stage for V-Log:** in post, apply V-Log→Rec.709 first, then this LUT; in-camera use Rec.709/Standard base for this LUT after converting, or leave it for post.
- **Note:** Creator's page says this LUT is designed to be applied to V-Log footage AFTER a V-Log→Rec.709 conversion LUT. Nuru's fetch script runs it as a normal Rec.709 creative LUT on a 709 base.

### 56. Golden Hour

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `golden-hour.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/golden-hour.cube

**1. Look & aesthetic.** Warm amber sunlight, glowing highlights and soft shadows. Portraits and landscapes at sunrise or sunset.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=golden-hour).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 57. Sunset Punch

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `sunset-punch.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/sunset-punch.cube

**1. Look & aesthetic.** Boosted magenta-orange sunsets with stronger contrast and saturation. Dramatic skies and travel posts.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=sunset-punch).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 58. Tropical

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `tropical.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/tropical.cube

**1. Look & aesthetic.** Lush saturated greens, turquoise water and bright airy midtones. Beaches, rainforest and resort content.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=tropical).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 59. Alpine

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `alpine.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/alpine.cube

**1. Look & aesthetic.** Crisp cool blues, clean whites and punchy contrast. Snow, mountains and clear high-altitude light.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=alpine).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 60. Lush Green

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `lush-green.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/lush-green.cube

**1. Look & aesthetic.** Deepened greens with natural skin and balanced contrast. Parks, gardens and jungle.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=lush-green).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 61. Desert Sand

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `desert-sand.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/desert-sand.cube

**1. Look & aesthetic.** Warm sand tones, soft contrast and muted blues. Dunes, canyons and dry heat.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=desert-sand).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 62. City Lights

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `city-lights.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/city-lights.cube

**1. Look & aesthetic.** Night-city contrast with warm highlights and deep blue shadows. Neon, traffic and street scenes after dark.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=city-lights).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 63. Autumn

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `autumn.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/autumn.cube

**1. Look & aesthetic.** Amber-orange foliage, warm midtones and rich browns. Fall forests, markets and knitwear portraits.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=autumn).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 64. Ocean Blue

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `ocean-blue.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/ocean-blue.cube

**1. Look & aesthetic.** Cool aqua and blue with clean contrast and bright whites. Coast, surf and poolside.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=ocean-blue).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 65. Nordic

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `nordic.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/nordic.cube

**1. Look & aesthetic.** Cool, desaturated and clean with soft contrast and pale skin. Overcast coast, minimal architecture and winter.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=nordic).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 66. Documentary

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `documentary.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/documentary.cube

**1. Look & aesthetic.** Natural restrained colour, gentle contrast and honest skin. Reportage, street and everyday life.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=documentary).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 67. Vivid Sky

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `vivid-sky.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/vivid-sky.cube

**1. Look & aesthetic.** Stronger blue and cyan skies with punchy landscape colour. Big skies, mountains and travel wides.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=vivid-sky).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 68. Clean Neutral

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `clean-neutral.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/clean-neutral.cube

**1. Look & aesthetic.** Neutral white balance, clean contrast and faithful colour. Commercial, product and interview setups.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=clean-neutral).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 69. Warm Lifestyle

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `warm-lifestyle.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/warm-lifestyle.cube

**1. Look & aesthetic.** Warm airy skin, soft contrast and inviting highlights. Interiors, cafés and lifestyle content.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=warm-lifestyle).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 70. Fresh Food

**Category:** Travel, Street & Everyday · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709`  
**File(s):** `fresh-food.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/fresh-food.cube

**1. Look & aesthetic.** Bright whites and boosted oranges and greens with appetising contrast. Food, markets and tabletop.

**2. Expected input profile:** `Rec.709`. Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log it looks washed-out and low contrast until a V-Log→709 conversion is added. On Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.

**Visual preview / reference:** [Open preview or reference page](https://editclips.online/tools/apply-lut-to-photo?lut=fresh-food).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** Real Time LUT (Rec.709/neutral base) or post. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 80–100% (start at 80%). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights.

### 71. Mono Contrast (Street B&W)

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-contrast.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-contrast.cube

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

### 72. Mono Noir

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-noir.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-noir.cube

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

### 73. Mono Film

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-film.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-film.cube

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

### 74. Mono Red Filter

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-red-filter.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-red-filter.cube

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

### 75. Mono Green Filter

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `mono-green-filter.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/mono-green-filter.cube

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

### 76. Selenium Tone

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `Rec.709 (or monochrome base)`  
**File(s):** `selenium-tone.cube` · **Format:** .cube 33-point  
**Source:** [EditClips](https://editclips.online/tools/lut-library) · **Download / source:** https://cdn.editclips.online/showcase/luts/selenium-tone.cube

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

### 77. VARICAM BandW HiCon

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `BandW HiCon 33 E-E.cube` · **Format:** .cube 33-point (E-E) + .vlt  
**Source:** [Panasonic VARICAM](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/) · **Download / source:** https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip

**1. Look & aesthetic.** Official VARICAM high-contrast black and white from V-Log: hard highlights, deep blacks and clean monochrome separation. Music videos, fashion and dramatic B&W.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** Official Panasonic VARICAM LUT; 33-point cube verified. For a flatter B&W start use BandW LoCon from the same zip.

### 78. Ilford HP5 Plus 400 (Fotufilm)

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `ff-hp5plus400 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/ff-hp5plus400/) · **Download / source:** https://borngraded.com/luts/ff-hp5plus400/?version=vlog

**1. Look & aesthetic.** Classic 400 ISO black and white: visible grain, forgiving midtones and natural contrast. Street, reportage and portraits.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/ff-hp5plus400/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

### 79. Kodak Tri-X 400

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-trix400 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-trix400/) · **Download / source:** https://borngraded.com/luts/sl-trix400/?version=vlog

**1. Look & aesthetic.** Gritty high-contrast black and white with deep blacks and strong grain character. Street, photojournalism and night flash.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-trix400/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

### 80. Kodak Double-X 5222

**Category:** Black & White · **Type:** LUT · **Cost:** Free · **Required base profile:** `V-Log`  
**File(s):** `sl-doublex5222 · V-Log .cube (generated on page)` · **Format:** .cube 33-point (V-Log version)  
**Source:** [Born Graded](https://borngraded.com/luts/sl-doublex5222/) · **Download / source:** https://borngraded.com/luts/sl-doublex5222/?version=vlog

**1. Look & aesthetic.** Classic cine black and white: contrasty, fine-grained and dramatic. Narrative film and stark portraiture.

**2. Expected input profile:** `V-Log`. On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, Cinelike or Standard it crushes blacks and clips colour because it double-applies a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View Assist off when a real-time LUT is baked.

**Visual preview / reference:** [Open preview or reference page](https://borngraded.com/luts/sl-doublex5222/?version=vlog).

**3. How to use in the Lumix S5 II.**
- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to 33-point (e.g. Resolve LUT export) first.
- **Mode:** V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base). Use **V-Log View Assist** for monitoring only; use **Real Time LUT** when you want the look baked into JPEG/video. Do not enable both at once.
- **LUT opacity:** 100% (80–90% if highlights clip). **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), opacity 10–100%, dual LUT and grain in Real Time LUT.
- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.
- **Exposure:** Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT.
- **Note:** V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.

### 81. Nairobi Chrome

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 82. Kibera Classic Neg

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 83. Watamu Portra

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Natural`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 84. Maasai Gold

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Standard`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 85. Kilifi Faded

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 86. Lamu Eterna

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Cinelike D2`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 87. Karura Forest

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Landscape`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 88. Hell's Gate Velvia

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Vivid`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 89. Diani Astia

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Portrait`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 90. Amboseli Reala

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Standard`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 91. Nanyuki Nostalgic

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.ClassicNeo`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 92. Mombasa Mono HP5

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 93. Nairobi Noir Tri-X

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome D`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 94. Leica Lamu

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Leica Monochrome (fw 3.1+)`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 95. Soft Skin S

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `L.Monochrome S`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 96. Teal & Orange D2

**Category:** In-Camera S5II Recipes · **Type:** Recipe · **Cost:** Free · **Required base profile:** `Cinelike D2`  
**Format:** In-camera Photo Style recipe  
**Source:** [Original S5 II recipe (mirrored in Kioo)](https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html) · **Download / source:** In-camera: MENU → Photo Style → set parameters below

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

### 97. Vintage Sengo

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_A/sengo_33.cube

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

### 98. Blockbuster Night

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Dramatic_BlockBuster_33.cube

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

### 99. Majestic Noir

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Majestic_Noir_33.cube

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

### 100. Romantic Memory

**Category:** In-Camera S5II Recipes · **Type:** Hybrid · **Cost:** Free · **Required base profile:** `V-Log + LUT`  
**Format:** In-camera Photo Style + 33-pt .cube  
**Source:** [LUMIX Color Lab (Changyun mirror) + S5II menus](https://lumix-base.jpn.panasonic.com/color-lab) · **Download / source:** https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts/lumix_color_lab_B/Romantic_Memory_33.cube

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

