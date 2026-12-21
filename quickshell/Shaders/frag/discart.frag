#version 450

// Album art circle crop (HomeVisualiser): samples the art texture and
// clips it with an analytic circle SDF, anti-aliased at output resolution.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
} ubuf;

// Album art uploaded as a plain texture; the circular clip is procedural.
layout(binding = 1) uniform sampler2D artTex;

void main() {
    vec2 c = vec2(ubuf.itemWidth, ubuf.itemHeight) * 0.5;
    float d = length(qt_TexCoord0 * vec2(ubuf.itemWidth, ubuf.itemHeight) - c) - c.x;

    float aa = max(fwidth(d), 0.001);
    float mask = 1.0 - smoothstep(-aa, aa, d);
    if (mask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    fragColor = texture(artTex, qt_TexCoord0) * (mask * ubuf.qt_Opacity);
}
