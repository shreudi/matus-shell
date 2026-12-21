#version 450

// Ambient edge glow visualiser style (BackgroundVisualiser): audio-reactive
// glow breathing inward from any of the four screen edges (0: bottom, 1: top,
// 2: left, 3: right). Defaults baked in: heightScale 0.40, spread 0.80,
// glow 0.35.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    int barCount;
    int edge;
    float beatEnergy;
    float brightness;
    vec4 colorPrimary;
    vec4 colorSecondary;
    vec4 colorAccent;
} ubuf;

layout(binding = 1) uniform sampler2D dataTex;

const float HEIGHT_SCALE = 0.40;
const float SPREAD = 0.80;
const float GLOW = 0.35;

float sampleData(int i) {
    int n = ubuf.barCount;
    int ci = (i < 0) ? 0 : ((i >= n) ? (n - 1) : i);
    float u = (float(ci) + 0.5) / float(n > 0 ? n : 1);
    return texture(dataTex, vec2(u, 0.5)).r;
}

float sampleSmooth(float uFreq) {
    int top = ubuf.barCount > 1 ? ubuf.barCount - 1 : 0;
    float fIdx = clamp(uFreq, 0.0, 1.0) * float(top);
    int i0 = int(floor(fIdx));
    int i1 = (i0 + 1 > top) ? top : (i0 + 1);
    float f = fract(fIdx);
    return mix(sampleData(i0), sampleData(i1), smoothstep(0.0, 1.0, f));
}

// Tritone gradient across primary/secondary/accent
vec3 evalGradient(float uFreq, float hNorm) {
    float t = clamp(mix(uFreq, hNorm, 0.35), 0.0, 1.0);
    return t < 0.5 ? mix(ubuf.colorPrimary.rgb, ubuf.colorSecondary.rgb, t * 2.0) : mix(ubuf.colorSecondary.rgb, ubuf.colorAccent.rgb, (t - 0.5) * 2.0);
}

void main() {
    float w = ubuf.itemWidth;
    float h = ubuf.itemHeight;
    if (ubuf.qt_Opacity <= 0.001 || ubuf.barCount <= 0 || w <= 0.0 || h <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    bool vertical = (ubuf.edge >= 2);
    float uFreq = vertical ? qt_TexCoord0.y : qt_TexCoord0.x;
    float distFromEdge;
    if (ubuf.edge == 0) {
        distFromEdge = h - qt_TexCoord0.y * h;
    } else if (ubuf.edge == 1) {
        distFromEdge = qt_TexCoord0.y * h;
    } else if (ubuf.edge == 2) {
        distFromEdge = qt_TexCoord0.x * w;
    } else {
        distFromEdge = w - qt_TexCoord0.x * w;
    }

    float edgeSpan = vertical ? w : h;
    float normDist = distFromEdge / max(edgeSpan * HEIGHT_SCALE * SPREAD, 1.0);

    // Beyond normDist 4.5, exp(-normDist * 1.7) * 1.35 < 0.0006 (< 0.15/255 in 8-bit)
    if (normDist > 4.5) {
        fragColor = vec4(0.0);
        return;
    }

    float energy = sampleSmooth(uFreq);

    float intensity = exp(-normDist * (2.6 - 0.9 * energy)) * (0.28 + 0.72 * energy + 0.35 * ubuf.beatEnergy);
    intensity *= (0.75 + 0.5 * GLOW);
    intensity += exp(-normDist * 6.0) * energy * 0.25;

    float baseA = max(ubuf.colorPrimary.a, max(ubuf.colorSecondary.a, ubuf.colorAccent.a));
    // Clamp brightness-scaled alpha so premultiplied rgb never exceeds alpha
    float outAlpha = min(1.0, clamp(intensity * baseA, 0.0, 1.0) * ubuf.brightness);
    vec3 col = evalGradient(uFreq, clamp(1.0 - normDist, 0.0, 1.0));

    fragColor = vec4(col * outAlpha, outAlpha) * ubuf.qt_Opacity;
}
