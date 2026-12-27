#version 450

// LiquidGlass: exact port of iNiR's single-pass SDF-clipped refractive lens shader.
// Samples a mipmapped wallpaper backdrop with a 13-tap golden-angle spiral blur,
// Snell bevel refraction, RGB chromatic dispersion, center dome bulge, readability
// luminance compression, adaptive clash veil, 1-bit IGN dither, and directional specular rim.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // xy: surface size; z: one device pixel in item units; w: bevel width (px).
    vec4 box;
    // Corner radii: top-left, top-right, bottom-right, bottom-left.
    vec4 radii;
    // x: depth (throw px); y: 1 - 1 / ior; z: dispersion; w: dome bulge.
    vec4 lens;
    // Glass tint rgb (not premultiplied); a: base veil opacity.
    vec4 tone;
    // All-around subtle glass hairline rgb (not premultiplied); a: effective hairline strength.
    vec4 rim;
    // Top-lit specular highlight rgb (not premultiplied); a: effective specular strength.
    vec4 sheen;
    // Bottom glass thickness lip rgb (not premultiplied); a: effective lip strength.
    vec4 edgeLip;
    // x: rim width (device px multiplier).
    vec4 edgeGlass;
    // xy: surface origin on screen; zw: screen size.
    vec4 place;
    // x: 1 when backdrop is ready; y: blur sigma (item units); zw: texture size (px).
    vec4 back;
    // x: adaptive clash veil; y: 1 when surface carries text; z: 1 on light theme.
    vec4 read;
} u;

layout(binding = 1) uniform sampler2D behind;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float plate(vec2 d, vec2 half_, vec4 r) {
    float k = d.x < 0.0 ? (d.y < 0.0 ? r.x : r.w) : (d.y < 0.0 ? r.y : r.z);
    k = min(k, min(half_.x, half_.y));
    vec2 q = abs(d) - half_ + k;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - k;
}

vec2 plateNormal(vec2 d, vec2 half_, vec4 r) {
    float k = d.x < 0.0 ? (d.y < 0.0 ? r.x : r.w) : (d.y < 0.0 ? r.y : r.z);
    k = min(k, min(half_.x, half_.y));
    vec2 q = abs(d) - half_ + k;
    vec2 g = q.x > 0.0 && q.y > 0.0 ? q : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    return g / max(length(g), 1e-6) * vec2(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0);
}

// Mirror past screen edges so rims touching an edge still bend wallpaper content.
vec2 sceneUv(vec2 p) {
    vec2 screen = max(u.place.zw, vec2(1.0));
    vec2 fit = max(u.back.zw, vec2(1.0));
    vec2 cover = fit * max(screen.x / fit.x, screen.y / fit.y);
    vec2 at = (u.place.xy + p - 0.5 * screen) / cover + 0.5;
    return 1.0 - abs(1.0 - mod(at, 2.0));
}

