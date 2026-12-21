#version 450

// Press ripple (MatusRipple): a soft expanding disc clipped to the host
// item's per-corner rounded rect (radial gradient stops 0.0/0.3 solid,
// 0.5 transparent as fractions of item width = 2 * radius, i.e. solid core
// to 0.6 * radius, feathered to the edge). Pure SDF, no textures.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float widthPx;
    float heightPx;
    float radiusTL;
    float radiusTR;
    float radiusBL;
    float radiusBR;
    float rippleCenterX;
    float rippleCenterY;
    float rippleRadius;
    float rippleOpacity;
    float offsetX;
    float offsetY;
    float parentWidth;
    float parentHeight;
    vec4 rippleCol;
} ubuf;

float sdRoundRect(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - (b - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    if (ubuf.rippleOpacity <= 0.0 || ubuf.rippleRadius <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = qt_TexCoord0 * vec2(ubuf.widthPx, ubuf.heightPx) + vec2(ubuf.offsetX, ubuf.offsetY);

    float t = length(px - vec2(ubuf.rippleCenterX, ubuf.rippleCenterY)) / ubuf.rippleRadius;
    if (t >= 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    // Linear ramp matching radial GradientStop interpolation.
    float circleMask = clamp((1.0 - t) / 0.4, 0.0, 1.0);

    // Per-corner rounded-rect mask: pick the radius by quadrant. The quadrant
    // sample is a good approximation of the true variable-radius SDF while
    // adjacent radii sums stay well below the rect width (true for the row
    // family: track radius + large radius << row width).
    float rrMask = 1.0;
    if (ubuf.radiusTL > 0.0 || ubuf.radiusTR > 0.0 || ubuf.radiusBL > 0.0 || ubuf.radiusBR > 0.0) {
        vec2 halfSize = vec2(ubuf.parentWidth, ubuf.parentHeight) * 0.5;
        vec2 p = px - halfSize;
        float r = p.x < 0.0 ? (p.y < 0.0 ? ubuf.radiusTL : ubuf.radiusBL)
                            : (p.y < 0.0 ? ubuf.radiusTR : ubuf.radiusBR);
        r = clamp(r, 0.0, min(halfSize.x, halfSize.y));
        float rrD = sdRoundRect(p, halfSize, r);
        float aaRR = max(fwidth(rrD), 0.001);
        rrMask = 1.0 - smoothstep(-aaRR, aaRR, rrD);
    }

    if (rrMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float a = ubuf.rippleCol.a * ubuf.rippleOpacity * circleMask * rrMask * ubuf.qt_Opacity;
    fragColor = vec4(ubuf.rippleCol.rgb * a, a);
}
