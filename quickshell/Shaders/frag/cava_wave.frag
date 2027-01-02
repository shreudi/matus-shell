#version 450

// Audio frequency visualiser (BackgroundVisualiser): two wave styles —
// outlined wave (1) and pure wave (2) — anchored to any of
// the four screen edges (0: bottom, 1: top, 2: left, 3: right). Bar levels
// arrive as a 1-pixel-high data texture, one texel per bar; curves are
// splined on GPU.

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
    float waveGlow;
    vec4 colorMain;
    vec4 colorAlt;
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

float sampleBar(int i) {
    int n = ubuf.barCount;
    if (n > 64) n = 64;
    int ci = (i < 0) ? 0 : ((i >= n) ? (n - 1) : i);
    return readBin(ci);
}

float catmullRom(float u) {
    int i1 = int(floor(u));
    float t = u - float(i1);
    float p0 = sampleBar(i1 - 1);
    float p1 = sampleBar(i1);
    float p2 = sampleBar(i1 + 1);
    float p3 = sampleBar(i1 + 2);

    float a = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3;
    float b = p0 - 2.5 * p1 + 2.0 * p2 - 0.5 * p3;
    float c = -0.5 * p0 + 0.5 * p2;
    float d = p1;
    return ((a * t + b) * t + c) * t + d;
}

float quadraticSpline(float u) {
    int n = ubuf.barCount;
    if (n < 2) return sampleBar(0);
    if (u <= 0.0) return sampleBar(0);
    if (u >= float(n - 1)) return sampleBar(n - 1);

    if (u < 0.5) {
        float t = u * 2.0;
        float p0 = sampleBar(0);
        float p1 = sampleBar(1);
        return (1.0 - 0.5 * t * t) * p0 + (0.5 * t * t) * p1;
    }

    if (u > float(n - 1) - 0.5) {
        float t = (float(n - 1) - u) * 2.0;
        float pLast = sampleBar(n - 1);
        float pPrev = sampleBar(n - 2);
        return (1.0 - 0.5 * t * t) * pLast + (0.5 * t * t) * pPrev;
    }

    int k = int(floor(u + 0.5));
    float t = u - float(k) + 0.5;
    float p0 = sampleBar(k - 1);
    float p1 = sampleBar(k);
    float p2 = sampleBar(k + 1);
    return 0.5 * (1.0 - t) * (1.0 - t) * p0 + (0.5 + t - t * t) * p1 + 0.5 * t * t * p2;
}

vec3 saturateRgb(vec3 c, float amount) {
    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
    return clamp(mix(vec3(luma), c, amount), 0.0, 1.0);
}

