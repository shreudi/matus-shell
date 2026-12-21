#version 450

// Snip overlay dim: fills everything OUTSIDE a rounded selection cutout with
// the scrim color. One fullscreen fragment pass; the cutout rect arrives as
// uniforms so mouse-move drags update nothing but scalar values.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float widthPx;
    float heightPx;
    float selX;
    float selY;
    float selW;
    float selH;
    float selRadius;
    vec4 dimCol;
} ubuf;

float sdRoundRect(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - (b - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    // No live selection: dim the whole surface uniformly.
    float mask = 1.0;
    if (ubuf.selW > 0.0 && ubuf.selH > 0.0) {
        vec2 px = qt_TexCoord0 * vec2(ubuf.widthPx, ubuf.heightPx);
        vec2 halfSize = vec2(ubuf.selW, ubuf.selH) * 0.5;
        vec2 center = vec2(ubuf.selX, ubuf.selY) + halfSize;
        float r = clamp(ubuf.selRadius, 0.0, min(halfSize.x, halfSize.y));
        float d = sdRoundRect(px - center, halfSize, r);
        float aa = max(fwidth(d), 0.001);
        // Inside the cutout (d < 0) -> no dim; outside -> full dim.
        mask = smoothstep(-aa, aa, d);
    }

    float a = ubuf.dimCol.a * ubuf.qt_Opacity * mask;
    fragColor = vec4(ubuf.dimCol.rgb * a, a);
}
