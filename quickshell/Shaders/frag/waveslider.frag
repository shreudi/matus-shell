#version 450

// Media seek track (MatusWaveSlider): a wave-shaped band from the playhead
// cap to the end cap with an exact rounded forward edge. Pure SDF, no textures.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float capX;
    float endX;
    float filledWidth;
    float lineWidth;
    float amplitude;
    float k;
    float phase;
    float tcR;
    vec4 fillColor;
} ubuf;

float waveY(float x) {
    return ubuf.itemHeight * 0.5 + ubuf.amplitude * sin(ubuf.k * x + ubuf.phase);
}

float waveSlope(float x) {
    return ubuf.amplitude * ubuf.k * cos(ubuf.k * x + ubuf.phase);
}

void main() {
    if (ubuf.filledWidth <= 0.0 || ubuf.lineWidth <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float px = qt_TexCoord0.x * ubuf.itemWidth;
    float py = qt_TexCoord0.y * ubuf.itemHeight;
    float w = ubuf.lineWidth;
    float r = w * 0.5;
    float capX = ubuf.capX;
    float endX = ubuf.endX;

    // Left Cap Tangent Space Math (mirror of the right cap): cut perpendicular
    // to the wave at capX so the cap circle meets the band edge-to-edge — a
    // vertical cut would pinch the joint on slopes (band is r·√(1+s²) tall)
    float s_cap = waveSlope(capX);
    float theta_c = atan(s_cap);
    vec2 relC = vec2(px - capX, py - waveY(capX));

    // Tangent space (u1 = forward/back, v1 = up/down relative to the wave)
    float u1 = dot(relC, vec2(cos(theta_c), sin(theta_c)));
    float v1 = dot(relC, vec2(-sin(theta_c), cos(theta_c)));

    // Left Cap: full circle centered on the wave point (rotation-invariant)
    float d_left = length(vec2(u1, v1)) - r;

    // Right Cap Tangent Space Math
    float s_end = waveSlope(endX);
    float theta = atan(s_end);
    vec2 rel = vec2(px - endX, py - waveY(endX));

    // Transform to local tangent space (u2 = forward/back, v2 = up/down relative to wave)
    float u2 = dot(rel, vec2(cos(theta), sin(theta)));
    float v2 = dot(rel, vec2(-sin(theta), cos(theta)));

    // Exact SDF for the morphing rounded corner facing forward
    float tcR = clamp(ubuf.tcR, 1.0, r);
    float d_right = length(vec2(u2, max(abs(v2) - (r - tcR), 0.0))) - tcR;

    // Main Wave Band clipped between the perpendicular cuts at both caps
    float yCurve = waveY(px);
    float s = waveSlope(px);
    float dy = py - yCurve;
    float d_band = abs(dy) / sqrt(1.0 + s * s) - r;
    float d_band_clipped = max(d_band, max(-u1, u2));

    // Combine Shapes continuously (union = min)
    float d;
    if (endX <= capX) {
        // Track is too short for a band, just draw the left dot
        d = d_left;
    } else {
        d = min(min(d_band_clipped, d_right), d_left);
    }

    // Anti-aliasing and fill
    float aa = max(fwidth(d), 0.001);
    float cov = (1.0 - smoothstep(-aa, aa, d)) * ubuf.qt_Opacity;

    if (cov <= 0.0) {
        fragColor = vec4(0.0);
    } else {
        fragColor = ubuf.fillColor * cov;
    }
}
