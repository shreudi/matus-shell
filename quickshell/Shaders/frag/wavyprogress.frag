#version 450

// Material 3 Expressive Wavy Circular Progress Ring
// Renders an anti-aliased sinusoidal polar arc with smoothly tapered rounded
// end caps and complementary track on the GPU via Signed Distance Fields (SDF).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float thickness;
    float radius;
    float startAngle;
    float sweepAngle;
    float gapAngle;
    float amplitude;
    float frequency;
    float phase;
    float showTrack;
    float showStop;
    float pad0;
    float pad1;
    vec4 indicatorColor;
    vec4 trackColor;
    vec4 stopColor;
} ubuf;

const float PI = 3.14159265358979323846;
const float TWO_PI = 6.28318530717958647692;

void main() {
    if (ubuf.itemWidth <= 0.0 || ubuf.itemHeight <= 0.0 || ubuf.thickness <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 center = vec2(ubuf.itemWidth * 0.5, ubuf.itemHeight * 0.5);
    vec2 p = qt_TexCoord0 * vec2(ubuf.itemWidth, ubuf.itemHeight) - center;
    float r = length(p);

    if (r <= 0.0001) {
        fragColor = vec4(0.0);
        return;
    }

    float theta = atan(p.y, p.x);

    // Normalize angle relative to startAngle in range [0, TWO_PI)
    float angle = mod(theta - ubuf.startAngle, TWO_PI);
    if (angle < 0.0)
        angle += TWO_PI;

    float halfThick = ubuf.thickness * 0.5;

    // --- Active Wavy Stroke Math ---
    float thetaA0 = ubuf.gapAngle;
    float thetaA1 = max(thetaA0, ubuf.sweepAngle - ubuf.gapAngle);
    float activeSweep = thetaA1 - thetaA0;

    float dActive = 1e6;

    if (activeSweep > 0.0 && ubuf.sweepAngle > 0.02) {
        if (ubuf.sweepAngle >= TWO_PI - 0.01) {
            // Full 360 circle: seamless wave loop
            float rWave = ubuf.radius + ubuf.amplitude * sin(ubuf.frequency * angle - ubuf.phase);
            float s = (ubuf.amplitude * ubuf.frequency * cos(ubuf.frequency * angle - ubuf.phase)) / max(ubuf.radius, 1.0);
            dActive = abs(r - rWave) / sqrt(1.0 + s * s) - halfThick;
        } else {
            // Partial arc: smoothly taper wave amplitude to caps
            float u = clamp((angle - thetaA0) / activeSweep, 0.0, 1.0);
            float env = sqrt(sin(u * PI));
            float localAmp = ubuf.amplitude * env;

            float rWave = ubuf.radius + localAmp * sin(ubuf.frequency * angle - ubuf.phase);
            float s = (localAmp * ubuf.frequency * cos(ubuf.frequency * angle - ubuf.phase)) / max(ubuf.radius, 1.0);
            float dWave = abs(r - rWave) / sqrt(1.0 + s * s) - halfThick;

            // Start cap at radius R0
            float thStart = ubuf.startAngle + thetaA0;
            vec2 cStart = vec2(ubuf.radius * cos(thStart), ubuf.radius * sin(thStart));
            float dStart = length(p - cStart) - halfThick;

            // End cap at radius R0
            float thEnd = ubuf.startAngle + thetaA1;
            vec2 cEnd = vec2(ubuf.radius * cos(thEnd), ubuf.radius * sin(thEnd));
            float dEnd = length(p - cEnd) - halfThick;

            if (angle >= thetaA0 && angle <= thetaA1) {
                dActive = min(dWave, min(dStart, dEnd));
            } else {
                dActive = min(dStart, dEnd);
            }
        }
    }

    // --- Inactive Track Math ---
    float dTrack = 1e6;
    float dStop = 1e6;
    float trackSweep = 0.0;

    if (ubuf.showTrack > 0.5 && ubuf.sweepAngle < (TWO_PI - 2.0 * ubuf.gapAngle)) {
        float thetaT0 = ubuf.sweepAngle + ubuf.gapAngle;
        float thetaT1 = TWO_PI - ubuf.gapAngle;
        trackSweep = thetaT1 - thetaT0;

        if (trackSweep > 0.0) {
            float dCircle = abs(r - ubuf.radius) - halfThick;

            float thT0 = ubuf.startAngle + thetaT0;
            vec2 cT0 = vec2(ubuf.radius * cos(thT0), ubuf.radius * sin(thT0));
            float dT0 = length(p - cT0) - halfThick;

            float thT1 = ubuf.startAngle + thetaT1;
            vec2 cT1 = vec2(ubuf.radius * cos(thT1), ubuf.radius * sin(thT1));
            float dT1 = length(p - cT1) - halfThick;

            if (angle >= thetaT0 && angle <= thetaT1) {
                dTrack = min(dCircle, min(dT0, dT1));
            } else {
                dTrack = min(dT0, dT1);
            }

            if (ubuf.showStop > 0.5 && ubuf.sweepAngle > 0.01) {
                dStop = dT1;
            }
        }
    }

    // --- Anti-Aliasing & Color Blending ---
    vec4 result = vec4(0.0);

    // Track
    if (ubuf.showTrack > 0.5 && trackSweep > 0.0) {
        float aaT = max(fwidth(dTrack), 0.001);
        float covT = 1.0 - smoothstep(-aaT, aaT, dTrack);
        if (covT > 0.0) {
            result = ubuf.trackColor * covT;
        }
    }

    // Stop Dot
    if (ubuf.showStop > 0.5 && dStop < 1e5) {
        float aaS = max(fwidth(dStop), 0.001);
        float covS = 1.0 - smoothstep(-aaS, aaS, dStop);
        if (covS > 0.0) {
            vec4 colS = ubuf.stopColor * covS;
            result = colS + result * (1.0 - colS.a);
        }
    }

    // Active Wavy Stroke
    if (dActive < 1e5) {
        float aaA = max(fwidth(dActive), 0.001);
        float covA = 1.0 - smoothstep(-aaA, aaA, dActive);
        if (covA > 0.0) {
            vec4 colA = ubuf.indicatorColor * covA;
            result = colA + result * (1.0 - colA.a);
        }
    }

    fragColor = result * ubuf.qt_Opacity;
}
