#version 450

// Lockscreen unlock ripple: GPU-accelerated fluid wavefront and microscopic
// sparkle dust

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float widthPx;
    float heightPx;
    float centerX;
    float centerY;
    float progress;
    float maxRadius;
    vec4 rippleColor;
} ubuf;

// High quality, non-periodic 2D-to-2D hash (Dave Hoskins)
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(443.897, 441.423, 437.195));
    p3 += dot(p3, p3.yzx + 19.19);
    return fract((p3.xx + p3.yz) * p3.zy);
}

void main() {
    if (ubuf.progress <= 0.0 || ubuf.progress >= 1.0 || ubuf.maxRadius <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = qt_TexCoord0 * vec2(ubuf.widthPx, ubuf.heightPx);
    vec2 center = vec2(ubuf.centerX, ubuf.centerY);
    vec2 diff = px - center;
    float dist = length(diff);

    float currentRadius = ubuf.maxRadius * ubuf.progress;
    if (currentRadius <= 0.0 || dist > currentRadius + 12.0) {
        fragColor = vec4(0.0);
        return;
    }

    float normDist = dist / currentRadius;
    float invProgress = 1.0 - ubuf.progress;

    // --- 1. Gradial Gradient Profile ---
    // 0.00 - 0.80: 0.10 (soft filled interior)
    // 0.80 - 0.95: 0.10 -> 0.13 (wavefront crest peak)
    // 0.95 - 1.00: 0.13 -> 0.00 (outer edge falloff)
    // > 1.00: 0.0
    float waveAlpha = 0.0;
    if (normDist <= 0.80) {
        waveAlpha = 0.10;
    } else if (normDist <= 0.95) {
        float t = (normDist - 0.80) / 0.15;
        waveAlpha = mix(0.10, 0.13, smoothstep(0.0, 1.0, t));
    } else if (normDist <= 1.00) {
        float t = (normDist - 0.95) / 0.05;
        waveAlpha = mix(0.13, 0.0, smoothstep(0.0, 1.0, t));
    }

    // Smooth sub-pixel edge anti-aliasing at the wavefront perimeter
    float edgeAA = smoothstep(currentRadius + 1.0, currentRadius - 1.0, dist);
    waveAlpha *= edgeAA;

    // Global fade over lifetime
    float waveIntensity = waveAlpha * invProgress;

    // --- 2. Wavefront Crest Microscopic Sparkle Particles ---
    // ~320 microscopic wavefront particles:
    // Active when progress < 0.95, centered along r = currentRadius * 0.96 with ±0.06 variance.
    float sparkle = 0.0;
    float crestZone = max(20.0, currentRadius * 0.06);
    float distToCrestCenter = abs(dist - currentRadius * 0.96);

    if (distToCrestCenter < crestZone && ubuf.progress < 0.95 && currentRadius > 10.0) {
        // Microscopic particle grid: 12px cells
        const float cellSize = 12.0;
        vec2 gridPos = px / cellSize;
        vec2 baseCell = floor(gridPos);

        for (int y = -1; y <= 1; ++y) {
            for (int x = -1; x <= 1; ++x) {
                vec2 cell = baseCell + vec2(float(x), float(y));
                vec2 pRand = hash22(cell);

                // Probability gate: gives uniform, organic particle density across the screen
                if (pRand.x > 0.40) {
                    vec2 partOffset = vec2(fract(pRand.x * 17.31), fract(pRand.y * 23.71));
                    vec2 partPx = (cell + partOffset) * cellSize;
                    vec2 partDiff = partPx - center;
                    float partDist = length(partDiff);

                    // Check if this particle is in the active crest band
                    float pDistDiff = partDist - currentRadius * 0.96;
                    if (abs(pDistDiff) < crestZone) {
                        float crestEnv = exp(-3.0 * (pDistDiff * pDistDiff) / (crestZone * crestZone));
                        float dToPart = length(px - partPx);

                        // Particle size (0.3px to 1.0px radius)
                        float pSize = 0.35 + 0.65 * fract(pRand.x * 31.41);
                        float pShape = 1.0 - smoothstep(max(0.05, pSize - 0.35), pSize + 0.75, dToPart);

                        // Twinkle sparkle phase & life
                        float twinkle = sin(pRand.y * 50.0 + ubuf.progress * 36.0) * 0.5 + 0.5;
                        twinkle = pow(twinkle, 2.0);

                        // Particle alpha: max 0.35 * life
                        sparkle += pShape * crestEnv * (0.2 + 0.8 * twinkle) * 0.35;
                    }
                }
            }
        }
    }

    float sparkleIntensity = sparkle * invProgress;
    float totalAlpha = clamp(waveIntensity + sparkleIntensity, 0.0, 1.0) * ubuf.qt_Opacity * ubuf.rippleColor.a;

    if (totalAlpha <= 0.0005) {
        fragColor = vec4(0.0);
        return;
    }

    // Color: base ripple color + luminous white crest/sparkle highlight
    vec3 col = ubuf.rippleColor.rgb;
    // Add bright highlight to sparkles and wavefront crest
    vec3 highlight = vec3(1.0) * (sparkleIntensity * 1.5 + max(0.0, normDist - 0.85) * 0.12 * invProgress);
    col = clamp(col + highlight, 0.0, 1.0) * totalAlpha;

    fragColor = vec4(col, totalAlpha);
}
