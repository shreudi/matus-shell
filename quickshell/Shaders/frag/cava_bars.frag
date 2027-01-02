#version 450

// Capsule-top frequency bars visualiser (BackgroundVisualiser): slim centered
// bars interpolated from vec4 uniform bins (b0..b15, 4 bins each) with a 3-tap
// spatial smoothing kernel and intensity-mapped color. Two modes via styleMode:
//   0: linear bars
//   1: centered mirrored bars with falling peak caps (integer = level*255, frac = peak*0.5)
// Anchored to any of the four screen edges (0: bottom, 1: top, 2: left, 3: right).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    int barCount;
    int styleMode;
    int edge;
    float inset;
    float amplitudeScale;
    float rounding;
    float spacing;
    float maxLevel;
    float beatEnergy;
    vec4 colorMain;
    vec4 colorAlt;
    vec4 colorAccent;
    vec4 b0;
    vec4 b1;
    vec4 b2;
    vec4 b3;
    vec4 b4;
    vec4 b5;
    vec4 b6;
    vec4 b7;
    vec4 b8;
    vec4 b9;
    vec4 b10;
    vec4 b11;
    vec4 b12;
    vec4 b13;
    vec4 b14;
    vec4 b15;
} ubuf;

int clampIdx(int i) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    if (top > 63) top = 63;
    return (i < 0) ? 0 : ((i > top) ? top : i);
}

float readBin(int idx) {
    int vecIdx = idx / 4;
    int comp = idx - vecIdx * 4;
    vec4 v = vec4(0.0);
    if (vecIdx == 0) v = ubuf.b0;
    else if (vecIdx == 1) v = ubuf.b1;
    else if (vecIdx == 2) v = ubuf.b2;
    else if (vecIdx == 3) v = ubuf.b3;
    else if (vecIdx == 4) v = ubuf.b4;
    else if (vecIdx == 5) v = ubuf.b5;
    else if (vecIdx == 6) v = ubuf.b6;
    else if (vecIdx == 7) v = ubuf.b7;
    else if (vecIdx == 8) v = ubuf.b8;
    else if (vecIdx == 9) v = ubuf.b9;
    else if (vecIdx == 10) v = ubuf.b10;
    else if (vecIdx == 11) v = ubuf.b11;
    else if (vecIdx == 12) v = ubuf.b12;
    else if (vecIdx == 13) v = ubuf.b13;
    else if (vecIdx == 14) v = ubuf.b14;
    else if (vecIdx == 15) v = ubuf.b15;
    return comp == 0 ? v.x : (comp == 1 ? v.y : (comp == 2 ? v.z : v.w));
}

// Unpack bars_cap encoding: floor(packed)/255 = level, fract(packed)*2 = peak cap.
float sampleLevel(int i) {
    float packed = readBin(clampIdx(i));
    return ubuf.styleMode == 1 ? floor(packed) / 255.0 : packed;
}

float samplePeak(int i) {
    float packed = readBin(clampIdx(i));
    return ubuf.styleMode == 1 ? fract(packed) * 2.0 : 0.0;
}

float sampleLinear(float pos) {
    int n = ubuf.barCount;
    if (n <= 1) return sampleLevel(0);
    float clamped = clamp(pos, 0.0, float(n - 1));
    int i0 = int(floor(clamped));
    int i1 = (i0 + 1 >= n) ? (n - 1) : (i0 + 1);
    float f = clamped - float(i0);
    return mix(sampleLevel(i0), sampleLevel(i1), f);
}

float sampleSlot(float slotIdx, float slotCount) {
    int n = ubuf.barCount;
    float denom = max(1.0, slotCount - 1.0);
    float progress = clamp(slotIdx / denom, 0.0, 1.0);
    return sampleLinear(progress * float(n > 1 ? n - 1 : 0));
}

float catmullRom(float a, float b, float c, float d, float f) {
    return max(0.0, b + 0.5 * f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a))));
}

float curveLevel(float p) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    float x = clamp(p, 0.0, 1.0) * float(top);
    int i = int(floor(x));
    float f = x - float(i);
    return clamp(catmullRom(sampleLevel(i - 1), sampleLevel(i), sampleLevel(i + 1), sampleLevel(i + 2), f), 0.0, 1.0);
}

float curvePeak(float p) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    float x = clamp(p, 0.0, 1.0) * float(top);
    int i = int(floor(x));
    float f = x - float(i);
    return clamp(mix(samplePeak(i), samplePeak(i + 1), f), 0.0, 1.0);
}

float roundedBarMask(vec2 pt, float halfW, float barH, float r) {
    float dist = max(pt.x - halfW, max(pt.y - barH, -pt.y));
    if (r > 0.0 && pt.x > (halfW - r) && pt.y > (barH - r)) {
        dist = length(pt - vec2(halfW - r, barH - r)) - r;
    }
    return 1.0 - smoothstep(-0.5, 0.5, dist);
}

