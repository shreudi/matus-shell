#version 450

// Capsule-top frequency bars with falling peak caps ported from Arctic's
// vis-bars.frag, rendered with smooth SDF anti-aliasing (no Bayer dithering)
// matching cava_bars.frag. dataTex holds levels in .r and falling peaks in .g
// (single 1px-high row). Anchored to any of the four screen edges
// (0: bottom, 1: top, 2: left, 3: right).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    int barCount;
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
} ubuf;

layout(binding = 1) uniform sampler2D dataTex;

int clampIdx(int i) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    return (i < 0) ? 0 : ((i > top) ? top : i);
}

float sampleLevel(int i) {
    int ci = clampIdx(i);
    float u = (float(ci) + 0.5) / float(ubuf.barCount > 0 ? ubuf.barCount : 1);
    return texture(dataTex, vec2(u, 0.5)).r;
}

float samplePeak(int i) {
    int ci = clampIdx(i);
    float u = (float(ci) + 0.5) / float(ubuf.barCount > 0 ? ubuf.barCount : 1);
    return texture(dataTex, vec2(u, 0.5)).g;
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
    if (ubuf.barCount < 1 || ubuf.qt_Opacity <= 0.001) {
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

    float barWidth = 4.0;
    if (along < 0.0 || along > drawSpan || fromEdge < 0.0 || fromEdge > drawDepth + 12.0) {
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

    // Arctic centered mirrored fold with soft outer edge taper
    float p = (slotIdxF + 0.5) / slotCount;
    float edgeTaper = smoothstep(0.0, 0.10, min(p, 1.0 - p));
    float folded = abs(p - 0.5) * 2.0;

    float room = max(1.0, drawDepth - 10.0);
    // 3-tap spatial smooth matching cava_bars.frag for softer neighbor flow
    float dp = 1.0 / slotCount;
    float pPrev = abs(clamp(p - dp, 0.0, 1.0) - 0.5) * 2.0;
    float pNext = abs(clamp(p + dp, 0.0, 1.0) - 0.5) * 2.0;
    float smoothLv = curveLevel(pPrev) * 0.2 + curveLevel(folded) * 0.6 + curveLevel(pNext) * 0.2;
    float smoothPk = curvePeak(pPrev) * 0.2 + curvePeak(folded) * 0.6 + curvePeak(pNext) * 0.2;
    float level = smoothLv * edgeTaper;
    float peakVal = max(smoothPk, smoothLv) * edgeTaper;

    float barH = max(barWidth, level * room * 0.94);
    float capY = peakVal * room * 0.94 + 5.0;
    float capHalfH = 1.5;

    float halfW = barWidth * 0.5;
    float lx = abs(relAlong - slotCenter);

    // Smooth capsule-top bar SDF matching cava_bars.frag
    float r = min(min(max(0.0, ubuf.rounding), halfW), barH * 0.5);
    float barMask = roundedBarMask(vec2(lx, fromEdge), halfW, barH, r);

    // Smooth pill-shaped floating cap SDF above bar when peak is active
    float capMask = 0.0;
    if (peakVal > 0.02 && capY > barH + capHalfH + 1.0) {
        vec2 qd = abs(vec2(lx, fromEdge - capY)) - vec2(halfW, capHalfH);
        float dCap = length(max(qd, vec2(0.0))) + min(max(qd.x, qd.y), 0.0);
        capMask = 1.0 - smoothstep(-0.5, 0.5, dCap);
    }

    if (barMask <= 0.0 && capMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float beat = clamp(ubuf.beatEnergy, 0.0, 1.0);
    float rawIntensity = clamp(barH / max(room, 1.0), 0.0, 1.0);

    // Match cava_bars.frag color curve: deeply dark at rest, bright primary & accent on gain
    float heightMask = smoothstep(0.18, 0.78, rawIntensity);
    float waveMask = clamp(heightMask + beat * 0.35 * smoothstep(0.12, 0.65, rawIntensity), 0.0, 1.0);
    vec3 barRgb = mix(ubuf.colorMain.rgb, ubuf.colorAlt.rgb, waveMask);
    float accentMix = smoothstep(0.50, 0.96, rawIntensity) * (0.45 + 0.55 * beat);
    barRgb = mix(barRgb, ubuf.colorAccent.rgb, accentMix);

    vec3 capRgb = mix(ubuf.colorAlt.rgb, ubuf.colorAccent.rgb, smoothstep(0.40, 0.90, peakVal) * (0.45 + 0.55 * beat));

    float barA = barMask * ubuf.colorMain.a;
    float capA = capMask * 0.92;
    float outA = max(barA, capA) * ubuf.qt_Opacity;
    vec3 outRgb = mix(barRgb, capRgb, capMask);

    fragColor = vec4(outRgb * outA, outA);
}
