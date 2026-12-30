#version 450

// Blob field: one pass over the union bbox of the shell chrome. Every connected
// silhouette (frame ring, bar, drawers, popouts, dock preview, sidebar, island)
// is a rounded box in a signed-distance field, smooth-unioned through selective
// joins: a shape melts only into what it declares (its join targets), never into
// the global union. Modelled on iRiS IrisField.frag.
//
// Shapes are one vec4 each (a ShaderEffect maps no uniform arrays): shapeN is
// (centre.x, centre.y, halfW, halfH) in window pixels, cornersN its per-corner
// radii (TL, TR, BR, BL), linkN how it meets the others: x the fuse depth of
// its joins, y/z its join targets (0 none, -1 the frame, n the shape at n - 1),
// w its material (0 connected chrome under the group fade, 1 float chrome that
// self-fades with blend.x).
//
// The frame is the complement of the window's inner rounded rectangle (four
// independent thicknesses, one inner radius): every pixel outside it is
// material, so a shape that reaches the edge fuses with it instead of sitting
// on it. Never subtract a body's interior from the union — the field draws
// under the opaque bodies, and a hole punched on close is not a morph.
//
// Held down like the template: no per-pixel body array, one bounded walk over
// the shapes, a far body rejected by two comparisons, one shader variant.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // The quad's position and size on the shell window, so shapes stay in window pixels.
    vec4 viewport;
    // x: default fuse depth (px). y: 1 while the frame is part of the field. z: outer card clip radius (>0 enables clip). w: the frame's inner corner radius.
    vec4 field;
    // Precomputed frame inner rect: xy = centre, zw = halfSize.
    vec4 frameBounds;
    // x: window width, y: window height, z: active dent count (0..3).
    vec4 screen;
    vec4 tint;
    // Float material's tint and self-fade alpha: connected-styled chrome on a float
    // bar paints surface at the float fade instead of the frame's connected surface.
    vec4 floatTint;
    // x: float material's self-fade alpha. y: 1 when float material blending is active.
    vec4 blend;
    // x: how many shapes the tables hold. y: how far past the silhouette anything draws, in pixels. z: the SDF smoothing in px. w: max per-shape fuse radius in px.
    vec4 extent;
    // x: shadow blur radius (px, <= 0 disables). y: shadow opacity.
    vec4 shadow;
    vec4 shadowColor;
    // x: inner border width (px, <= 0 disables). y: border opacity.
    vec4 border;
    vec4 borderColor;
    // Jelly slap dents on the band, up to three: xy centre (window px), z radius, w depth (px — positive dents the band inward, negative lets it bulge back out).
    vec4 dent0;
    vec4 dent1;
    vec4 dent2;
    // Anchor-local body dent: xy centre, z/w elliptical radii; target and depth follow.
    vec4 shapeDent;
    float shapeDentDepth;
    float shapeDentTarget;
    vec4 shape0;
    vec4 shape1;
    vec4 shape2;
    vec4 shape3;
    vec4 shape4;
    vec4 shape5;
    vec4 shape6;
    vec4 shape7;
    vec4 shape8;
    vec4 shape9;
    vec4 shape10;
    vec4 shape11;
    vec4 corners0;
    vec4 corners1;
    vec4 corners2;
    vec4 corners3;
    vec4 corners4;
    vec4 corners5;
    vec4 corners6;
    vec4 corners7;
    vec4 corners8;
    vec4 corners9;
    vec4 corners10;
    vec4 corners11;
    vec4 link0;
    vec4 link1;
    vec4 link2;
    vec4 link3;
    vec4 link4;
    vec4 link5;
    vec4 link6;
    vec4 link7;
    vec4 link8;
    vec4 link9;
    vec4 link10;
    vec4 link11;
    #ifdef FIELD_LIQUID
    // xy: window origin on screen; zw: screen size.
    vec4 scene;
    // x: bevel (px); y: depth (px); z: 1 - 1 / ior; w: dispersion.
    vec4 lens;
    // x: dome bulge; y: adaptive clash veil; z: glass tint opacity; w: 1 when backdrop is ready.
    vec4 dome;
    // Top-lit specular highlight color; a: effective specular strength.
    vec4 sheen;
    // All-around subtle glass hairline color; a: effective hairline strength.
    vec4 rim;
    // Bottom glass thickness lip color; a: effective lip strength.
    vec4 edgeLip;
    // x: rim width (device px multiplier); y: device px (item units).
    vec4 edgeGlass;
    #endif
} u;

