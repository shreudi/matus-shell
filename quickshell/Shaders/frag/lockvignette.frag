#version 450

// Lockscreen cinematic radial vignette (GPU shader replacement for 2D CPU canvas).
// One fullscreen pass: smooth radial falloff from center to corners.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 vignetteColor;
    float innerRadius;
    float maxAlpha;
} ubuf;

void main() {
    // Distance from center normalized so corners are 1.0
    vec2 p = qt_TexCoord0 - vec2(0.5);
    float dist = length(p) / 0.70710678;

    float t = clamp((dist - ubuf.innerRadius) / max(0.001, (1.0 - ubuf.innerRadius)), 0.0, 1.0);
    float falloff = t * t * (3.0 - 2.0 * t);

    float a = falloff * ubuf.maxAlpha * ubuf.vignetteColor.a * ubuf.qt_Opacity;
    fragColor = vec4(ubuf.vignetteColor.rgb * a, a);
}
