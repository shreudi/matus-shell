#version 450

// Radial audio halo (HomeVisualiser): capsule spokes around the disc,
// lengths driven by vec4 uniform bins (b0..b6, 4 bins each) with left/right mirror mapping.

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
    vec4 b0;
    vec4 b1;
    vec4 b2;
    vec4 b3;
    vec4 b4;
    vec4 b5;
    vec4 b6;
} ubuf;

float readBin(int idx) {
    int vecIdx = idx / 4;
    int comp = idx - vecIdx * 4;
    vec4 v = vec4(0.0);
    if (vecIdx == 0) v = ubuf.b0;
    else if (vecIdx == 1) v = ubuf.b1;
    else if (vecIdx == 2) v = ubuf.b2;
    else if (vecIdx == 3) v = ubuf.b3;
    else if (vecIdx == 4) v = ubuf.b4;
    else if (vecIdx == 5) v = ubuf.b5;
    else if (vecIdx == 6) v = ubuf.b6;
    return comp == 0 ? v.x : (comp == 1 ? v.y : (comp == 2 ? v.z : v.w));
}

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
    float level = readBin(m);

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
