#version 450

// Liquid level inside an M3 expressive shape (SystemMonitor's LiquidShape):
// backdrop tint + animated wave surface, clipped by the shape silhouette
// uploaded as a mask texture. QML color uniforms arrive premultiplied.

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
    float waves;
    vec4 colorWave;
    vec4 colorBackdrop;
} ubuf;

// Shape silhouette (alpha mask) rendered offscreen by the QML side.
layout(binding = 1) uniform sampler2D maskTex;

void main() {
    float mask = texture(maskTex, qt_TexCoord0).a;
    if (mask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float px = qt_TexCoord0.x * ubuf.itemWidth;
    float py = qt_TexCoord0.y * ubuf.itemHeight;

    float level = clamp(ubuf.fill, 0.0, 1.0);
    float yMid = (1.0 - level) * ubuf.itemHeight;
    float waveFreq = ubuf.waves > 0.0 ? ubuf.waves : 1.0;
    float waveY = yMid + ubuf.amplitude * sin((px / max(ubuf.itemWidth, 1.0)) * 6.2831853 * waveFreq + ubuf.phase);

    float aa = max(fwidth(py), 0.001);
    float below = 1.0 - smoothstep(-aa, aa, waveY - py);

    // QML color uniforms arrive premultiplied; mixing them directly is a
    // seam-free over-composite, and ×coverage keeps the output premultiplied.
    fragColor = mix(ubuf.colorBackdrop, ubuf.colorWave, below) * (mask * ubuf.qt_Opacity);
}