float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec2 size = max(u.box.xy, vec2(1.0));
    vec2 half_ = 0.5 * size;
    vec2 at = qt_TexCoord0 * size;
    vec2 p = at - half_;
    float px = max(u.box.z, 1e-3);
    float edge = plate(p, half_, u.radii);
    float cover = clamp(0.5 - edge / px, 0.0, 1.0);
    if (cover <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 glass = vec4(u.tone.rgb, 1.0) * u.tone.a;
    if (u.back.x > 0.5) {
        float bevel = max(min(u.box.w, min(half_.x, half_.y)), 1e-3);
        float thick = u.lens.x * bevel / max(u.box.w, 1e-3);
        float t = max(-edge, 0.0) / bevel;
        float rise = 1.0 - clamp(t, 0.0, 1.0);
        float tangent = rise * inversesqrt(max(1.0 - rise * rise, 4e-6));
        float throw_ = min(tangent * u.lens.y, 1.0) * rise * rise * thick;
        vec2 inv = 1.0 / max(half_, vec2(1.0));
        vec2 q = p * inv;
        vec2 g = q * q * q * inv;
        vec2 bend = -p * u.lens.w + g / max(length(g), 1e-6) * throw_;

        float perTexel = max(u.back.z / max(u.place.z, 1.0), u.back.w / max(u.place.w, 1.0));
        float sigma = max(u.back.y, 0.0);
        float level = max(0.0, log2(max(1.2 * sigma * perTexel, 1.0)));
        // Sample a higher mip where compression packs many pixels into one to avoid streaking.
        float packed_ = (tangent * u.lens.y < 1.0 ? u.lens.y * (rise * rise * pow(max(1.0 - rise * rise, 4e-3), -1.5) + 2.0 * rise * tangent)
            : 2.0 * rise) * thick / bevel;
        level = max(level, clamp(log2(max(2.0 * packed_ * perTexel, 1.0)), 0.0, 5.0));
        float apart = u.lens.z / (1.0 + 0.5 * packed_);
        bool split = length(bend) * apart > 0.6 * px;

        vec3 sum = vec3(0.0);
        float weights = 0.0;
        const int TAPS = 13;
        int taps = sigma > 0.25 ? TAPS : 1;
        for (int i = 0; i < taps; ++i) {
            float f = float(i) / float(TAPS);
            float a = float(i) * 2.39996323;
            float w = exp(-2.2 * f);
            vec2 o = at + vec2(cos(a), sin(a)) * sqrt(f) * 2.1 * sigma;
            vec3 tap = textureLod(behind, sceneUv(o + bend), level).rgb;
            if (split) {
                tap.r = textureLod(behind, sceneUv(o + bend * (1.0 - apart)), level).r;
                tap.b = textureLod(behind, sceneUv(o + bend * (1.0 + apart)), level).b;
            }
            sum += tap * w;
            weights += w;
        }
        vec3 seen = sum / weights;

        // Preserve hue under text while softly clamping extreme luminance for contrast.
        if (u.read.y > 0.5) {
            float light = u.read.z;
            vec3 dark = mix(seen, 1.0 - seen, light);
            float luma = dot(dark, LUMA);
            float knee = mix(0.22, 0.16, light);
            float room = mix(0.24, 0.20, light);
            float held = luma <= knee ? luma : knee + room * (1.0 - exp((knee - luma) / room));
            held = mix(held, luma, 0.45 * rise * rise);
            dark *= held / max(luma, 1e-4);
            seen = mix(dark, 1.0 - dark, light);
        }

        float clash = clamp(abs(dot(seen, LUMA) - dot(u.tone.rgb, LUMA)) * 2.0 - 0.35, 0.0, 1.0);
        float veil = min(u.tone.a * (1.0 + u.read.x * clash), max(u.tone.a, 0.76));
        glass = vec4(mix(seen, u.tone.rgb, veil) + (ign(gl_FragCoord.xy) - 0.5) / 255.0, 1.0);
    }

    float depth = max(0.0, -edge);
    float rimWidth = max(1.0, u.edgeGlass.x) * px;
    float ring = 1.0 - smoothstep(rimWidth - 0.5 * px, rimWidth + 0.5 * px, depth);
    vec2 n = plateNormal(p, half_, u.radii);
    float up = clamp(-n.y, 0.0, 1.0);
    float down = clamp(n.y, 0.0, 1.0);
    float topSpec = smoothstep(0.0, 1.0, up) * (0.45 + 0.55 * up);
    float botLip = smoothstep(0.0, 1.0, down) * (0.45 + 0.55 * down);

    // Composite hairline, top-lit specular, and bottom thickness lip before applying coverage for crisp AA edges.
    float baseA = ring * u.rim.a;
    glass = vec4(u.rim.rgb * baseA, baseA) + glass * (1.0 - baseA);
    float specA = ring * u.sheen.a * topSpec;
    glass = vec4(u.sheen.rgb * specA, specA) + glass * (1.0 - specA);
    float lipA = ring * u.edgeLip.a * botLip;
    glass = vec4(u.edgeLip.rgb * lipA, lipA) + glass * (1.0 - lipA);
    fragColor = glass * cover * u.qt_Opacity;
}
