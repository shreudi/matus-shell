#version 450

// Sinusoidal wavy divider line rendered via SDF (vertical or horizontal).
// Continuously animated phase drives the wave along the divider.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float thickness;
    float amplitude;
    float frequency;
    float phase;
    float horizontal;
    vec4 lineColor;
} ubuf;

const float TWO_PI = 6.28318530717958647692;

void main() {
    float px = qt_TexCoord0.x * ubuf.itemWidth;
    float py = qt_TexCoord0.y * ubuf.itemHeight;

    // Wave travels along one axis; distance is measured across the other
    bool horiz = ubuf.horizontal > 0.5;
    float along = horiz ? px : py;
    float across = horiz ? py : px;
    float len = horiz ? ubuf.itemWidth : ubuf.itemHeight;
    float acrossLen = horiz ? ubuf.itemHeight : ubuf.itemWidth;

    float cx = acrossLen * 0.5;

    // Sinusoidal center line at this along-position
    float waveX = cx + ubuf.amplitude * sin(ubuf.frequency * (along / len) * TWO_PI + ubuf.phase);
    float slope = ubuf.amplitude * ubuf.frequency * TWO_PI / max(len, 1.0) * cos(ubuf.frequency * (along / len) * TWO_PI + ubuf.phase);

    // SDF distance to the wave curve, corrected for slope
    float d = abs(across - waveX) / sqrt(1.0 + slope * slope) - ubuf.thickness * 0.5;

    float aa = max(fwidth(d), 0.001);
    float cov = (1.0 - smoothstep(-aa, aa, d)) * ubuf.qt_Opacity;

    fragColor = ubuf.lineColor * cov;
}
