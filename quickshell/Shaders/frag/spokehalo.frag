#version 450

// Radial audio halo (HomeVisualiser): capsule spokes around the disc,
// lengths driven by a 1-pixel level texture with left/right mirror mapping.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float innerRadius;
    float barWidth;
    float stubLength;
    float maxMagnitude;
    int spokeCount;
    int binCount;
    vec4 spokeColor;
} ubuf;

// 1-pixel-high level texture (one texel per bin, cava pipeline).
layout(binding = 1) uniform sampler2D dataTex;

void main() {
    vec2 c = vec2(ubuf.itemWidth, ubuf.itemHeight) * 0.5;
    vec2 p = qt_TexCoord0 * vec2(ubuf.itemWidth, ubuf.itemHeight) - c;
    float r = length(p);

    float capR = ubuf.barWidth * 0.5;
    float maxR = ubuf.innerRadius + ubuf.stubLength + ubuf.maxMagnitude + capR;
    if (r > maxR || r < ubuf.innerRadius - capR) {
        fragColor = vec4(0.0);
        return;
    }

    // Spoke 0 points up; angle increases clockwise (screen space, y down).
    float tau = 6.2831853;
    float theta = atan(p.y, p.x) + 1.5707963;
    float a = theta < 0.0 ? theta + tau : theta;
    float step = tau / float(ubuf.spokeCount);
    int idx = int(a / step);
    if (idx >= ubuf.spokeCount)
        idx = ubuf.spokeCount - 1;

    // Mirror fold: each spoke shares its level bin with its left/right twin.
    int twin = ubuf.spokeCount - 1 - idx;
    int m = idx < twin ? idx : twin;
    float level = texture(dataTex, vec2((float(m) + 0.5) / float(ubuf.binCount), 0.5)).r;

    // Capsule SDF in (radial, tangential) space around the nearest spoke axis.
    float barLen = ubuf.stubLength + level * ubuf.maxMagnitude;
    float spokeAngle = (float(idx) + 0.5) * step;
    float tangential = abs(a - spokeAngle) * r;
    float lo = ubuf.innerRadius + capR;
    float hi = ubuf.innerRadius + barLen - capR;
    float radial = r - clamp(r, lo, max(lo, hi));
    float d = length(vec2(radial, tangential)) - capR;

    float aa = max(fwidth(d), 0.001);
    float mask = 1.0 - smoothstep(-aa, aa, d);
    if (mask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    // spokeColor arrives premultiplied — scale the whole vec4, never .rgb by .a again
    fragColor = ubuf.spokeColor * (mask * ubuf.qt_Opacity);
}
