#version 450

// Loupe Magnifier: samples screen texture around cursor, applies zoom,
// subtle pixel grid, reticle, and circular clip with outer ring.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float loupeRadius;
    float zoomFactor;
    float ringWidth;
    vec2 screenResolution;
    vec2 cursorPos;
    vec4 primaryColor;
    vec4 reticleColor;
    vec4 outlineColor;
} ubuf;

layout(binding = 1) uniform sampler2D sourceTex;

void main() {
    float diameter = ubuf.loupeRadius * 2.0;
    vec2 fragPx = qt_TexCoord0 * diameter;
    vec2 center = vec2(ubuf.loupeRadius);
    float dist = length(fragPx - center);

    float aa = max(fwidth(dist), 0.001);
    float outerMask = 1.0 - smoothstep(ubuf.loupeRadius - aa, ubuf.loupeRadius, dist);
    if (outerMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 screenOffsetPx = (fragPx - center) / max(ubuf.zoomFactor, 1.0);
    vec2 screenPosPx = ubuf.cursorPos + screenOffsetPx;
    vec2 sampledPixelPx = floor(screenPosPx);
    vec2 sampleTexCoord = (sampledPixelPx + vec2(0.5)) / max(ubuf.screenResolution, vec2(1.0));
    vec4 pixelColor = texture(sourceTex, clamp(sampleTexCoord, vec2(0.0), vec2(1.0)));

    vec2 centerPixelPx = floor(ubuf.cursorPos);
    bool isCenterPixel = (sampledPixelPx == centerPixelPx);

    vec2 fractPx = fract(screenPosPx);
    float gridDist = min(min(fractPx.x, 1.0 - fractPx.x), min(fractPx.y, 1.0 - fractPx.y));
    float gridLine = smoothstep(0.06, 0.01, gridDist);

    float reticleBorder = 0.0;
    if (isCenterPixel) {
        reticleBorder = smoothstep(0.12, 0.02, gridDist);
    }

    float distAxis = min(abs(fragPx.x - center.x), abs(fragPx.y - center.y));
    float crosshair = smoothstep(0.75, 0.0, distAxis);

    vec3 rgb = pixelColor.rgb;
    rgb = mix(rgb, ubuf.outlineColor.rgb, gridLine * 0.18);
    rgb = mix(rgb, ubuf.primaryColor.rgb, crosshair * 0.35);
    if (reticleBorder > 0.0) {
        rgb = mix(rgb, ubuf.reticleColor.rgb, reticleBorder);
    }

    float innerRadius = ubuf.loupeRadius - ubuf.ringWidth;
    float ringFactor = smoothstep(innerRadius - aa, innerRadius + aa, dist);
    rgb = mix(rgb, ubuf.primaryColor.rgb, ringFactor);

    float a = outerMask * ubuf.qt_Opacity;
    fragColor = vec4(rgb * a, a);
}
