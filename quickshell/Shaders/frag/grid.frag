#version 450

// Widget-canvas arrange grid: aspect-fitted edge-to-edge major cells, subtle
// minor subdivisions, major intersection cross-ticks, and precision center
// crosshair axes with ruler ticks and target reticle. Single GPU pass.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float widthPx;
    float heightPx;
    float majorCols;
    float majorRows;
    float subDivs;
    float reveal;
    float revealBand;
    float centerXActive;
    float centerYActive;
    vec4 lineCol;
    vec4 majorCol;
    vec4 centerCol;
} ubuf;

void main() {
    // Nebula left-to-right blueprint sweep in UV space
    float b = max(ubuf.revealBand, 0.01);
    float sweepT = clamp((ubuf.reveal * (1.0 + b) - qt_TexCoord0.x) / b, 0.0, 1.0);
    if (sweepT <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }
    float settle = clamp((sweepT - 0.45) / 0.55, 0.0, 1.0);
    float waveBoost = (1.0 - settle) * sweepT;

    vec2 sizePx = max(vec2(ubuf.widthPx, ubuf.heightPx), vec2(1.0));
    vec2 px = qt_TexCoord0 * sizePx;
    vec2 majorStep = sizePx / vec2(max(ubuf.majorCols, 1.0), max(ubuf.majorRows, 1.0));
    vec2 minorStep = majorStep / max(ubuf.subDivs, 1.0);

    // Subtle minor tile grid
    vec2 mf = fract(px / minorStep);
    vec2 minorDist = min(mf, 1.0 - mf) * minorStep;
    float minorMask = 1.0 - smoothstep(0.0, 1.25, min(minorDist.x, minorDist.y));

    // Major division lines + intersection cross-ticks
    vec2 Mf = fract(px / majorStep);
    vec2 majorDist = min(Mf, 1.0 - Mf) * majorStep;
    float majorMask = 1.0 - smoothstep(0.0, 1.35, min(majorDist.x, majorDist.y));

    float armLen = 5.5 + 2.5 * waveBoost;
    float tickH = (1.0 - smoothstep(0.0, 1.35, majorDist.y)) * (1.0 - smoothstep(armLen - 1.2, armLen, majorDist.x));
    float tickV = (1.0 - smoothstep(0.0, 1.35, majorDist.x)) * (1.0 - smoothstep(armLen - 1.2, armLen, majorDist.y));
    float tickMask = max(tickH, tickV);

    // Center crosshair axes + minor ruler ticks + precision target reticle
    vec2 centerPx = sizePx * 0.5;
    vec2 cDist = abs(px - centerPx);
    float r = length(px - centerPx);

    // Clear gap inside the target ring so lines break cleanly into the reticle
    float reticleGap = smoothstep(10.0, 15.0, r);
    float halfW = mix(0.85, 1.5, ubuf.centerXActive);
    float halfH = mix(0.85, 1.5, ubuf.centerYActive);
    float axisV = (1.0 - smoothstep(halfW - 0.5, halfW + 0.7, cDist.x)) * reticleGap;
    float axisH = (1.0 - smoothstep(halfH - 0.5, halfH + 0.7, cDist.y)) * reticleGap;
    float glowV = exp(-cDist.x * 0.22) * 0.35 * ubuf.centerXActive * reticleGap;
    float glowH = exp(-cDist.y * 0.22) * 0.35 * ubuf.centerYActive * reticleGap;

    // Small ruler ticks along the center axes at every minor cell
    float rulerFade = smoothstep(18.0, 26.0, r);
    float rulerTickV = (1.0 - smoothstep(0.0, 1.2, minorDist.x)) * (1.0 - smoothstep(3.0, 4.5, cDist.y)) * rulerFade;
    float rulerTickH = (1.0 - smoothstep(0.0, 1.2, minorDist.y)) * (1.0 - smoothstep(3.0, 4.5, cDist.x)) * rulerFade;

    // Center target ring + center dot
    float bothActive = ubuf.centerXActive * ubuf.centerYActive;
    float ringStroke = mix(1.3, 1.8, bothActive);
    float ringMask = 1.0 - smoothstep(ringStroke - 0.6, ringStroke + 0.8, abs(r - 12.0));
    float dotMask = 1.0 - smoothstep(2.2, 3.4, r);
    float reticleFill = (1.0 - smoothstep(10.5, 12.0, r)) * 0.22 * bothActive;

    float centerAxisAlpha = max(
        max(axisV * mix(0.55, 1.0, ubuf.centerXActive), glowV),
        max(axisH * mix(0.55, 1.0, ubuf.centerYActive), glowH)
    );
    float rulerAlpha = max(rulerTickV, rulerTickH) * 0.45;
    float reticleAlpha = max(max(ringMask * mix(0.75, 1.0, bothActive), dotMask * mix(0.85, 1.0, bothActive)), reticleFill);
    float centerMask = clamp(max(max(centerAxisAlpha, rulerAlpha), reticleAlpha), 0.0, 1.0);

    // Composite premultiplied layers: minor -> major -> ticks -> center crosshair
    vec4 minorCol = mix(ubuf.lineCol, ubuf.majorCol, waveBoost * 0.55);
    float minorA = clamp(minorCol.a * minorMask * sweepT * ubuf.qt_Opacity, 0.0, 1.0);
    vec4 minorPx = vec4(minorCol.rgb * minorA, minorA);

    float majorA = clamp(ubuf.majorCol.a * majorMask * sweepT * (1.0 + 0.35 * waveBoost) * ubuf.qt_Opacity, 0.0, 1.0);
    vec4 majorPx = vec4(ubuf.majorCol.rgb * majorA, majorA);

    float tickA = clamp(ubuf.centerCol.a * tickMask * 0.55 * sweepT * (1.0 + 0.4 * waveBoost) * ubuf.qt_Opacity, 0.0, 1.0);
    vec4 tickPx = vec4(ubuf.centerCol.rgb * tickA, tickA);

    float centerA = clamp(ubuf.centerCol.a * centerMask * sweepT * (1.0 + 0.25 * waveBoost) * ubuf.qt_Opacity, 0.0, 1.0);
    vec4 centerPxCol = vec4(ubuf.centerCol.rgb * centerA, centerA);

    vec4 outCol = minorPx;
    outCol = majorPx + outCol * (1.0 - majorPx.a);
    outCol = tickPx + outCol * (1.0 - tickPx.a);
    outCol = centerPxCol + outCol * (1.0 - centerPxCol.a);
    fragColor = clamp(outCol, 0.0, 1.0);
}