void main() {
    int n = ubuf.barCount;
    if (n < 1 || ubuf.qt_Opacity <= 0.001 || ubuf.maxLevel <= 0.001) {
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

    if (along < 0.0 || along > drawSpan || fromEdge < 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float clampedPeak = clamp(ubuf.maxLevel, 0.0, 1.0);

    if (ubuf.styleMode == 1) {
        // Style 1: Wave Outlined with optional soft crest glow
        bool glowOn = ubuf.waveGlow > 0.5;
        if (fromEdge > clampedPeak * drawDepth * 1.15 + (glowOn ? 24.0 : 4.0)) {
            fragColor = vec4(0.0);
            return;
        }

        float step = n > 1 ? drawSpan / float(n - 1) : 0.0;
        float u = step > 0.0 ? clamp(along / step, 0.0, float(n - 1)) : 0.0;
        float curveVal = clamp(catmullRom(u), 0.0, 1.0) * drawDepth;

        float uPrev = step > 0.0 ? clamp((along - 0.5) / step, 0.0, float(n - 1)) : 0.0;
        float uNext = step > 0.0 ? clamp((along + 0.5) / step, 0.0, float(n - 1)) : 0.0;
        float slope = abs(clamp(catmullRom(uNext), 0.0, 1.0) - clamp(catmullRom(uPrev), 0.0, 1.0)) * drawDepth;
        float hyp = sqrt(1.0 + slope * slope);

        float dist = fromEdge - curveVal;
        float perp = dist / hyp;
        float absPerp = abs(perp);
        float aa = 0.75 * hyp;
        float edgeFade = smoothstep(-1.0, 1.0, fromEdge);
        float fillMask = (1.0 - smoothstep(-aa, aa, dist)) * edgeFade;

        float gradT = clamp(fromEdge / max(drawDepth, 0.001), 0.0, 1.0);
        vec4 waveColor = mix(ubuf.colorMain, ubuf.colorAlt, gradT);

        vec3 rawAlt = ubuf.colorAlt.a > 0.001 ? clamp(ubuf.colorAlt.rgb / ubuf.colorAlt.a, 0.0, 1.0) : vec3(0.0);
        vec3 strokeRgb = saturateRgb(rawAlt, 1.35);

        if (!glowOn) {
            float strokeMask = 1.0 - smoothstep(1.0, 3.0, absPerp);
            float fillAlpha = fillMask * waveColor.a * 0.7;
            float strokeAlpha = strokeMask * min(1.0, ubuf.colorAlt.a * 1.35);
            float alpha = max(fillAlpha, strokeAlpha) * ubuf.qt_Opacity;
            vec3 rgb = mix(waveColor.rgb, strokeRgb, strokeMask);
            fragColor = vec4(rgb * alpha, alpha);
            return;
        }

        // Soft premultiplied crest glow (keeps rgb <= a to avoid compositor flares)
        float strokeMask = (1.0 - smoothstep(0.9, 2.6, absPerp)) * edgeFade;
        float innerGlow = exp(-absPerp / 6.0) * 0.40 * edgeFade;
        float outerGlow = exp(-absPerp / 12.0) * 0.10 * edgeFade;
        float glowAlpha = clamp(innerGlow + outerGlow, 0.0, 0.68) * ubuf.colorAlt.a;

        vec3 glowRgb = saturateRgb(rawAlt, 1.2);
        float fillAlpha = fillMask * waveColor.a * 0.68;
        float strokeAlpha = strokeMask * min(1.0, ubuf.colorAlt.a * 1.35);

        vec4 col = vec4(waveColor.rgb * fillAlpha, fillAlpha);
        col = vec4(glowRgb * glowAlpha, glowAlpha) + col * (1.0 - glowAlpha);
        col = vec4(strokeRgb * strokeAlpha, strokeAlpha) + col * (1.0 - strokeAlpha);
        fragColor = col * ubuf.qt_Opacity;
    } else {
        // Style 2: Pure Wave
        float maxShadowY = clampedPeak * drawDepth * 1.05 + min(10.0, clampedPeak * 20.0) + 2.0;
        if (fromEdge > maxShadowY) {
            fragColor = vec4(0.0);
            return;
        }

        float step = n > 1 ? drawSpan / float(n - 1) : 0.0;

        float uMain = step > 0.0 ? clamp(along / step, 0.0, float(n - 1)) : 0.0;
        float hMain = clamp(quadraticSpline(uMain), 0.0, 1.0) * drawDepth;

        float uPrev = step > 0.0 ? clamp((along - 0.5) / step, 0.0, float(n - 1)) : 0.0;
        float uNext = step > 0.0 ? clamp((along + 0.5) / step, 0.0, float(n - 1)) : 0.0;
        float slope = abs(clamp(quadraticSpline(uNext), 0.0, 1.0) - clamp(quadraticSpline(uPrev), 0.0, 1.0)) * drawDepth;
        float aa = 0.75 * sqrt(1.0 + slope * slope);

        float distMain = fromEdge - hMain;
        float maskMain = (1.0 - smoothstep(-aa, aa, distMain)) * smoothstep(-1.0, 1.0, fromEdge);

        float xShadow = max(0.0, along - 12.0);
        float uShadow = step > 0.0 ? clamp(xShadow / step, 0.0, float(n - 1)) : 0.0;
        float rawShadow = clamp(quadraticSpline(uShadow), 0.0, 1.0);
        float hShadow = (rawShadow * drawDepth * 1.05) + min(10.0, rawShadow * 20.0);
        float distShadow = fromEdge - hShadow;
        float maskShadow = (1.0 - smoothstep(-aa, aa, distShadow)) * smoothstep(-1.0, 1.0, fromEdge);

        float gradT = clamp(fromEdge / max(drawDepth, 0.001), 0.0, 1.0);
        vec4 waveColor = mix(ubuf.colorMain, ubuf.colorAlt, gradT);
        vec4 colMain = vec4(waveColor.rgb * waveColor.a, waveColor.a) * maskMain;
        vec4 colShadow = vec4(ubuf.colorAlt.rgb * (ubuf.colorAlt.a * 0.4), ubuf.colorAlt.a * 0.4) * maskShadow;

        vec4 color = colMain + colShadow * (1.0 - colMain.a);
        fragColor = color * ubuf.qt_Opacity;
    }
}
