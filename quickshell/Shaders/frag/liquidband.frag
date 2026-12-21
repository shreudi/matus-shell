#version 450

// Liquid level inside a rounded rectangle (PowerProfile hero card band):
// animated wave surface masked by an in-shader rounded-rect SDF — no
// offscreen mask FBO needed. QML color uniforms arrive premultiplied.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float fill;
    float phase;
    float amplitude;
    float cornerRadius;
    vec4 colorWave;
} ubuf;

// Signed distance to a rounded rectangle centered in the item.
float roundedRectSDF(vec2 p, vec2 halfSize, float r) {
    vec2 d = abs(p) - halfSize + vec2(r);
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

void main() {
    vec2 px = qt_TexCoord0 * vec2(ubuf.itemWidth, ubuf.itemHeight);
    vec2 center = vec2(ubuf.itemWidth, ubuf.itemHeight) * 0.5;

    float mask = 1.0 - smoothstep(0.0, 1.0, roundedRectSDF(px - center, center, ubuf.cornerRadius));
    if (mask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float level = clamp(ubuf.fill, 0.0, 1.0);
    float levelX = px.x / max(ubuf.itemWidth, 1.0);
    float yMid = (1.0 - level) * ubuf.itemHeight;
    // Dual-harmonic surface: primary swell + a faster, softer ripple
    float waveY = yMid + ubuf.amplitude * sin(levelX * 6.2831853 + ubuf.phase)
                        + ubuf.amplitude * 0.45 * sin(levelX * 12.5663706 - ubuf.phase * 1.4);

    float aa = max(fwidth(px.y), 0.001);
    float below = 1.0 - smoothstep(-aa, aa, waveY - px.y);

    // Wave color only — the backdrop is the card wash beneath the effect.
    // ×coverage keeps the output premultiplied.
    fragColor = ubuf.colorWave * (below * mask * ubuf.qt_Opacity);
}
