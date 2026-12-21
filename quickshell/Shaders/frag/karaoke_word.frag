#version 450

// Sweeps a karaoke highlight across a word's glyphs with a subtle leading-edge shimmer.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float feather;
    float glowBoost;
    float rtl;
    vec4 activeColor;
    vec4 unsungColor;
    vec4 glowColor;
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 tex = texture(source, qt_TexCoord0);
    float a = tex.a;
    if (a <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float x = mix(qt_TexCoord0.x, 1.0 - qt_TexCoord0.x, ubuf.rtl);
    float f = clamp(ubuf.feather, 0.02, 0.35);
    float p = clamp(ubuf.progress, 0.0, 1.0);
    float edge = mix(-f, 1.0 + f, p);
    float fill = 1.0 - smoothstep(edge - f, edge + f, x);

    float distToEdge = abs(x - edge);
    float leadGlow = exp(-pow(distToEdge / max(f * 1.15, 0.04), 2.0)) * ubuf.glowBoost * sin(p * 3.14159265);

    vec4 baseCol = mix(ubuf.unsungColor, ubuf.activeColor, fill);
    float maskAlpha = clamp(a * ubuf.qt_Opacity, 0.0, 1.0);
    vec4 basePremul = baseCol * maskAlpha;
    vec3 glowPremul = ubuf.glowColor.rgb * (leadGlow * 0.45 * maskAlpha);
    float outAlpha = clamp(basePremul.a, 0.0, 1.0);

    fragColor = vec4(clamp(basePremul.rgb + glowPremul, 0.0, outAlpha), outAlpha);
}