void main() {
    int n = ubuf.barCount;
    if (n < 1 || ubuf.qt_Opacity <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float px = qt_TexCoord0.x * ubuf.itemWidth;
    float py = qt_TexCoord0.y * ubuf.itemHeight;

    bool vertical = (ubuf.edge >= 2);
    float spanTotal = vertical ? ubuf.itemHeight : ubuf.itemWidth;
    float depthTotal = vertical ? ubuf.itemWidth : ubuf.itemHeight;

    float drawSpan = max(1.0, spanTotal - 2.0 * ubuf.inset);
    float visibleDepth = max(1.0, depthTotal - ubuf.inset);
    float drawDepth = visibleDepth * ubuf.amplitudeScale;

    float along = (vertical ? py : px) - ubuf.inset;
    float fromEdge;
    if (ubuf.edge == 0) {
        fromEdge = (ubuf.itemHeight - ubuf.inset) - py;
    } else if (ubuf.edge == 1) {
        fromEdge = py - ubuf.inset;
    } else if (ubuf.edge == 2) {
        fromEdge = px - ubuf.inset;
    } else {
        fromEdge = (ubuf.itemWidth - ubuf.inset) - px;
    }

    bool withCaps = (ubuf.styleMode == 1);
    float barWidth = 4.0;
    float maxReach = withCaps ? (drawDepth + 12.0) : (max(barWidth, clamp(ubuf.maxLevel, 0.0, 1.0) * drawDepth) + 1.5);
    if (along < 0.0 || along > drawSpan || fromEdge < 0.0 || fromEdge > maxReach) {
        fragColor = vec4(0.0);
        return;
    }

    float gap = max(0.0, ubuf.spacing);
    float pitch = barWidth + gap;
    float slotCount = max(1.0, floor((drawSpan + gap) / pitch));
    float usedSpan = slotCount * pitch - gap;
    float startOffset = (drawSpan - usedSpan) * 0.5;
    float relAlong = along - startOffset;

    if (relAlong < -1.0 || relAlong > usedSpan + 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    float slotIdxF = floor(clamp(relAlong, 0.0, usedSpan) / pitch);
    float slotCenter = slotIdxF * pitch + barWidth * 0.5;
    float halfW = barWidth * 0.5;
    float lx = abs(relAlong - slotCenter);

    float room = drawDepth;
    float level = 0.0;
    float peakVal = 0.0;
    float barH = barWidth;

    if (withCaps) {
        // Centered mirrored fold with soft outer edge taper
        float p = (slotIdxF + 0.5) / slotCount;
        float edgeTaper = smoothstep(0.0, 0.10, min(p, 1.0 - p));
        float folded = abs(p - 0.5) * 2.0;

        room = max(1.0, drawDepth - 10.0);
        float dp = 1.0 / slotCount;
        float pPrev = abs(clamp(p - dp, 0.0, 1.0) - 0.5) * 2.0;
        float pNext = abs(clamp(p + dp, 0.0, 1.0) - 0.5) * 2.0;
        float smoothLv = curveLevel(pPrev) * 0.2 + curveLevel(folded) * 0.6 + curveLevel(pNext) * 0.2;
        float smoothPk = curvePeak(pPrev) * 0.2 + curvePeak(folded) * 0.6 + curvePeak(pNext) * 0.2;
        level = smoothLv * edgeTaper;
        peakVal = max(smoothPk, smoothLv) * edgeTaper;
        barH = max(barWidth, level * room * 0.94);
    } else {
        // 3-tap spatial smoothing kernel [0.2, 0.6, 0.2]
        float p = sampleSlot(max(0.0, slotIdxF - 1.0), slotCount);
        float c = sampleSlot(slotIdxF, slotCount);
        float nx = sampleSlot(min(slotCount - 1.0, slotIdxF + 1.0), slotCount);
        level = clamp(p * 0.2 + c * 0.6 + nx * 0.2, 0.0, 1.0);
        barH = max(barWidth, level * drawDepth);
        if (fromEdge > barH + 1.0) {
            fragColor = vec4(0.0);
            return;
        }
    }

    float r = min(min(max(0.0, ubuf.rounding), halfW), barH * 0.5);
    float barMask = roundedBarMask(vec2(lx, fromEdge), halfW, barH, r);

    float capMask = 0.0;
    if (withCaps) {
        float capY = peakVal * room * 0.94 + 5.0;
        float capHalfH = 1.5;
        if (peakVal > 0.02 && capY > barH + capHalfH + 1.0) {
            vec2 qd = abs(vec2(lx, fromEdge - capY)) - vec2(halfW, capHalfH);
            float dCap = length(max(qd, vec2(0.0))) + min(max(qd.x, qd.y), 0.0);
            capMask = 1.0 - smoothstep(-0.5, 0.5, dCap);
        }
    }

    if (barMask <= 0.0 && capMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    // Keep resting/low bars deeply dark; light up brightly into primary and accent only on gain
    float beat = clamp(ubuf.beatEnergy, 0.0, 1.0);
    float rawIntensity = clamp(barH / max(room, withCaps ? 1.0 : 0.001), 0.0, 1.0);
    float heightMask = smoothstep(0.18, 0.78, rawIntensity);
    float waveMask = clamp(heightMask + beat * 0.35 * smoothstep(0.12, 0.65, rawIntensity), 0.0, 1.0);
    vec3 barRgb = mix(ubuf.colorMain.rgb, ubuf.colorAlt.rgb, waveMask);
    float accentMix = smoothstep(0.50, 0.96, rawIntensity) * (0.45 + 0.55 * beat);
    barRgb = mix(barRgb, ubuf.colorAccent.rgb, accentMix);

    if (!withCaps) {
        float alpha = barMask * ubuf.colorMain.a * ubuf.qt_Opacity;
        fragColor = vec4(barRgb * alpha, alpha);
        return;
    }

    vec3 capRgb = mix(ubuf.colorAlt.rgb, ubuf.colorAccent.rgb, smoothstep(0.40, 0.90, peakVal) * (0.45 + 0.55 * beat));
    float barA = barMask * ubuf.colorMain.a;
    float capA = capMask * 0.92;
    float outA = max(barA, capA) * ubuf.qt_Opacity;
    vec3 outRgb = mix(barRgb, capRgb, capMask);
    fragColor = vec4(outRgb * outA, outA);
}
