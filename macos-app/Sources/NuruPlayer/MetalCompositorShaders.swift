// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.2: shared Metal multi-layer compositor shaders (compiled into the
// SAME MTLLibrary as MetalFrameRenderer's V1 fast path).

import Foundation

extension MetalFrameRenderer {
    static let compositorShaderSource = """
    struct CompositorLayerUniforms {
        // Transform (center-origin normalized contract)
        float posX;
        float posY;
        float scaleX;
        float scaleY;
        float rotationRad;
        float opacity;
        int32_t blendMode;
        int32_t flipH;
        int32_t flipV;
        // Crop fractions (L, T, R, B)
        float cropL;
        float cropT;
        float cropR;
        float cropB;
        // Aspect fit/fill geometry
        float canvasAspect;
        float layerAspect;
        int32_t fillMode; // 0 = fit, 1 = fill
        // Desqueeze + stabilization
        float keepX;
        float keepY;
        float keepW;
        float keepH;
        float stabZoom;
        float stabOffsetX;
        float stabOffsetY;
        // Tunable YCbCr chroma key (matches core-rs/src/grade.rs::ChromaKey)
        int32_t keyEnabled;
        float keyR;
        float keyG;
        float keyB;
        float keyStrength;
        float keySoftness;
        float keySpill;
        // Parametric shape mask SDF (center-origin normalized)
        int32_t shapeEnabled;
        int32_t shapeKind;
        float shapeCX;
        float shapeCY;
        float shapeW;
        float shapeH;
        float shapeRotRad;
        float shapeCornerRadius;
        float shapeFeather;
        int32_t shapeInvert;
        // AI alpha mask (r8Unorm)
        int32_t aiMaskEnabled;
        float aiMaskFeather;
        int32_t aiMaskInvert;
        int32_t aiMaskMode; // 0 = off, 1 = magicMask, 2 = magicRemover
    };

    struct RegionFXUniforms {
        int32_t kind;
        float intensity;
        float opacity;
        float time;
        float texW;
        float texH;
        int32_t shapeEnabled;
        int32_t shapeKind;
        float shapeCX;
        float shapeCY;
        float shapeW;
        float shapeH;
        float shapeRotRad;
        float shapeCornerRadius;
        float shapeFeather;
        int32_t shapeInvert;
        float canvasAspect;
        float pad0;
    };

    struct TransitionUniforms {
        int32_t kind;
        float progress;
        float time;
        float canvasAspect;
    };

    struct FullscreenOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex FullscreenOut compositor_vertex(uint vid [[vertex_id]]) {
        float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        float2 uv[3]  = { float2(0.0, 1.0),   float2(2.0, 1.0),  float2(0.0, -1.0) };
        FullscreenOut o;
        o.position = float4(pos[vid], 0.0, 1.0);
        o.uv = uv[vid];
        return o;
    }

    // Tunable YCbCr chroma key + spill suppression (line-for-line match of core-rs/src/grade.rs::ChromaKey::apply)
    static inline float4 apply_tunable_chroma_key(float3 c, constant CompositorLayerUniforms &l) {
        if (l.keyEnabled == 0) {
            return float4(c, 1.0);
        }
        float ky = 0.299 * l.keyR + 0.587 * l.keyG + 0.114 * l.keyB;
        float kb = (l.keyB - ky) * 0.564;
        float kr = (l.keyR - ky) * 0.713;
        float kl = sqrt(kb * kb + kr * kr);
        if (kl < 0.03) {
            return float4(c, 1.0);
        }
        float y = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
        float b = (c.b - y) * 0.564;
        float r = (c.r - y) * 0.713;
        float along = (b * kb + r * kr) / kl;
        float across = abs(b * kr - r * kb) / kl;
        float like = (along - across * 0.8) / kl;
        float lo = 0.62 - 0.0056 * clamp(l.keyStrength, 0.0, 100.0);
        float hi = lo + 0.04 + 0.004 * clamp(l.keySoftness, 0.0, 100.0);
        float t = clamp((like - lo) / max(hi - lo, 1e-5), 0.0, 1.0);
        float alpha = 1.0 - t * t * (3.0 - 2.0 * t);
        float take = max(along - across * 0.4, 0.0) * clamp(l.keySpill / 100.0, 0.0, 1.0);
        float b2 = b - (kb / kl) * take;
        float r2 = r - (kr / kl) * take;
        float red = y + r2 / 0.713;
        float blue = y + b2 / 0.564;
        float green = (y - 0.299 * red - 0.114 * blue) / 0.587;
        return float4(clamp(float3(red, green, blue), 0.0, 1.0), alpha);
    }

    // --- Parametric Shape Mask SDFs (center-origin normalized) ---
    static inline float sd_box(float2 p, float2 b) {
        float2 q = abs(p) - b;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
    }

    static inline float sd_round_box(float2 p, float2 b, float r) {
        r = min(r, min(b.x, b.y));
        float2 q = abs(p) - b + r;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    }

    static inline float sd_heart(float2 p) {
        // Flip y so heart points downward in screen coords (y-down -> y-up inside SDF)
        p.y = -p.y;
        p.y += 0.5;
        p.x = abs(p.x);
        if (p.y + p.x > 1.0) {
            return sqrt(dot(p - float2(0.25, 0.75), p - float2(0.25, 0.75))) - sqrt(2.0) / 4.0;
        }
        float d1 = dot(p - float2(0.0, 1.0), p - float2(0.0, 1.0));
        float m = 0.5 * max(p.x + p.y, 0.0);
        float d2 = dot(p - float2(m, m), p - float2(m, m));
        return sqrt(min(d1, d2)) * sign(p.x - p.y);
    }

    static inline float sd_star5(float2 p, float r, float rf) {
        p.y = -p.y;
        const float2 k1 = float2(0.809016994375, -0.587785252292);
        const float2 k2 = float2(-k1.x, k1.y);
        p.x = abs(p.x);
        p -= 2.0 * max(dot(k1, p), 0.0) * k1;
        p -= 2.0 * max(dot(k2, p), 0.0) * k2;
        p.x = abs(p.x);
        p.y -= r;
        float2 ba = rf * float2(-k1.y, k1.x) - float2(0.0, 1.0);
        float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
        return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
    }

    static inline float evaluate_shape_mask(
        float2 uv, float canvasAspect,
        int32_t enabled, int32_t kind,
        float cx, float cy, float w, float h,
        float rotRad, float cornerRadius, float feather, int32_t invert
    ) {
        if (enabled == 0) {
            return 1.0;
        }
        // Center-origin normalized canvas coordinates: (0,0) = center, x,y in [-0.5, 0.5]
        float2 p = uv - 0.5 - float2(cx, cy);
        // Apply inverse mask rotation in aspect-corrected space
        float c = cos(-rotRad);
        float s = sin(-rotRad);
        float2 pa = float2(p.x * canvasAspect, p.y);
        pa = float2(pa.x * c - pa.y * s, pa.x * s + pa.y * c);
        float2 pr = float2(pa.x / max(canvasAspect, 1e-4), pa.y);

        float hw = max(w * 0.5, 1e-4);
        float hh = max(h * 0.5, 1e-4);
        float f = max(feather, 0.001);
        float mask = 1.0;

        if (kind == 0) { // rect
            float d = sd_box(pr, float2(hw, hh));
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 1) { // rounded_rect
            float d = sd_round_box(pr, float2(hw, hh), cornerRadius);
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 2) { // circle (aspect-corrected using min half-extent)
            float rad = min(hw * canvasAspect, hh);
            float d = length(pa) - rad;
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 3) { // ellipse
            float2 en = pr / float2(hw, hh);
            float d = (length(en) - 1.0) * min(hw, hh);
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 4) { // heart
            float2 hp = float2(pa.x / max(hw * canvasAspect, 1e-4), pa.y / max(hh, 1e-4)) * 0.72;
            float d = sd_heart(hp) * min(hw, hh);
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 5) { // star
            float2 sp = float2(pa.x / max(hw * canvasAspect, 1e-4), pa.y / max(hh, 1e-4));
            float d = sd_star5(sp, 0.88, 0.44) * min(hw, hh);
            mask = 1.0 - smoothstep(-f * 0.5, f * 0.5, d);
        } else if (kind == 6) { // split_line
            mask = smoothstep(-f * 0.5, f * 0.5, -pr.x);
        } else if (kind == 7) { // gradient_linear
            mask = clamp(0.5 - pr.x / max(w, 1e-3), 0.0, 1.0);
        } else if (kind == 8) { // gradient_radial
            float2 rn = pr / float2(hw, hh);
            float d = length(rn);
            mask = 1.0 - smoothstep(max(0.0, 1.0 - f * 4.0), 1.0 + f * 4.0, d);
        }
        return invert != 0 ? (1.0 - mask) : mask;
    }

    // --- 24 W3C / Photoshop Blend Modes (gamma-encoded Rec.709/sRGB space) ---
    static inline float blend_lum(float3 c) {
        return dot(c, float3(0.3, 0.59, 0.11));
    }

    static inline float3 blend_clip_color(float3 c) {
        float l = blend_lum(c);
        float n = min(c.r, min(c.g, c.b));
        float x = max(c.r, max(c.g, c.b));
        if (n < 0.0) {
            c = l + ((c - l) * l) / max(l - n, 1e-6);
        }
        if (x > 1.0) {
            c = l + ((c - l) * (1.0 - l)) / max(x - l, 1e-6);
        }
        return c;
    }

    static inline float3 blend_set_lum(float3 c, float l) {
        float d = l - blend_lum(c);
        return blend_clip_color(c + d);
    }

    static inline float blend_sat(float3 c) {
        return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    }

    static inline float3 blend_set_sat(float3 c, float s) {
        float cmin = min(c.r, min(c.g, c.b));
        float cmax = max(c.r, max(c.g, c.b));
        float span = cmax - cmin;
        if (span < 1e-6) {
            return float3(0.0);
        }
        return ((c - cmin) * s) / span;
    }

    static inline float blend_overlay_ch(float b, float s) {
        return b <= 0.5 ? (2.0 * b * s) : (1.0 - 2.0 * (1.0 - b) * (1.0 - s));
    }

    static inline float blend_dodge_ch(float b, float s) {
        if (b <= 0.0) return 0.0;
        if (s >= 1.0) return 1.0;
        return min(1.0, b / max(1.0 - s, 1e-5));
    }

    static inline float blend_burn_ch(float b, float s) {
        if (b >= 1.0) return 1.0;
        if (s <= 0.0) return 0.0;
        return 1.0 - min(1.0, (1.0 - b) / max(s, 1e-5));
    }

    static inline float blend_soft_light_ch(float b, float s) {
        if (s <= 0.5) {
            return b - (1.0 - 2.0 * s) * b * (1.0 - b);
        }
        float d = b <= 0.25 ? (((16.0 * b - 12.0) * b + 4.0) * b) : sqrt(max(b, 0.0));
        return b + (2.0 * s - 1.0) * (d - b);
    }

    static inline float blend_vivid_ch(float b, float s) {
        return s <= 0.5 ? blend_burn_ch(b, 2.0 * s) : blend_dodge_ch(b, 2.0 * (s - 0.5));
    }

    static inline float blend_pin_ch(float b, float s) {
        return s <= 0.5 ? min(b, 2.0 * s) : max(b, 2.0 * (s - 0.5));
    }

    static inline float3 apply_blend24(float3 b, float3 s, int32_t mode) {
        b = clamp(b, 0.0, 1.0);
        s = clamp(s, 0.0, 1.0);
        switch (mode) {
            case 0:  return s; // Normal
            case 1:  return b * s; // Multiply
            case 2:  return 1.0 - (1.0 - b) * (1.0 - s); // Screen
            case 3:  return float3(blend_overlay_ch(b.r, s.r), blend_overlay_ch(b.g, s.g), blend_overlay_ch(b.b, s.b)); // Overlay
            case 4:  return min(b, s); // Darken
            case 5:  return max(b, s); // Lighten
            case 6:  return float3(blend_dodge_ch(b.r, s.r), blend_dodge_ch(b.g, s.g), blend_dodge_ch(b.b, s.b)); // ColorDodge
            case 7:  return float3(blend_burn_ch(b.r, s.r), blend_burn_ch(b.g, s.g), blend_burn_ch(b.b, s.b)); // ColorBurn
            case 8:  return float3(blend_overlay_ch(s.r, b.r), blend_overlay_ch(s.g, b.g), blend_overlay_ch(s.b, b.b)); // HardLight
            case 9:  return float3(blend_soft_light_ch(b.r, s.r), blend_soft_light_ch(b.g, s.g), blend_soft_light_ch(b.b, s.b)); // SoftLight
            case 10: return abs(b - s); // Difference
            case 11: return b + s - 2.0 * b * s; // Exclusion
            case 12: return blend_set_lum(blend_set_sat(s, blend_sat(b)), blend_lum(b)); // Hue
            case 13: return blend_set_lum(blend_set_sat(b, blend_sat(s)), blend_lum(b)); // Saturation
            case 14: return blend_set_lum(s, blend_lum(b)); // Color
            case 15: return blend_set_lum(b, blend_lum(s)); // Luminosity
            case 16: return clamp(b + s, 0.0, 1.0); // Add
            case 17: return clamp(b - s, 0.0, 1.0); // Subtract
            case 18: return clamp(b / max(s, float3(1e-4)), 0.0, 1.0); // Divide
            case 19: return clamp(b + s - 1.0, 0.0, 1.0); // LinearBurn
            case 20: return clamp(b + s, 0.0, 1.0); // LinearDodge
            case 21: return clamp(float3(blend_vivid_ch(b.r, s.r), blend_vivid_ch(b.g, s.g), blend_vivid_ch(b.b, s.b)), 0.0, 1.0); // VividLight
            case 22: return clamp(float3(blend_pin_ch(b.r, s.r), blend_pin_ch(b.g, s.g), blend_pin_ch(b.b, s.b)), 0.0, 1.0); // PinLight
            case 23: return step(1.0, b + s); // HardMix
            default: return s;
        }
    }

    // Map canvas UV -> layer-local UV (0..1 inside the cropped layer, outside = miss).
    static inline bool map_canvas_to_layer_uv(
        float2 canvasUV, constant CompositorLayerUniforms &l, thread float2 &outLayerUV
    ) {
        // Center-origin normalized displacement in canvas fractions
        float2 p = canvasUV - 0.5 - float2(l.posX, l.posY);
        // Aspect-corrected inverse rotation
        float c = cos(-l.rotationRad);
        float s = sin(-l.rotationRad);
        float2 pa = float2(p.x * l.canvasAspect, p.y);
        pa = float2(pa.x * c - pa.y * s, pa.x * s + pa.y * c);
        p = float2(pa.x / max(l.canvasAspect, 1e-4), pa.y);

        // Inverse non-uniform scale
        p /= float2(max(l.scaleX, 1e-4), max(l.scaleY, 1e-4));

        // Base fit/fill rectangle in canvas fractions
        float baseW = 1.0;
        float baseH = 1.0;
        if (l.fillMode != 0) {
            if (l.layerAspect > l.canvasAspect) {
                baseW = l.layerAspect / max(l.canvasAspect, 1e-4);
            } else {
                baseH = l.canvasAspect / max(l.layerAspect, 1e-4);
            }
        } else {
            if (l.layerAspect > l.canvasAspect) {
                baseH = l.canvasAspect / max(l.layerAspect, 1e-4);
            } else {
                baseW = l.layerAspect / max(l.canvasAspect, 1e-4);
            }
        }
        float2 uv = float2(p.x / max(baseW, 1e-4) + 0.5, p.y / max(baseH, 1e-4) + 0.5);
        if (l.flipH != 0) uv.x = 1.0 - uv.x;
        if (l.flipV != 0) uv.y = 1.0 - uv.y;

        if (uv.x < l.cropL || uv.x > 1.0 - l.cropR || uv.y < l.cropT || uv.y > 1.0 - l.cropB) {
            outLayerUV = float2(0.0);
            return false;
        }
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
            outLayerUV = float2(0.0);
            return false;
        }
        outLayerUV = uv;
        return true;
    }

    static inline float2 apply_desqueeze_stab(float2 layerUV, constant CompositorLayerUniforms &l) {
        float2 stab = layerUV;
        if (l.stabZoom > 1.0001 || abs(l.stabOffsetX) > 1e-6 || abs(l.stabOffsetY) > 1e-6) {
            float zoom = max(l.stabZoom, 0.001);
            stab = clamp(float2(
                (layerUV.x - 0.5) / zoom + 0.5 + l.stabOffsetX,
                (layerUV.y - 0.5) / zoom + 0.5 + l.stabOffsetY
            ), 0.0, 1.0);
        }
        return float2(l.keepX + stab.x * l.keepW, l.keepY + stab.y * l.keepH);
    }

    static inline float4 composite_over_dst(
        float3 srcStraight, float srcA, float4 dstPremul, int32_t blendMode
    ) {
        float dstA = clamp(dstPremul.a, 0.0, 1.0);
        float3 dstStraight = dstA > 1e-5 ? clamp(dstPremul.rgb / dstA, 0.0, 1.0) : float3(0.0);
        float3 blended = apply_blend24(dstStraight, srcStraight, blendMode);
        float3 outRGB = (1.0 - srcA) * dstPremul.rgb
            + (1.0 - dstA) * (srcStraight * srcA)
            + (dstA * srcA) * blended;
        float outA = srcA + dstA * (1.0 - srcA);
        return float4(outRGB, outA);
    }

    static inline float sample_ai_mask(
        texture2d<float> aiMaskTex, float2 uv, float feather, int32_t invert
    ) {
        constexpr sampler ms(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float2 cuv = clamp(uv, 0.0, 1.0);
        float m = aiMaskTex.sample(ms, cuv).r;
        if (feather > 0.001) {
            float r = clamp(feather, 0.0, 1.0) * 0.025;
            float blurred = m * 0.28
                + aiMaskTex.sample(ms, clamp(cuv + float2( r,  0.0), 0.0, 1.0)).r * 0.14
                + aiMaskTex.sample(ms, clamp(cuv + float2(-r,  0.0), 0.0, 1.0)).r * 0.14
                + aiMaskTex.sample(ms, clamp(cuv + float2( 0.0,  r), 0.0, 1.0)).r * 0.14
                + aiMaskTex.sample(ms, clamp(cuv + float2( 0.0, -r), 0.0, 1.0)).r * 0.14
                + aiMaskTex.sample(ms, clamp(cuv + float2( r,  r) * 0.7071, 0.0, 1.0)).r * 0.04
                + aiMaskTex.sample(ms, clamp(cuv + float2(-r,  r) * 0.7071, 0.0, 1.0)).r * 0.04
                + aiMaskTex.sample(ms, clamp(cuv + float2( r, -r) * 0.7071, 0.0, 1.0)).r * 0.04
                + aiMaskTex.sample(ms, clamp(cuv + float2(-r, -r) * 0.7071, 0.0, 1.0)).r * 0.04;
            float halfF = clamp(feather, 0.0, 0.98) * 0.45;
            m = mix(blurred, smoothstep(0.5 - halfF, 0.5 + halfF, blurred), 0.35);
        }
        return invert != 0 ? (1.0 - m) : m;
    }

    static inline float3 inpaint_magic_remover_bgra(
        float3 rawRGB, float2 srcUV,
        texture2d<float> srcTex, texture2d<float> aiMaskTex,
        constant CompositorLayerUniforms &l
    ) {
        if (l.aiMaskEnabled == 0 || l.aiMaskMode != 2) {
            return rawRGB;
        }
        float m = sample_ai_mask(aiMaskTex, srcUV, l.aiMaskFeather, l.aiMaskInvert);
        if (m <= 0.005) {
            return rawRGB;
        }
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        const float rings[10] = { 0.008, 0.016, 0.028, 0.045, 0.07, 0.10, 0.14, 0.19, 0.25, 0.32 };
        float3 sumRGB = float3(0.0);
        float wsum = 0.0;
        for (int d = 0; d < 12; d++) {
            float angle = float(d) * 0.5235987756;
            float2 dir = float2(cos(angle), sin(angle));
            for (int r = 0; r < 10; r++) {
                float rad = rings[r];
                float2 puv = srcUV + dir * rad;
                if (puv.x < 0.0 || puv.x > 1.0 || puv.y < 0.0 || puv.y > 1.0) {
                    break;
                }
                float nm = sample_ai_mask(aiMaskTex, puv, 0.0, l.aiMaskInvert);
                if (nm < 0.35) {
                    float w = (1.0 - nm) / (rad + 0.01);
                    sumRGB += srcTex.sample(s, puv).rgb * w;
                    wsum += w;
                    break;
                }
            }
        }
        if (wsum <= 1e-4) {
            return rawRGB;
        }
        return mix(rawRGB, sumRGB / wsum, m);
    }

    static inline float3 inpaint_magic_remover_yuv(
        float3 rawRGB, float2 srcUV, float fullRange,
        texture2d<float> yTex, texture2d<float> cbcTex, texture2d<float> aiMaskTex,
        constant CompositorLayerUniforms &l
    ) {
        if (l.aiMaskEnabled == 0 || l.aiMaskMode != 2) {
            return rawRGB;
        }
        float m = sample_ai_mask(aiMaskTex, srcUV, l.aiMaskFeather, l.aiMaskInvert);
        if (m <= 0.005) {
            return rawRGB;
        }
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        const float rings[10] = { 0.008, 0.016, 0.028, 0.045, 0.07, 0.10, 0.14, 0.19, 0.25, 0.32 };
        float3 sumRGB = float3(0.0);
        float wsum = 0.0;
        for (int d = 0; d < 12; d++) {
            float angle = float(d) * 0.5235987756;
            float2 dir = float2(cos(angle), sin(angle));
            for (int r = 0; r < 10; r++) {
                float rad = rings[r];
                float2 puv = srcUV + dir * rad;
                if (puv.x < 0.0 || puv.x > 1.0 || puv.y < 0.0 || puv.y > 1.0) {
                    break;
                }
                float nm = sample_ai_mask(aiMaskTex, puv, 0.0, l.aiMaskInvert);
                if (nm < 0.35) {
                    float w = (1.0 - nm) / (rad + 0.01);
                    float3 c = yuv_709_to_rgb(yTex.sample(s, puv).r, cbcTex.sample(s, puv).rg, fullRange);
                    sumRGB += c * w;
                    wsum += w;
                    break;
                }
            }
        }
        if (wsum <= 1e-4) {
            return rawRGB;
        }
        return mix(rawRGB, sumRGB / wsum, m);
    }

    static inline float4 shade_layer(
        float3 rawRGB, float2 canvasUV, float2 srcUV, float4 dstPremul,
        texture2d<float> aiMaskTex,
        texture3d<float> lutTex,
        constant GradeUniforms &u,
        constant CompositorLayerUniforms &l
    ) {
        // Pass 3: YCbCr Chroma Key (+ spill suppression) BEFORE LUT/grade
        float4 keyed = apply_tunable_chroma_key(rawRGB, l);
        float shapeA = evaluate_shape_mask(
            canvasUV, l.canvasAspect,
            l.shapeEnabled, l.shapeKind,
            l.shapeCX, l.shapeCY, l.shapeW, l.shapeH,
            l.shapeRotRad, l.shapeCornerRadius, l.shapeFeather, l.shapeInvert
        );
        float aiA = 1.0;
        if (l.aiMaskEnabled != 0 && l.aiMaskMode != 2) {
            aiA = sample_ai_mask(aiMaskTex, srcUV, l.aiMaskFeather, l.aiMaskInvert);
        }
        float srcA = clamp(keyed.a * shapeA * aiA * clamp(l.opacity, 0.0, 1.0), 0.0, 1.0);
        if (srcA <= 1e-5) {
            return dstPremul;
        }
        // Pass 5: Per-layer 3D LUT + Extended Color Grade on straight despilled RGB
        float3 graded = grade_color(keyed.rgb, u, lutTex);
        // Optional per-layer FX (B&W, grain, vignette, legacy key)
        if (u.pad0 > 0.5 || u.pad1 > 0.001 || u.pad2 > 0.001 || u.pad4 > 0.5) {
            graded = apply_fx(graded, canvasUV, u).rgb;
        }
        // Pass 4 + 6: Premultiply & 24 Blend Modes in gamma-encoded Rec.709/sRGB space
        return composite_over_dst(graded, srcA, dstPremul, l.blendMode);
    }

    fragment float4 compositor_layer_bgra(
        FullscreenOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]],
        texture2d<float> dstTex [[texture(1)]],
        texture3d<float> lutTex [[texture(2)]],
        texture2d<float> aiMaskTex [[texture(3)]],
        constant GradeUniforms &u [[buffer(0)]],
        constant CompositorLayerUniforms &l [[buffer(1)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float4 dstPremul = dstTex.sample(s, in.uv);
        float2 layerUV;
        if (!map_canvas_to_layer_uv(in.uv, l, layerUV)) {
            return dstPremul;
        }
        float2 srcUV = apply_desqueeze_stab(layerUV, l);
        float blur = clamp(u.pad3, 0.0, 1.0);
        float3 rgb;
        if (blur > 0.001) {
            float rad = 0.0035 * blur;
            rgb = srcTex.sample(s, srcUV).rgb * 0.36
                + (srcTex.sample(s, srcUV + float2(rad, 0.0)).rgb + srcTex.sample(s, srcUV - float2(rad, 0.0)).rgb
                   + srcTex.sample(s, srcUV + float2(0.0, rad)).rgb + srcTex.sample(s, srcUV - float2(0.0, rad)).rgb) * 0.16;
        } else {
            rgb = srcTex.sample(s, srcUV).rgb;
        }
        rgb = inpaint_magic_remover_bgra(rgb, srcUV, srcTex, aiMaskTex, l);
        return shade_layer(rgb, in.uv, srcUV, dstPremul, aiMaskTex, lutTex, u, l);
    }

    fragment float4 compositor_layer_yuv(
        FullscreenOut in [[stage_in]],
        texture2d<float> yTex [[texture(0)]],
        texture2d<float> cbcTex [[texture(1)]],
        texture3d<float> lutTex [[texture(2)]],
        texture2d<float> aiMaskTex [[texture(3)]],
        texture2d<float> dstTex [[texture(4)]],
        constant GradeUniforms &u [[buffer(0)]],
        constant CompositorLayerUniforms &l [[buffer(1)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float4 dstPremul = dstTex.sample(s, in.uv);
        float2 layerUV;
        if (!map_canvas_to_layer_uv(in.uv, l, layerUV)) {
            return dstPremul;
        }
        float2 srcUV = apply_desqueeze_stab(layerUV, l);
        float blur = clamp(u.pad3, 0.0, 1.0);
        float3 rgb;
        if (blur > 0.001) {
            float rad = 0.0035 * blur;
            rgb = yuv_709_to_rgb(yTex.sample(s, srcUV).r, cbcTex.sample(s, srcUV).rg, u.fullRange) * 0.36
                + (yuv_709_to_rgb(yTex.sample(s, srcUV + float2(rad, 0.0)).r, cbcTex.sample(s, srcUV + float2(rad, 0.0)).rg, u.fullRange)
                   + yuv_709_to_rgb(yTex.sample(s, srcUV - float2(rad, 0.0)).r, cbcTex.sample(s, srcUV - float2(rad, 0.0)).rg, u.fullRange)
                   + yuv_709_to_rgb(yTex.sample(s, srcUV + float2(0.0, rad)).r, cbcTex.sample(s, srcUV + float2(0.0, rad)).rg, u.fullRange)
                   + yuv_709_to_rgb(yTex.sample(s, srcUV - float2(0.0, rad)).r, cbcTex.sample(s, srcUV - float2(0.0, rad)).rg, u.fullRange)) * 0.16;
        } else {
            rgb = yuv_709_to_rgb(yTex.sample(s, srcUV).r, cbcTex.sample(s, srcUV).rg, u.fullRange);
        }
        rgb = inpaint_magic_remover_yuv(rgb, srcUV, u.fullRange, yTex, cbcTex, aiMaskTex, l);
        return shade_layer(rgb, in.uv, srcUV, dstPremul, aiMaskTex, lutTex, u, l);
    }

    // --- Pass 7: Region FX Layer (operates on flattened composite beneath it) ---
    fragment float4 compositor_region_fx_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]],
        constant RegionFXUniforms &fx [[buffer(0)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float4 base = srcTex.sample(s, in.uv);
        float mask = evaluate_shape_mask(
            in.uv, fx.canvasAspect,
            fx.shapeEnabled, fx.shapeKind,
            fx.shapeCX, fx.shapeCY, fx.shapeW, fx.shapeH,
            fx.shapeRotRad, fx.shapeCornerRadius, fx.shapeFeather, fx.shapeInvert
        );
        float amt = clamp(fx.intensity, 0.0, 1.0) * clamp(fx.opacity, 0.0, 1.0) * mask;
        if (amt <= 1e-4) {
            return base;
        }
        float2 px = float2(1.0 / max(fx.texW, 1.0), 1.0 / max(fx.texH, 1.0));
        float3 effected = base.rgb;
        if (fx.kind == 0) { // gaussian_blur (separable-approx 9x9 kernel)
            float rad = 1.0 + fx.intensity * 10.0;
            float3 sum = float3(0.0);
            float wsum = 0.0;
            for (int y = -2; y <= 2; y++) {
                for (int x = -2; x <= 2; x++) {
                    float w = exp(-0.25 * float(x * x + y * y));
                    sum += srcTex.sample(s, in.uv + float2(float(x), float(y)) * px * rad).rgb * w;
                    wsum += w;
                }
            }
            effected = sum / max(wsum, 1e-5);
        } else if (fx.kind == 1) { // mosaic
            float cells = mix(128.0, 12.0, clamp(fx.intensity, 0.0, 1.0));
            float2 stepUV = float2(1.0 / cells, fx.canvasAspect / cells);
            float2 muv = (floor(in.uv / stepUV) + 0.5) * stepUV;
            effected = srcTex.sample(s, muv).rgb;
        } else if (fx.kind == 2) { // glow
            float rad = 2.0 + fx.intensity * 8.0;
            float3 glow = float3(0.0);
            float wsum = 0.0;
            for (int y = -2; y <= 2; y++) {
                for (int x = -2; x <= 2; x++) {
                    float w = exp(-0.2 * float(x * x + y * y));
                    float3 c = srcTex.sample(s, in.uv + float2(float(x), float(y)) * px * rad).rgb;
                    glow += max(c - 0.35, float3(0.0)) * w;
                    wsum += w;
                }
            }
            effected = clamp(base.rgb + (glow / max(wsum, 1e-5)) * (1.2 + fx.intensity * 1.4), 0.0, 1.0);
        } else if (fx.kind == 3) { // chromatic_aberration
            float2 dir = (in.uv - 0.5) * (0.008 * fx.intensity);
            effected = float3(
                srcTex.sample(s, in.uv + dir).r,
                base.g,
                srcTex.sample(s, in.uv - dir).b
            );
        } else if (fx.kind == 4) { // glitch
            float band = floor(in.uv.y * 28.0);
            float rnd = fract(sin(band * 127.1 + floor(fx.time * 18.0) * 311.7) * 43758.5453);
            float shift = (rnd - 0.5) * 0.08 * fx.intensity * step(0.6, rnd);
            float2 guv = clamp(float2(in.uv.x + shift, in.uv.y), 0.0, 1.0);
            effected = float3(
                srcTex.sample(s, guv + float2(shift * 0.25, 0.0)).r,
                srcTex.sample(s, guv).g,
                srcTex.sample(s, guv - float2(shift * 0.25, 0.0)).b
            );
        } else if (fx.kind == 5) { // sharpen
            float3 blur = (srcTex.sample(s, in.uv + float2(px.x, 0.0)).rgb
                + srcTex.sample(s, in.uv - float2(px.x, 0.0)).rgb
                + srcTex.sample(s, in.uv + float2(0.0, px.y)).rgb
                + srcTex.sample(s, in.uv - float2(0.0, px.y)).rgb) * 0.25;
            effected = clamp(base.rgb + (base.rgb - blur) * (1.5 * fx.intensity), 0.0, 1.0);
        } else if (fx.kind == 6) { // vignette
            float2 d = (in.uv - 0.5) * float2(1.15, 1.0);
            float v = smoothstep(0.28, 0.78, length(d));
            effected = base.rgb * (1.0 - clamp(fx.intensity, 0.0, 1.0) * 0.85 * v);
        }
        return float4(mix(base.rgb, effected, amt), base.a);
    }

    // --- 11 GPU Transitions ---
    fragment float4 compositor_transition_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> fromTex [[texture(0)]],
        texture2d<float> toTex [[texture(1)]],
        constant TransitionUniforms &tr [[buffer(0)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float p = clamp(tr.progress, 0.0, 1.0);
        float4 a = fromTex.sample(s, in.uv);
        float4 b = toTex.sample(s, in.uv);
        switch (tr.kind) {
            case 0: // crossfade
                return mix(a, b, p);
            case 1: { // dip_black
                if (p < 0.5) {
                    return float4(a.rgb * (1.0 - p * 2.0), max(a.a, 1.0));
                }
                return float4(b.rgb * ((p - 0.5) * 2.0), max(b.a, 1.0));
            }
            case 2: { // slide_left (incoming slides in from right)
                float edge = 1.0 - p;
                return in.uv.x >= edge ? toTex.sample(s, float2(in.uv.x - edge, in.uv.y)) : a;
            }
            case 3: { // slide_up
                float edge = 1.0 - p;
                return in.uv.y >= edge ? toTex.sample(s, float2(in.uv.x, in.uv.y - edge)) : a;
            }
            case 4: { // push
                float x = in.uv.x + p;
                if (x < 1.0) {
                    return fromTex.sample(s, float2(x, in.uv.y));
                }
                return toTex.sample(s, float2(x - 1.0, in.uv.y));
            }
            case 5: { // zoom
                float sa = 1.0 + p * 0.45;
                float sb = mix(0.65, 1.0, p);
                float2 uva = clamp((in.uv - 0.5) / sa + 0.5, 0.0, 1.0);
                float2 uvb = clamp((in.uv - 0.5) / sb + 0.5, 0.0, 1.0);
                return mix(fromTex.sample(s, uva), toTex.sample(s, uvb), p);
            }
            case 6: { // wipe_left
                float edge = 1.0 - p;
                float m = smoothstep(edge - 0.01, edge + 0.01, in.uv.x);
                return mix(a, b, m);
            }
            case 7: { // circle_iris
                float2 d = (in.uv - 0.5) * float2(tr.canvasAspect, 1.0);
                float maxR = length(float2(0.5 * tr.canvasAspect, 0.5)) + 0.02;
                float r = p * maxR;
                float m = 1.0 - smoothstep(r - 0.02, r + 0.02, length(d));
                return mix(a, b, m);
            }
            case 8: { // whip_pan_blur
                float shift = p;
                float blur = sin(p * 3.14159265) * 0.04;
                float4 sum = float4(0.0);
                for (int i = -2; i <= 2; i++) {
                    float ox = float(i) * blur * 0.25;
                    float x = in.uv.x + shift + ox;
                    sum += x < 1.0 ? fromTex.sample(s, clamp(float2(x, in.uv.y), 0.0, 1.0))
                                   : toTex.sample(s, clamp(float2(x - 1.0, in.uv.y), 0.0, 1.0));
                }
                return sum * 0.2;
            }
            case 9: { // glitch_cut
                float band = floor(in.uv.y * 24.0);
                float rnd = fract(sin(band * 91.7 + floor(p * 12.0) * 157.3) * 43758.5453);
                float shift = (rnd - 0.5) * sin(p * 3.14159265) * 0.12;
                float2 guv = clamp(float2(in.uv.x + shift, in.uv.y), 0.0, 1.0);
                float pick = p >= 0.999 ? 1.0 : (p <= 0.001 ? 0.0 : (rnd < p ? 1.0 : 0.0));
                return mix(fromTex.sample(s, guv), toTex.sample(s, guv), pick);
            }
            case 10: { // light_leak
                float flash = sin(p * 3.14159265);
                float3 leak = float3(1.0, 0.55, 0.22) * flash * (0.6 + 0.4 * sin(in.uv.x * 4.0 + p * 6.0));
                return float4(clamp(mix(a.rgb, b.rgb, p) + leak, 0.0, 1.0), 1.0);
            }
            default:
                return mix(a, b, p);
        }
    }

    // Final blit from premultiplied rgba16Float working buffer -> target (with reference wipe)
    fragment float4 compositor_blit_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]],
        texture2d<float> refTex [[texture(3)]],
        constant ReferenceUniforms &r [[buffer(1)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float4 c = srcTex.sample(s, in.uv);
        // Composite premultiplied working buffer over opaque black.
        float4 live = float4(clamp(c.rgb, 0.0, 1.0), 1.0);
        return apply_reference_wipe(live, in.uv, refTex, r);
    }

    // --- Slice 12.5: Hybrid Super Resolution helpers ---
    fragment float4 upscale_blit_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return srcTex.sample(s, in.uv);
    }

    fragment float4 upscale_yuv_to_rgba_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> yTex [[texture(0)]],
        texture2d<float> cbcTex [[texture(1)]],
        constant float &fullRange [[buffer(0)]]
    ) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float3 rgb = yuv_709_to_rgb(yTex.sample(s, in.uv).r, cbcTex.sample(s, in.uv).rg, fullRange);
        return float4(rgb, 1.0);
    }

    static inline float catmull_rom(float x) {
        float ax = abs(x);
        if (ax <= 1.0) {
            return (1.5 * ax - 2.5) * ax * ax + 1.0;
        } else if (ax < 2.0) {
            return ((-0.5 * ax + 2.5) * ax - 4.0) * ax + 2.0;
        }
        return 0.0;
    }

    fragment float4 upscale_bicubic_fragment(
        FullscreenOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]],
        constant float2 &srcSize [[buffer(0)]]
    ) {
        constexpr sampler s(mag_filter::nearest, min_filter::nearest, address::clamp_to_edge);
        float2 texel = in.uv * srcSize - 0.5;
        float2 base = floor(texel);
        float2 f = texel - base;
        float4 sum = float4(0.0);
        float wsum = 0.0;
        for (int j = -1; j <= 2; j++) {
            float wy = catmull_rom(float(j) - f.y);
            for (int i = -1; i <= 2; i++) {
                float wx = catmull_rom(float(i) - f.x);
                float w = wx * wy;
                float2 uv = (base + float2(float(i), float(j)) + 0.5) / max(srcSize, float2(1.0));
                sum += srcTex.sample(s, clamp(uv, 0.0, 1.0)) * w;
                wsum += w;
            }
        }
        return clamp(sum / max(wsum, 1e-5), 0.0, 1.0);
    }
    """
}
