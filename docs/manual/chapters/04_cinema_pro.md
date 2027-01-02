# 4 · Cinema Pro Tier

**Cinema Pro** is the finishing and review tier. It starts at Full preview and
turns on every tool: anamorphic desqueeze, scopes, wipes, Clean Feed on a second
display, detached utility windows, Kioo handoff, Local AI and the voiceover
recorder. It also keeps everything from [Creator](03_creator.md).

![Cinema Pro mode on the 3:2 open-gate workspace: real S5II clip with thirds guides, desqueeze presets, Clean Feed and Tools in the timeline toolbar, and the Cinema Pro warning in the Details bar](../images/04-cinema-pro-mode.jpg)

Switch to Cinema Pro in the top header, or with **Experience Mode → Cinema Pro**.

## What Cinema Pro adds

- **Full preview** by default (you can change it to 1/2 or 1/4).
- **Anamorphic desqueeze:** **Anam.** in the right rail, or press `D` for 1.6×
  (Sirui Venus). Presets cover 1.25×–2.00× quick factors and Sirui lenses up to
  2.25×; the slider covers 1.00×–3.00×. Desqueeze is live and baked into export.
- **Scopes:** Waveform, RGB Parade, Vectorscope (with a skin-tone I-line and
  reference box), **Histogram**, **EL Zone 3.0**, **Dual Zebras** and **Clipping
  Map**. Photo Studio adds a **Pre-LUT source** switch.
- **Wipes:** **A/B Split Line (Before / After)** compares raw on the left and graded on the right with a draggable centre line — drag the handle or scroll over the viewer to move the split, double-click to centre it, and scroll normally to zoom. **Reference Wipe** loads a Kioo or saved still and splits the viewer.
- **Clean Feed:** borderless full-screen 10-bit Metal output on Display 2. It
  follows the main viewer while you play, scrub and grade. If Display 2 is
  unplugged, Clean Feed closes and the picture returns to the main window.
- **Detachable Scopes / Media Pool windows:** in the **Color** inspector or
  **Tools** menu, choose **Detach Scopes Window** or **Detach Media Pool
  Window**. Close a utility window from its own Close button or the same menu
  item.
- **Kioo Session & LAN handoff:** **Kioo Ingest & LAN…** in the top of the Media
  Pool. Load a Kioo session, build a Circle rough cut, relink proxies to S5II
  originals, or receive a session over `_nuru._tcp`.
- **Local AI:** **Tools → Local AI…** for captions, the GGUF assistant and the
  command bus switch.
- **Voiceover recorder:** **Audio → Record VO (3-2-1)** records a 48 kHz mono WAV
  onto the Narration track at the playhead, with a peak/RMS meter, clip warning,
  headphone guard and 3-2-1 countdown.
- **Audio polish:** clip EQ, Voice Isolation, Auto-Duck, −14 LUFS export, live VU
  meters and Freeze Frame / Reverse Clip / Speed Ramp are available here too.

## Scopes quick guide

Open **Tools → Scopes** (or **Detach Scopes Window**). The panel shows the
current frame, paused or playing. Pick a mode from the scope selector:

| Scope | What it shows | Use it for |
| --- | --- | --- |
| **Waveform** | Luma / RGB trace per column | Exposure balance left to right, sky and skin levels |
| **RGB Parade** | Red, green and blue traces side by side | Channel balance and white balance |
| **Vectorscope** | Colour hue and saturation cloud with a **skin-tone I-line** and reference box | Skin-tone line-up, overall saturation |
| **Histogram** | 256-bin luma histogram | Overall exposure and clipping at a glance |
| **EL Zone 3.0** | 13 exposure zones from −6 to +6 stops around 18 % grey | Stop-based exposure judgement |
| **Dual Zebras** | Shadow (<5 %) and highlight (>95 %) coverage plus a cell map; legend below the canvas | Fast clipping check for both ends |
| **Clipping Map** | Per-cell clipped areas in blue (shadow) and red (highlight) | See exactly where detail is lost |

Scope data keeps 64×32 luma/RGB plates, 128×72 half-sampled vectors, a 256-bin
histogram, 13 EL zones, clipping cells and shadow/highlight coverage. In Photo
Studio, the **Pre-LUT source** switch reads the ungraded raw frame instead of the
post-grade/post-LUT frame.

## Start here

1. Click **Cinema Pro** in the top header. The right rail adds **Anam.**; the
   Media Pool adds **Kioo Ingest & LAN…**; the timeline toolbar adds **Clean
   Feed** and **Tools**.
2. For anamorphic footage, click **Anam.** and pick a lens preset, or press `D`
   to toggle 1.6×. Drag the factor slider for a custom stretch.
3. Select a clip, open **Tools** in the timeline toolbar, and turn on **Scopes**
   or **Before/After Wipe**. Load a reference still with **Reference Wipe →
   Load Reference Still…**.
4. Connect a second display for review. Click **Clean Feed** to open it on
   Display 2; click it again to close.
5. Record a voiceover from **Audio → Record VO (3-2-1)**. Keep headphones
   connected to hear monitoring; Nuru mutes the monitor when it does not detect
   headphones.
6. Open **Kioo Ingest & LAN…** to load a Kioo session or receive one over the
   local network. Use **Local AI…** in the right-rail gear menu for captions, the
   assistant and the command bus.
7. Check **Preview**. Cinema Pro starts at **Full**. For smoother editing on 4K or
   6K footage, pick **1/2** or **1/4**. Export still renders full quality.
8. Export from **Export ▾**. Use **10-bit Master** for HEVC 10-bit MOV, or
   **Advanced Export…** for ProRes 422, H.264, GIF and other formats.

## Performance warning

Cinema Pro shows every tool and starts at full preview. Full preview, scopes,
Reference Wipe, Clean Feed on a second display, many overlays and 4K effects use
the most CPU, GPU and memory. If playback drops frames, lower **Preview**, turn
off Scopes or Clean Feed, or switch to Creator for the rough cut and return to
Cinema Pro for the final grade and export. The bottom Details bar shows
`All tools · full preview uses more power` while Cinema Pro is active.

For anamorphic geometry and measured numbers, see
[Feature Reference](05_feature_reference.md). For a full lesson, see
[Scenario Recipes](06_scenario_recipes.md).
