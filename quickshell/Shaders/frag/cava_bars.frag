#version 450

// Capsule-top frequency bars visualiser (BackgroundVisualiser): slim centered
// bars interpolated linearly from the 1px cava data texture with a 3-tap
// spatial smoothing kernel and intensity-mapped color. Anchored to any of the
// four screen edges (0: bottom, 1: top, 2: left, 3: right).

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

float sampleBar(int i) {
    int n = ubuf.barCount;
    int ci = (i < 0) ? 0 : ((i >= n) ? (n - 1) : i);
    float u = (float(ci) + 0.5) / float(n > 0 ? n : 1);
    return texture(dataTex, vec2(u, 0.5)).r;
}

float sampleLinear(float pos) {
    int n = ubuf.barCount;
    if (n <= 1) return sampleBar(0);
    float clamped = clamp(pos, 0.0, float(n - 1));
    int i0 = int(floor(clamped));
    int i1 = (i0 + 1 >= n) ? (n - 1) : (i0 + 1);
    float f = clamped - float(i0);
    return mix(sampleBar(i0), sampleBar(i1), f);
}

float sampleSlot(float slotIdx, float slotCount) {
    int n = ubuf.barCount;
    float denom = max(1.0, slotCount - 1.0);
    float progress = clamp(slotIdx / denom, 0.0, 1.0);
    return sampleLinear(progress * float(n > 1 ? n - 1 : 0));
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

    float barWidth = 4.0;
    float clampedPeak = clamp(ubuf.maxLevel, 0.0, 1.0);
    if (along < 0.0 || along > drawSpan || fromEdge < 0.0 || fromEdge > max(barWidth, clampedPeak * drawDepth) + 1.5) {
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

    // 3-tap spatial smoothing kernel [0.2, 0.6, 0.2] matching reference BarsVisualizer
    float p = sampleSlot(max(0.0, slotIdxF - 1.0), slotCount);
    float c = sampleSlot(slotIdxF, slotCount);
    float nx = sampleSlot(min(slotCount - 1.0, slotIdxF + 1.0), slotCount);
    float level = clamp(p * 0.2 + c * 0.6 + nx * 0.2, 0.0, 1.0);

    float barH = max(barWidth, level * drawDepth);
    if (fromEdge > barH + 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    float halfW = barWidth * 0.5;
    float r = min(min(max(0.0, ubuf.rounding), halfW), barH * 0.5);

    vec2 pt = vec2(abs(relAlong - slotCenter), fromEdge);
    float dist = max(pt.x - halfW, max(pt.y - barH, -pt.y));
    if (r > 0.0 && pt.x > (halfW - r) && pt.y > (barH - r)) {
        dist = length(pt - vec2(halfW - r, barH - r)) - r;
    }

    float barMask = 1.0 - smoothstep(-0.5, 0.5, dist);
    if (barMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float rawIntensity = clamp(barH / max(drawDepth, 0.001), 0.0, 1.0);
    // Keep resting/low bars deeply dark; light up brightly into primary and accent only on gain
    float beat = clamp(ubuf.beatEnergy, 0.0, 1.0);
    float heightMask = smoothstep(0.18, 0.78, rawIntensity);
    float waveMask = clamp(heightMask + beat * 0.35 * smoothstep(0.12, 0.65, rawIntensity), 0.0, 1.0);
    vec3 rgb = mix(ubuf.colorMain.rgb, ubuf.colorAlt.rgb, waveMask);
    float accentMix = smoothstep(0.50, 0.96, rawIntensity) * (0.45 + 0.55 * beat);
    rgb = mix(rgb, ubuf.colorAccent.rgb, accentMix);

    float alpha = barMask * ubuf.colorMain.a * ubuf.qt_Opacity;
    fragColor = vec4(rgb * alpha, alpha);
}
