#version 450

// Analytical SDF circular progress ring (BubbleProgressRing, MediaPlayer FilledRing & OutlineRing).
// Modes:
//   0: stroke arc (0..sweep) with round caps + full circular track
//   1: gapped outline ring (value arc inset by gapRad, remainder track inset by gapRad)
//   2: filled pie wedge (0..sweep) clockwise from 12 o'clock + full disc track

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float strokeWidth;
    float progress;
    float gapRad;
    int mode;
    vec4 ringColor;
    vec4 trackColor;
} ubuf;

const float PI = 3.14159265;
const float TAU = 6.28318530;

// Signed distance to a circular arc with round caps, starting at startA with length sweepA (clockwise from 12 o'clock).
float sdArc(vec2 p, float r, float halfW, float startA, float sweepA) {
    if (sweepA <= 0.001)
        return 1e5;
    if (sweepA >= TAU - 0.001)
        return abs(length(p) - r) - halfW;

    // Angle clockwise from 12 o'clock in [0, TAU)
    float a = atan(p.x, -p.y);
    if (a < 0.0)
        a += TAU;

    float rel = a - startA;
    if (rel < 0.0)
        rel += TAU;

    if (rel <= sweepA)
        return abs(length(p) - r) - halfW;

    // Distance to nearest round cap endpoint
    vec2 p0 = vec2(sin(startA), -cos(startA)) * r;
    float endA = startA + sweepA;
    vec2 p1 = vec2(sin(endA), -cos(endA)) * r;
    return min(length(p - p0), length(p - p1)) - halfW;
}

void main() {
    if (ubuf.qt_Opacity <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 size = vec2(ubuf.itemWidth, ubuf.itemHeight);
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float minDim = min(size.x, size.y);
    float halfW = max(0.5, ubuf.strokeWidth * 0.5);
    float r = max(1.0, minDim * 0.5 - halfW);
    float aa = 0.75;
    float prog = clamp(ubuf.progress, 0.0, 1.0);
    float sweep = prog * TAU;

    vec4 col = vec4(0.0);

    if (ubuf.mode == 2) {
        // Filled pie wedge clockwise from 12 o'clock
        float discR = minDim * 0.5;
        float dDisc = length(p) - discR;
        float discMask = 1.0 - smoothstep(-aa, aa, dDisc);
        if (discMask <= 0.0) {
            fragColor = vec4(0.0);
            return;
        }
        col = ubuf.trackColor * discMask;

        if (prog > 0.001) {
            float pieMask = 1.0;
            if (prog < 0.999) {
                // Signed distances to the 12 o'clock start ray and sweep end ray give symmetric AA across 0/TAU.
                vec2 nStart = vec2(1.0, 0.0);
                vec2 nEnd = vec2(-cos(sweep), -sin(sweep));
                float dStart = dot(p, nStart);
                float dEnd = dot(p, nEnd);
                float dWedge = sweep <= PI ? min(dStart, dEnd) : max(dStart, dEnd);
                pieMask = smoothstep(-aa, aa, dWedge);
            }
            float m = discMask * pieMask;
            col = ubuf.ringColor * m + col * (1.0 - ubuf.ringColor.a * m);
        }
    } else if (ubuf.mode == 1) {
        // Gapped outline ring: value arc + remainder track arc
        float valSweep = max(0.0, sweep - ubuf.gapRad * 2.0);
        float trkSweep = max(0.0, TAU - sweep - ubuf.gapRad * 2.0);

        float dTrk = sdArc(p, r, halfW, sweep + ubuf.gapRad, trkSweep);
        float trkMask = 1.0 - smoothstep(-aa, aa, dTrk);
        col = ubuf.trackColor * trkMask;

        float dVal = sdArc(p, r, halfW, ubuf.gapRad, valSweep);
        float valMask = 1.0 - smoothstep(-aa, aa, dVal);
        col = ubuf.ringColor * valMask + col * (1.0 - ubuf.ringColor.a * valMask);
    } else {
        // Standard progress ring: full circular track + value arc
        float dTrk = abs(length(p) - r) - halfW;
        float trkMask = 1.0 - smoothstep(-aa, aa, dTrk);
        col = ubuf.trackColor * trkMask;

        if (prog > 0.001) {
            float dVal = sdArc(p, r, halfW, 0.0, sweep);
            float valMask = 1.0 - smoothstep(-aa, aa, dVal);
            col = ubuf.ringColor * valMask + col * (1.0 - ubuf.ringColor.a * valMask);
        }
    }

    fragColor = col * ubuf.qt_Opacity;
}