#ifdef FIELD_LIQUID
layout(binding = 1) uniform sampler2D backdrop;
#endif

const float FAR = 1e8;

float roundedBox(vec2 p, vec2 centre, vec2 halfSize, float radius) {
    float r = min(radius, min(halfSize.x, halfSize.y));
    vec2 q = abs(p - centre) - (halfSize - r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// A shape has a radius per corner (upper left, upper right, lower right, lower left): each quadrant is
// read with its own corner's radius, which is that corner exactly; the straight runs read no radius.
float bodyBox(vec2 p, vec2 centre, vec2 halfSize, vec4 corners) {
    vec2 d = p - centre;
    float r = d.y < 0.0 ? (d.x < 0.0 ? corners.x : corners.y) : (d.x < 0.0 ? corners.w : corners.z);
    return roundedBox(p, centre, halfSize, r);
}

// Polynomial smooth minimum: the join is a fillet k pixels deep, which is what makes
// two bodies read as one that swelled rather than two that overlap.
float smoothUnion(float a, float b, float k) {
    if (k <= 0.001)
        return min(a, b);
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

vec4 shapeAt(int i) {
    if (i < 4)
        return i == 0 ? u.shape0 : i == 1 ? u.shape1 : i == 2 ? u.shape2 : u.shape3;
    if (i < 8)
        return i == 4 ? u.shape4 : i == 5 ? u.shape5 : i == 6 ? u.shape6 : u.shape7;
    return i == 8 ? u.shape8 : i == 9 ? u.shape9 : i == 10 ? u.shape10 : u.shape11;
}

vec4 cornersAt(int i) {
    if (i < 4)
        return i == 0 ? u.corners0 : i == 1 ? u.corners1 : i == 2 ? u.corners2 : u.corners3;
    if (i < 8)
        return i == 4 ? u.corners4 : i == 5 ? u.corners5 : i == 6 ? u.corners6 : u.corners7;
    return i == 8 ? u.corners8 : i == 9 ? u.corners9 : i == 10 ? u.corners10 : u.corners11;
}

vec4 linkAt(int i) {
    if (i < 4)
        return i == 0 ? u.link0 : i == 1 ? u.link1 : i == 2 ? u.link2 : u.link3;
    if (i < 8)
        return i == 4 ? u.link4 : i == 5 ? u.link5 : i == 6 ? u.link6 : u.link7;
    return i == 8 ? u.link8 : i == 9 ? u.link9 : i == 10 ? u.link10 : u.link11;
}

vec4 dentAt(int i) {
    return i == 0 ? u.dent0 : i == 1 ? u.dent1 : u.dent2;
}

float shapeDistance(int i, vec4 s, vec2 p) {
    float d = bodyBox(p, s.xy, s.zw, cornersAt(i));
    if (float(i) == u.shapeDentTarget && u.shapeDent.z > 0.0 && u.shapeDent.w > 0.0 && abs(u.shapeDentDepth) > 0.01) {
        vec2 normalized = (p - u.shapeDent.xy) / u.shapeDent.zw;
        float f = clamp(1.0 - length(normalized), 0.0, 1.0);
        d += u.shapeDentDepth * f * f * (3.0 - 2.0 * f);
    }
    return d;
}

// What a join names at p: the frame, or the shape at `name - 1`; FAR when it isn't there.
float joinedAt(float name, vec2 p, float frame) {
    if (name < -0.5)
        return frame;
    int j = int(name + 0.5) - 1;
    vec4 s = shapeAt(j);
    return s.z > 0.0 && s.w > 0.0 ? shapeDistance(j, s, p) : FAR * 10.0;
}

// A shape's say in the material blend, by how near it is: falls by e every
// `smoothing` px (u.extent.z, BlobField's smoothing), so one 60 px further off
// than the nearest is nothing.
float nearnessOf(float d) {
    return exp(-clamp(d, -700.0, 700.0) / max(u.extent.z, 1.0));
}

#ifdef FIELD_LIQUID
// Outward unit normal for a rounded box matching roundedBox().
vec2 boxOut(vec2 p, vec2 centre, vec2 halfSize, float radius) {
    vec2 d = p - centre;
    float r = min(radius, min(halfSize.x, halfSize.y));
    vec2 q = abs(d) - (halfSize - r);
    vec2 g = q.x > 0.0 && q.y > 0.0 ? q : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    return g / max(length(g), 1e-6) * vec2(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0);
}

vec2 bodyOut(vec2 p, vec4 s, vec4 corners) {
    vec2 d = p - s.xy;
    float r = d.y < 0.0 ? (d.x < 0.0 ? corners.x : corners.y) : (d.x < 0.0 ? corners.w : corners.z);
    return boxOut(p, s.xy, s.zw, r);
}

float bendWeight(float d) {
    return exp2(-max(d, 0.0) * 0.25);
}

vec3 seenAt(vec2 at, float level) {
    return textureLod(backdrop, 1.0 - abs(1.0 - mod(at, 2.0)), level).rgb;
}

float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

#define SEAM(C, H) { vec2 c_ = C; vec2 h_ = H; float d_ = roundedBox(p, c_, h_, 0.0); if (d_ < deeper) { deeper = d_; seamCentre = c_; seamHalf = h_; } }
#endif

// Exact Gaussian half-plane CDF: 0.5 * erfc(sDist / (sqrt(2) * sigma))
// via Abramowitz & Stegun 7.1.27 (matches MultiEffect Gaussian blur falloff).
float shadowGaussianCdf(float sDist, float sigma) {
    float sx = abs(sDist) / (1.41421356 * sigma);
    float sp = 1.0 + sx * (0.278393 + sx * (0.230389 + sx * (0.000972 + sx * 0.078108)));
    float sp2 = sp * sp;
    float halfErfc = 0.5 / (sp2 * sp2);
    return sDist < 0.0 ? (1.0 - halfErfc) : halfErfc;
}

void main() {
    vec2 p = u.viewport.xy + qt_TexCoord0 * max(u.viewport.zw, vec2(1.0));
    float united = FAR * 10.0;

    // The frame is the complement of the window's inner rounded rectangle, so the ring
    // and its concentric inner corners come out of the same formula the shapes use.
    // The complement has no outer boundary — it already covers every pixel outside the
    // hole, so a closing shape's stretch bulge past the inner edge is swallowed into
    // the band. The band never scales as a whole, but closing panels slap it locally:
    // see the dent pass below.
    float shadowMargin = (u.shadow.x > 0.0 && u.shadow.y > 0.0) ? u.shadow.x : 0.0;
    float frameDistance = FAR * 10.0;
    float shadowFrameDist = FAR * 10.0;
    float shadowUnited = FAR * 10.0;
    float shadowFillet = FAR * 10.0;
    float shadowFilletFade = 1.0;
    #ifdef FIELD_LIQUID
    vec2 frameOut = vec2(0.0);
    vec2 out_ = vec2(0.0, -1.0);
    float thick = 0.0;
    float thickWeight = 1e-5;
    vec2 swell = vec2(0.0);
    #endif
    if (u.field.y > 0.5) {
        // Jelly slap: a closing panel flattening into the band pushes it inward
        // at the junction (depth from the panel's own spring), then the spring's
        // settle wobble lets it back out — the dented edge springs like jelly.
        float dentOffset = 0.0;
        int dentCount = int(u.screen.z + 0.5);
        for (int i = 0; i < dentCount; ++i) {
            vec4 dent = dentAt(i);
            if (dent.z <= 0.0 || abs(dent.w) <= 0.01)
                continue;
            float f = clamp(1.0 - length(p - dent.xy) / dent.z, 0.0, 1.0);
            dentOffset += dent.w * f * f * (3.0 - 2.0 * f);
        }
        frameDistance = -roundedBox(p, u.frameBounds.xy, u.frameBounds.zw, u.field.w) + dentOffset;
        united = frameDistance;
        shadowFrameDist = frameDistance;
        #ifdef FIELD_LIQUID
        frameOut = -boxOut(p, u.frameBounds.xy, u.frameBounds.zw, u.field.w);
        out_ = frameOut;
        float w = bendWeight(frameDistance);
        float loX = u.frameBounds.x - u.frameBounds.z;
        float loY = u.frameBounds.y - u.frameBounds.w;
        float hiX = u.screen.x - (u.frameBounds.x + u.frameBounds.z);
        float hiY = u.screen.y - (u.frameBounds.y + u.frameBounds.w);
        float bandMax = max(max(loX, loY), max(hiX, hiY));
        thick += w * max(0.5 * bandMax, 1.0);
        thickWeight += w;
        #endif

        // Offscreen frame edges sit at -2 / screen+2 so connected drawers and islands can
        // fuse into them with smooth-union fillets, but an offscreen edge has no visible
        // pixels and must not bleed a shadow onto the screen.
        if (shadowMargin > 0.0) {
            float loX = u.frameBounds.x - u.frameBounds.z;
            float loY = u.frameBounds.y - u.frameBounds.w;
            float hiX = u.frameBounds.x + u.frameBounds.z;
            float hiY = u.frameBounds.y + u.frameBounds.w;
            if (loX < 0.0 || loY < 0.0 || hiX > u.screen.x || hiY > u.screen.y) {
                float sLoX = loX < 0.0 ? (-shadowMargin - 2.0) : loX;
                float sLoY = loY < 0.0 ? (-shadowMargin - 2.0) : loY;
                float sHiX = hiX > u.screen.x ? (u.screen.x + shadowMargin + 2.0) : hiX;
                float sHiY = hiY > u.screen.y ? (u.screen.y + shadowMargin + 2.0) : hiY;
                vec2 sCentre = vec2(sLoX + sHiX, sLoY + sHiY) * 0.5;
                vec2 sHalf = max(vec2(sHiX - sLoX, sHiY - sLoY) * 0.5, vec2(0.0));
                shadowFrameDist = -roundedBox(p, sCentre, sHalf, u.field.w) + dentOffset;
            }
        }
        shadowUnited = shadowFrameDist;
    }

    bool blendMaterials = u.blend.y > 0.5;
    float drawExtent = max(u.extent.y, shadowMargin);
    float shapeReach = max(u.extent.y, u.extent.w + 2.0);
    float matSum = 0.0;
    float nearSum = 0.0;
    // Nothing draws past drawExtent, and a shape's fillet can reach up to its fuse radius
    // (u.extent.w) + shadowMargin + outward shapeDent; when blending materials, nearness stops at 64.
    float outwardDent = max(0.0, -u.shapeDentDepth);
    float cull = max(shapeReach + shadowMargin + outwardDent, blendMaterials ? (u.extent.y + 64.0) : drawExtent);
    int count = int(u.extent.x + 0.5);
    for (int i = 0; i < count; ++i) {
        vec4 s = shapeAt(i);
        vec2 past = abs(p - s.xy) - s.zw;
        if (s.z <= 0.0 || s.w <= 0.0 || max(past.x, past.y) > cull)
            continue;
        vec4 link = linkAt(i);
        float d = shapeDistance(i, s, p);
        #ifdef FIELD_LIQUID
        vec2 bodyDir = vec2(0.0, -1.0);
        if (d < max(24.0, link.x + 2.0)) {
            bodyDir = bodyOut(p, s, cornersAt(i));
            if (d < united)
                out_ = bodyDir;
            float bw = bendWeight(d);
            thick += bw * min(s.z, s.w);
            swell += bw * (s.xy - p);
            thickWeight += bw;
        }
        #endif
        united = min(united, d);
        // Synthetic offscreen edge shapes (e.g. drawerEdge, islandEdge) stay in `united`
        // for smooth-union fillets, but have no visible pixels so they must not cast shadows.
        bool offscreen = (s.x + s.z <= 0.0) || (s.x - s.z >= u.screen.x)
                || (s.y + s.w <= 0.0) || (s.y - s.w >= u.screen.y);
        if (!offscreen)
            shadowUnited = min(shadowUnited, d);
        if (blendMaterials) {
            float w = nearnessOf(d);
            matSum += w * link.w;
            nearSum += w;
        }
        // The joins, each only between a shape and the one it declares. A smooth union is
        // never above the plain one, so the minimum adds the fillet there and nowhere else.
        float k = max(0.0, link.x);
        if (k > 0.001) {
            for (int n = 0; n < 2; ++n) {
                float name = n == 0 ? link.y : link.z;
                if (abs(name) < 0.5)
                    continue;
                if (name < -0.5 && abs(frameDistance - d) >= k)
                    continue;
                float other = joinedAt(name, p, frameDistance);
                if (other > FAR)
                    continue;
                #ifdef FIELD_LIQUID
                float jd = smoothUnion(other, d, k);
                if (jd < united) {
                    float h = clamp(0.5 + 0.5 * (other - d) / k, 0.0, 1.0);
                    vec2 otherDir = name < -0.5 ? frameOut : bodyOut(p, shapeAt(int(name + 0.5) - 1), cornersAt(int(name + 0.5) - 1));
                    out_ = mix(otherDir, bodyDir, h);
                }
                united = min(united, jd);
                #else
                united = min(united, smoothUnion(other, d, k));
                #endif
                if (shadowMargin > 0.0 && !offscreen) {
                    if (name < -0.5) {
                        shadowUnited = min(shadowUnited, smoothUnion(shadowFrameDist, d, k));
                    } else {
                        vec4 os = shapeAt(int(name - 0.5));
                        bool otherOffscreen = (os.x + os.z <= 0.0) || (os.x - os.z >= u.screen.x)
                                || (os.y + os.w <= 0.0) || (os.y - os.w >= u.screen.y);
                        float ojd = smoothUnion(other, d, k);
                        if (!otherOffscreen) {
                            shadowUnited = min(shadowUnited, ojd);
                        } else if (ojd < shadowFillet) {
                            // Track offscreen-edge fillets separately so their fade never dims
                            // adjacent real shapes. Fade across 1.15 * k (smooth-union fillet
                            // span) as the curve flares toward the screen edge.
                            shadowFillet = ojd;
                            shadowFilletFade = 1.0 - smoothstep(0.0, k * 1.15, d);
                        }
                    }
                }
            }
        }
    }

    if (u.field.z > 0.0) {
        float outerClip = roundedBox(p, u.screen.xy * 0.5, u.screen.xy * 0.5, u.field.z);
        united = max(united, outerClip);
        shadowUnited = max(shadowUnited, outerClip);
        shadowFillet = max(shadowFillet, outerClip);
    }

    // Derivatives at the top level, before the extent early-out: inside a branch that
    // differs between neighbours they are undefined.
    float aa = max(fwidth(united), 0.001);
    #ifdef FIELD_LIQUID
    vec2 dp = vec2(dFdx(p.x), dFdy(p.y));
    dp = vec2(abs(dp.x) > 1e-6 ? dp.x : 1.0, abs(dp.y) > 1e-6 ? dp.y : 1.0);
    vec2 unitedSlope = vec2(dFdx(united), dFdy(united)) / dp;
    #endif
    if (united > drawExtent) {
        fragColor = vec4(0.0);
        return;
    }

    float coverage = 1.0 - smoothstep(-aa, aa, united);
    float matFloat = (blendMaterials && nearSum > 0.0001) ? clamp(matSum / nearSum, 0.0, 1.0) : 0.0;
    #ifdef FIELD_LIQUID
    float inner = united;
    if (u.field.y > 0.5 && united < 0.0) {
        vec2 fLo = u.frameBounds.xy - u.frameBounds.zw;
        vec2 fHi = u.frameBounds.xy + u.frameBounds.zw;
        float deeper = united;
        vec2 seamCentre = p;
        vec2 seamHalf = vec2(1.0);
        float under = 32.0;
        for (int i = 0; i < count; ++i) {
            vec4 lk = linkAt(i);
            if (lk.y > -0.5 && lk.z > -0.5)
                continue;
            vec4 sh = shapeAt(i);
            if (sh.z <= 0.0 || sh.w <= 0.0)
                continue;
            vec2 a = sh.xy - sh.zw;
            vec2 b = sh.xy + sh.zw;
            vec4 cs = cornersAt(i);
            float r = max(max(cs.x, cs.y), max(cs.z, cs.w));
            float k = max(0.0, lk.x);
            float c = min(r, 0.25 * k + 1.5);
            float e = sqrt(max(0.0, r * r - (r - c) * (r - c)));
            vec2 run = min(sh.zw, sh.zw - r + e);
            if (sh.w > r + 0.5) {
                if (abs(a.x - fLo.x) < 3.0)
                    SEAM(vec2((fLo.x - under + a.x + r) * 0.5, sh.y), vec2((a.x + r - fLo.x + under) * 0.5, run.y));
                if (abs(b.x - fHi.x) < 3.0)
                    SEAM(vec2((b.x - r + fHi.x + under) * 0.5, sh.y), vec2((fHi.x + under - b.x + r) * 0.5, run.y));
            }
            if (sh.z > r + 0.5) {
                if (abs(a.y - fLo.y) < 3.0)
                    SEAM(vec2(sh.x, (fLo.y - under + a.y + r) * 0.5), vec2(run.x, (a.y + r - fLo.y + under) * 0.5));
                if (abs(b.y - fHi.y) < 3.0)
                    SEAM(vec2(sh.x, (b.y - r + fHi.y + under) * 0.5), vec2(run.x, (fHi.y + under - b.y + r) * 0.5));
            }
        }
        out_ = mix(out_, boxOut(p, seamCentre, seamHalf, 0.0), smoothstep(2.0, 5.0, united - deeper));
        inner = mix(united, deeper, smoothstep(2.0, 5.0, united - deeper));
    }
    vec3 paint = mix(u.tint.rgb, u.floatTint.rgb, matFloat);
    float srcAlpha = coverage;
    if (u.dome.w > 0.5 && coverage > 0.0) {
        vec2 sceneAt = clamp((p + u.scene.xy) / max(u.scene.zw, vec2(1.0)), 0.0, 1.0);
        float bevel = clamp(thick / thickWeight, 1.0, max(u.lens.x, 1.0));
        float depthHere = u.lens.y * bevel / max(u.lens.x, 1.0);
        float rise = 1.0 - clamp(max(-inner, 0.0) / bevel, 0.0, 1.0);
        float tangent = rise * inversesqrt(max(1.0 - rise * rise, 4e-6));
        float throw_ = min(tangent * u.lens.z, 1.0) * rise * rise * depthHere;
        vec2 bend = (swell / thickWeight * u.dome.x + out_ / max(length(out_), 1e-4) * throw_) / max(u.scene.zw, vec2(1.0));
        float packed_ = (tangent * u.lens.z < 1.0 ? u.lens.z * (rise * rise * pow(max(1.0 - rise * rise, 4e-3), -1.5) + 2.0 * rise * tangent) : 2.0 * rise) * depthHere / bevel;
        float level = clamp(log2(max(packed_, 1.0)), 0.0, 4.0);
        float apart = u.lens.w / (1.0 + 0.5 * packed_);
        vec3 behind = seenAt(sceneAt + bend, level);
        if (apart > 0.0) {
            behind.r = seenAt(sceneAt + bend * (1.0 - apart), level).r;
            behind.b = seenAt(sceneAt + bend * (1.0 + apart), level).b;
        }
        const vec3 luma = vec3(0.2126, 0.7152, 0.0722);
        float clash = clamp(abs(dot(behind, luma) - dot(paint, luma)) * 2.0 - 0.35, 0.0, 1.0);
        float frostTint = min(u.dome.z * (1.0 + u.dome.y * clash), max(u.dome.z, 0.76));
        paint = mix(behind, paint, frostTint) + (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    }
    if (coverage > 0.0) {
        float depth = max(0.0, -united);
        float px = max(u.edgeGlass.y, 0.05);
        float rimWidth = max(1.0, u.edgeGlass.x) * px;
        float ring = 1.0 - smoothstep(rimWidth - 0.5 * px, rimWidth + 0.5 * px, depth);
        float slopeLen = length(unitedSlope);
        vec2 edgeNormal = slopeLen > 0.25 ? (unitedSlope / slopeLen) : (length(out_) > 1e-4 ? normalize(out_) : vec2(0.0, -1.0));
        float up = clamp(-edgeNormal.y, 0.0, 1.0);
        float down = clamp(edgeNormal.y, 0.0, 1.0);
        float topSpec = smoothstep(0.0, 1.0, up) * (0.45 + 0.55 * up);
        float botLip = smoothstep(0.0, 1.0, down) * (0.45 + 0.55 * down);

        // Composite hairline, top-lit specular, and bottom thickness lip before applying coverage for crisp AA edges.
        float baseA = ring * u.rim.a;
        paint = u.rim.rgb * baseA + paint * (1.0 - baseA);
        float specA = ring * u.sheen.a * topSpec;
        paint = u.sheen.rgb * specA + paint * (1.0 - specA);
        float lipA = ring * u.edgeLip.a * botLip;
        paint = u.edgeLip.rgb * lipA + paint * (1.0 - lipA);
    }
    vec3 outRgb = paint * srcAlpha;
    float outAlpha = srcAlpha;
    #else
    float srcAlpha = coverage * mix(1.0, u.blend.x, matFloat);
    vec3 paint = mix(u.tint.rgb, u.floatTint.rgb, matFloat);
    if (u.border.x > 0.0 && u.border.y > 0.0 && united < aa) {
        float borderAa = max(aa * 0.5, 0.001);
        float innerEdge = smoothstep(-u.border.x - borderAa, -u.border.x + borderAa, united);
        float borderMix = innerEdge * u.border.y * u.borderColor.a;
        paint = mix(paint, u.borderColor.rgb, borderMix);
    }
    vec3 outRgb = paint * srcAlpha;
    float outAlpha = srcAlpha;
    #endif

    float sMin = min(shadowUnited, shadowFillet);
    if (shadowMargin > 0.0 && sMin < shadowMargin && (sMin > -aa || srcAlpha < 0.999)) {
        float sigma = shadowMargin * 0.35;
        float solidMask = 0.0;
        if (shadowUnited < shadowMargin) {
            float fade = 1.0 - smoothstep(shadowMargin * 0.8, shadowMargin, max(shadowUnited, 0.0));
            solidMask = shadowGaussianCdf(shadowUnited, sigma) * fade;
        }
        float filletMask = 0.0;
        if (shadowFillet < shadowMargin) {
            float fade = 1.0 - smoothstep(shadowMargin * 0.8, shadowMargin, max(shadowFillet, 0.0));
            filletMask = shadowGaussianCdf(shadowFillet, sigma) * fade * shadowFilletFade;
        }
        float shAlpha = max(solidMask, filletMask) * u.shadow.y * u.shadowColor.a;
        vec3 shRgb = u.shadowColor.rgb * shAlpha;
        outRgb += shRgb * (1.0 - srcAlpha);
        outAlpha += shAlpha * (1.0 - srcAlpha);
    }

    fragColor = vec4(outRgb, outAlpha) * u.qt_Opacity;
}
