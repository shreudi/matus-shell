#version 450

// Northern-lights ambient edge glow visualiser (BackgroundVisualiser): two soft
// drifting light curtains with subtle vertical shimmer rays rising from any of
// the four screen edges (0: bottom, 1: top, 2: left, 3: right). Dark and moody
// at rest; stretches taller and blooms into primary/accent hues on gain & beats.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    int barCount;
    int edge;
    float time;
    float beatEnergy;
    float brightness;
    vec4 colorPrimary;
    vec4 colorSecondary;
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

float sampleData(int i) {
    int n = ubuf.barCount;
    if (n > 64) n = 64;
    int ci = (i < 0) ? 0 : ((i >= n) ? (n - 1) : i);
    return readBin(ci);
}

float sampleSmooth(float uFreq) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    float fIdx = clamp(uFreq, 0.0, 1.0) * float(top);
    int i0 = int(floor(fIdx));
    int i1 = (i0 + 1 > top) ? top : (i0 + 1);
    float f = fract(fIdx);
    return mix(sampleData(i0), sampleData(i1), smoothstep(0.0, 1.0, f));
}

// 5-tap spatial blur so the curtains flow smoothly with no per-bin stripes
float sampleBlurred(float uFreq) {
    float stepU = 1.0 / float(ubuf.barCount > 1 ? ubuf.barCount : 1);
    return (
        sampleSmooth(uFreq - stepU * 2.0)
        + 2.0 * sampleSmooth(uFreq - stepU)
        + 3.0 * sampleSmooth(uFreq)
        + 2.0 * sampleSmooth(uFreq + stepU)
        + sampleSmooth(uFreq + stepU * 2.0)
    ) / 9.0;
}

float hash1(float n) {
    return fract(sin(n) * 43758.546875);
}

float rayNoise(float x) {
    float i = floor(x);
    float f = fract(x);
    return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void main() {
    float w = ubuf.itemWidth;
    float h = ubuf.itemHeight;
    if (ubuf.qt_Opacity <= 0.001 || ubuf.barCount <= 0 || w <= 0.0 || h <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    bool vertical = (ubuf.edge >= 2);
    float uFreq = vertical ? qt_TexCoord0.y : qt_TexCoord0.x;
    float distFromEdge;
    if (ubuf.edge == 0) {
        distFromEdge = h - qt_TexCoord0.y * h;
    } else if (ubuf.edge == 1) {
        distFromEdge = qt_TexCoord0.y * h;
    } else if (ubuf.edge == 2) {
        distFromEdge = qt_TexCoord0.x * w;
    } else {
        distFromEdge = w - qt_TexCoord0.x * w;
    }

    float edgeSpan = vertical ? w : h;
    float maxReach = max(edgeSpan * 0.42, 1.0);
    float yNorm = distFromEdge / maxReach;

    if (yNorm > 1.35) {
        fragColor = vec4(0.0);
        return;
    }

    float beat = clamp(ubuf.beatEnergy, 0.0, 1.0);
    float localEnergy = sampleBlurred(uFreq);
    // Wide multi-tap average across the spectrum so curtains spread evenly across the whole edge
    float avgEnergy = (
        sampleBlurred(0.12)
        + sampleBlurred(0.32)
        + sampleBlurred(0.50)
        + sampleBlurred(0.68)
        + sampleBlurred(0.88)
    ) * 0.20;
    float wideEnergy = mix(localEnergy, sampleBlurred(clamp(uFreq * 0.8 + 0.1, 0.0, 1.0)), 0.35);
    float energy = clamp(mix(avgEnergy, wideEnergy, 0.55) + beat * 0.16, 0.0, 1.0);
    float gainMask = smoothstep(0.05, 0.72, energy);

    vec3 outRgb = vec3(0.0);
    float totalAlpha = 0.0;

    // Two drifting northern-light curtains (no hard ribbon edges)
    for (int i = 0; i < 2; i++) {
        float l = float(i);
        float phase = ubuf.time * (0.28 + 0.12 * l) + l * 2.3;
        float sway = 0.5 + 0.5 * sin(uFreq * (4.2 + 1.8 * l) + phase) * cos(uFreq * (2.1 + l) - phase * 0.6);

        // Curtain height stretches evenly across the edge on audio gain & bass hits
        float reach = 0.28 + 0.12 * l + 0.10 * sway + 0.38 * gainMask + 0.16 * beat;
        float yRel = yNorm / max(reach, 0.05);

        // Soft vertical aurora shimmer streaks
        float r1 = rayNoise(uFreq * (26.0 + 10.0 * l) + ubuf.time * (0.22 + 0.08 * l) + l * 13.7);
        float r2 = rayNoise(uFreq * (52.0 + 14.0 * l) - ubuf.time * (0.14 + 0.05 * l) + l * 7.3);
        float rays = 0.68 + 0.32 * (r1 * 0.65 + r2 * 0.35);

        // Soft luminous envelope: bright near edge, silky exponential fade upward
        float envelope = exp(-yRel * (1.85 - 0.35 * gainMask)) * smoothstep(1.25, 0.15, yRel);
        float edgeLift = exp(-yNorm * 4.8) * (0.18 + 0.55 * gainMask);

        float layerWeight = (i == 0) ? 1.0 : 0.72;
        float alpha = (envelope * (0.10 + 0.72 * gainMask + 0.22 * beat) * rays + edgeLift * 0.55) * layerWeight;
        alpha = clamp(alpha, 0.0, 0.85);

        // Dark moody base when quiet -> saturated primary mid -> vivid accent upper aurora
        float heightGrad = clamp(yRel * 0.85 + l * 0.22, 0.0, 1.0);
        vec3 baseCol = mix(ubuf.colorPrimary.rgb, ubuf.colorSecondary.rgb, smoothstep(0.06, 0.62, gainMask + heightGrad * 0.28));
        float accentMix = clamp(heightGrad * (0.35 + 0.65 * gainMask) + beat * 0.25 * (1.0 - yRel * 0.5), 0.0, 1.0);
        vec3 layerCol = mix(baseCol, ubuf.colorAccent.rgb, accentMix * 0.72);
        // Push chroma so northern-light curtains read vividly in the chosen palette role
        float luma = dot(layerCol, vec3(0.299, 0.587, 0.114));
        layerCol = clamp(mix(vec3(luma), layerCol, 1.45), 0.0, 1.0);

        // Clean premultiplied source-over blend (no rgb > a compositor flares)
        outRgb = layerCol * alpha + outRgb * (1.0 - alpha);
        totalAlpha = alpha + totalAlpha * (1.0 - alpha);
    }

    // Soft top taper so curtains melt seamlessly into the wallpaper
    float topFade = smoothstep(1.25, 0.45, yNorm);
    float baseA = max(ubuf.colorPrimary.a, ubuf.colorSecondary.a);
    float finalAlpha = clamp(totalAlpha * topFade * baseA * ubuf.brightness, 0.0, 0.92);
    vec3 finalRgb = (totalAlpha > 0.001) ? (outRgb / totalAlpha) : vec3(0.0);

    fragColor = vec4(finalRgb * finalAlpha, finalAlpha) * ubuf.qt_Opacity;
}
