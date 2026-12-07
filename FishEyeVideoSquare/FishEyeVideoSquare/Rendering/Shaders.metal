#include <metal_stdlib>
using namespace metal;

// ============================================================================
// MARK: - Struct Uniform Condivise Swift <-> MSL (docs/SPEC.md §7)
// ============================================================================

struct FisheyeFilterUniforms {
    float radius;               // 0
    float fovRadians;           // 4
    float k1;                   // 8
    float k2;                   // 12
    float zoom;                 // 16
    float edgeSoftness;         // 20
    float vignetteStrength;     // 24
    float vignettePower;        // 28
    float chromaticAberration;  // 32
    float blurRadius;           // 36
    uint outerMode;             // 40: 0=Black, 1=Sharp, 2=Rot180, 3=Blur, 4=MirrorX, 5=FullFrame
    uint filterIndex;           // 44: 0=none .. 8=whiteboard
    float sourceAspect;         // 48
    uint rotationSteps;         // 52: 0..3 (multipli 90 deg CW per raddrizzare il sensore)
    uint mirrorHorizontal;      // 56: 1=front camera mirror
    uint isYUV;                 // 60: 1=420f bi-planar, 0=BGRA/RGBA
    float4 borderColor;         // 64
    float filterIntensity;      // 80
    float time;                 // 84
    float texelWidth;           // 88
    float texelHeight;          // 92
    float contrast;             // 96
    float saturation;           // 100
    float brightness;           // 104
    float gamma;                // 108
    float4 extraParams;         // 112: x=solarizeThresh, y=posterizeLevels, z=grain, w=pad
};

struct ParticleInstance {
    float2 position;            // 0 (NDC [-1, 1])
    float size;                 // 8 (semi-lato NDC)
    float rotation;             // 12 (radianti)
    float4 color;               // 16
    float alpha;                // 32
    float phase;                // 36
    uint particleType;          // 40 (1=Star .. 8=Clover)
    float seed;                 // 44
};

struct ParticleGlobalUniforms {
    float time;                 // 0
    float density;              // 4
    uint blendMode;             // 8: 0=PremultipliedAlpha, 1=Additive
    float outputScale;          // 12
};

struct QuadVertexOut {
    float4 position [[position]];
    float2 uv;
};

struct ParticleVertexOut {
    float4 position [[position]];
    float2 localPos;            // [-1, 1]^2
    float4 color;
    float alpha;
    float phase;
    uint particleType;
    float seed;
};

// ============================================================================
// MARK: - Helper Coordinate Sensore & Conversione Colore YCbCr BT.709 Full
// ============================================================================

constexpr sampler linearClampSampler(coord::normalized,
                                     address::clamp_to_edge,
                                     filter::linear);

inline float3 ycbcr709FullToRGB(float y, float2 cbcr) {
    float cb = cbcr.x - 0.5;
    float cr = cbcr.y - 0.5;
    float r = y + 1.5748 * cr;
    float g = y - 0.1873 * cb - 0.4681 * cr;
    float b = y + 1.8556 * cb;
    return clamp(float3(r, g, b), 0.0, 1.0);
}

/// Converte una coordinata UV quadrata 1:1 (spazio upright) in coordinata texture sensore grezza,
/// applicando mirroring frontale, rotazione GPU a costo zero e center-crop quadrato 1:1.
inline float2 squareUVToSensorUV(float2 uv, constant FisheyeFilterUniforms &u) {
    float2 p = uv;

    // 1. Mirroring orizzontale (fotocamera frontale)
    if (u.mirrorHorizontal != 0u) {
        p.x = 1.0 - p.x;
    }

    // 2. Rotazione inversa dallo spazio upright allo spazio buffer sensore grezzo
    float2 rawSq;
    switch (u.rotationSteps & 3u) {
        case 1u: // 90 deg CW per raddrizzare -> inversa (uy, 1 - ux)
            rawSq = float2(p.y, 1.0 - p.x);
            break;
        case 2u: // 180 deg
            rawSq = float2(1.0 - p.x, 1.0 - p.y);
            break;
        case 3u: // 270 deg CW -> inversa (1 - uy, ux)
            rawSq = float2(1.0 - p.y, p.x);
            break;
        default: // 0 deg
            rawSq = p;
            break;
    }

    // 3. Center-crop 1:1 esatto rispetto al rapporto d'aspetto sorgente
    float aspect = max(u.sourceAspect, 0.01);
    float2 sensorUV = rawSq;
    if (aspect > 1.0) {
        // Sorgente orizzontale (es. 16:9 / 4:3): usa 100% altezza e centro larghezza
        sensorUV.x = (rawSq.x - 0.5) / aspect + 0.5;
    } else if (aspect < 1.0) {
        // Sorgente verticale (es. foto importata portrait): usa 100% larghezza e centro altezza
        sensorUV.y = (rawSq.y - 0.5) * aspect + 0.5;
    }
    return clamp(sensorUV, float2(0.0005), float2(0.9995));
}

inline float3 sampleSourceRGB(float2 squareUV,
                              texture2d<float, access::sample> texY,
                              texture2d<float, access::sample> texCbCr,
                              texture2d<float, access::sample> texRGBA,
                              constant FisheyeFilterUniforms &u) {
    float2 sUV = squareUVToSensorUV(squareUV, u);
    if (u.isYUV != 0u) {
        float y = texY.sample(linearClampSampler, sUV).r;
        float2 cbcr = texCbCr.sample(linearClampSampler, sUV).rg;
        return ycbcr709FullToRGB(y, cbcr);
    } else {
        return texRGBA.sample(linearClampSampler, sUV).rgb;
    }
}

/// Campionamento con kernel circolare Gaussiano a 13 tap per Lente 5 (Crystal Bokeh Blur).
inline float3 sampleGaussianBlur13(float2 uv,
                                   float blurR,
                                   texture2d<float, access::sample> texY,
                                   texture2d<float, access::sample> texCbCr,
                                   texture2d<float, access::sample> texRGBA,
                                   constant FisheyeFilterUniforms &u) {
    float3 sum = sampleSourceRGB(uv, texY, texCbCr, texRGBA, u) * 0.16;

    // Anello interno (4 tap a 0.45 * blurR, peso totale 0.36)
    float r1 = blurR * 0.45;
    const float2 innerOffsets[4] = {
        float2( 1.0,  0.0), float2(-1.0,  0.0),
        float2( 0.0,  1.0), float2( 0.0, -1.0)
    };
    for (int i = 0; i < 4; ++i) {
        sum += sampleSourceRGB(uv + innerOffsets[i] * r1, texY, texCbCr, texRGBA, u) * 0.09;
    }

    // Anello esterno (8 tap a 1.0 * blurR, peso totale 0.48)
    const float d = 0.70710678;
    const float2 outerOffsets[8] = {
        float2( 1.0,  0.0), float2(-1.0,  0.0),
        float2( 0.0,  1.0), float2( 0.0, -1.0),
        float2(   d,    d), float2(  -d,    d),
        float2(   d,   -d), float2(  -d,   -d)
    };
    for (int i = 0; i < 8; ++i) {
        sum += sampleSourceRGB(uv + outerOffsets[i] * blurR, texY, texCbCr, texRGBA, u) * 0.06;
    }

    return sum;
}

/// Calcola la coordinata UV sorgente nel quadrato 1:1 per la lente fisheye attiva
/// e restituisce anche `rn` normalizzato e `isInside` per maschera/vignetta.
inline float2 computeFisheyeUV(float2 uv,
                               constant FisheyeFilterUniforms &u,
                               thread float &outRn,
                               thread float &outR) {
    float2 p = uv * 2.0 - 1.0;
    float r = length(p);
    outR = r;

    float rSafe = max(r, 1e-5);
    float2 dir = p / rSafe;

    float R = max(u.radius, 0.05);
    float rn = clamp(r / R, 0.0, 1.0);
    outRn = rn;

    // Proiezione semisferica inversa calibrata su foto reale originale (25_sample_captured_photo.jpeg, RMS 0.0030):
    // r_s = asin(r_n * sin(alpha)) / alpha — centro naturale e leggibile, curvatura progressiva verso il bordo.
    float alpha = clamp(u.fovRadians * 0.5, 0.05, 1.56);
    float sinAlpha = sin(alpha);
    float rProj = asin(clamp(rn * sinAlpha, 0.0, 0.9999)) / alpha;

    float rn2 = rn * rn;
    float rn4 = rn2 * rn2;
    float denomPoly = max(1.0 + u.k1 + u.k2, 1e-4);
    float rPoly = (1.0 + u.k1 * rn2 + u.k2 * rn4) / denomPoly;

    float rs = (rProj * rPoly) / max(u.zoom, 0.05);

    if (u.outerMode == 5u) {
        // Lente 9: Full-Frame Diagonal Fisheye (R = sqrt(2), zero angoli neri)
        float2 pSrc = dir * rs * 1.41421356;
        return pSrc * 0.5 + 0.5;
    } else {
        // Lenti 1-8: Circolari / Sfere
        float2 pSrc = dir * rs;
        return pSrc * 0.5 + 0.5;
    }
}

/// Campiona il colore interno alla sfera fisheye includendo eventuale aberrazione cromatica radiale.
inline float3 sampleFisheyeSphereRGB(float2 uv,
                                     constant FisheyeFilterUniforms &u,
                                     texture2d<float, access::sample> texY,
                                     texture2d<float, access::sample> texCbCr,
                                     texture2d<float, access::sample> texRGBA,
                                     thread float &outRn,
                                     thread float &outR) {
    float2 baseUV = computeFisheyeUV(uv, u, outRn, outR);
    float ca = u.chromaticAberration;

    if (ca <= 1e-5) {
        return sampleSourceRGB(baseUV, texY, texCbCr, texRGBA, u);
    }

    // Offset radiale R (+) e B (-) proporzionale a rn^2
    float2 delta = baseUV - 0.5;
    float caScale = ca * outRn * outRn;
    float2 uvR = clamp(0.5 + delta * (1.0 + caScale), float2(0.0), float2(1.0));
    float2 uvB = clamp(0.5 + delta * (1.0 - caScale), float2(0.0), float2(1.0));

    float rCh = sampleSourceRGB(uvR, texY, texCbCr, texRGBA, u).r;
    float gCh = sampleSourceRGB(baseUV, texY, texCbCr, texRGBA, u).g;
    float bCh = sampleSourceRGB(uvB, texY, texCbCr, texRGBA, u).b;
    return float3(rCh, gCh, bCh);
}

/// Campiona il pixel completo della scena (interno sfera + eventuale sfondo composito) prima del filtro colore.
inline float3 sampleSceneAt(float2 uv,
                            constant FisheyeFilterUniforms &u,
                            texture2d<float, access::sample> texY,
                            texture2d<float, access::sample> texCbCr,
                            texture2d<float, access::sample> texRGBA,
                            thread float &outRn,
                            thread float &outR,
                            thread float &outEdgeBlend) {
    float2 p = uv * 2.0 - 1.0;
    float r = length(p);
    outR = r;

    float R = max(u.radius, 0.05);
    float eps = max(u.edgeSoftness, 1e-5);

    if (u.outerMode == 5u) {
        // Full-Frame Diagonal: tutto lo schermo e' lente fisheye
        outEdgeBlend = 0.0;
        return sampleFisheyeSphereRGB(uv, u, texY, texCbCr, texRGBA, outRn, outR);
    }

    outEdgeBlend = smoothstep(R - eps, R + eps, r);

    // Ottimizzazione: per outerMode == 0 (Black Mask), fuori dal cerchio saltiamo il sampling sensore
    if (u.outerMode == 0u && r > R + eps) {
        outRn = 1.0;
        return float3(0.0);
    }

    float3 innerRGB = float3(0.0);
    if (r <= R + eps) {
        innerRGB = sampleFisheyeSphereRGB(uv, u, texY, texCbCr, texRGBA, outRn, outR);
    } else {
        outRn = 1.0;
    }

    if (u.outerMode == 0u || r < R - eps) {
        return innerRGB;
    }

    float3 outerRGB = float3(0.0);
    switch (u.outerMode) {
        case 1u: // Sharp Original
            outerRGB = sampleSourceRGB(uv, texY, texCbCr, texRGBA, u);
            break;
        case 2u: // Inverted 180 deg
            outerRGB = sampleSourceRGB(float2(1.0) - uv, texY, texCbCr, texRGBA, u);
            break;
        case 3u: // Gaussian Bokeh Blur (13-tap)
            outerRGB = sampleGaussianBlur13(uv, max(u.blurRadius, 0.008), texY, texCbCr, texRGBA, u);
            break;
        case 4u: // Horizontal Mirror
            outerRGB = sampleSourceRGB(float2(1.0 - uv.x, uv.y), texY, texCbCr, texRGBA, u);
            break;
        default:
            outerRGB = float3(0.0);
            break;
    }

    return mix(innerRGB, outerRGB, outEdgeBlend);
}

// ============================================================================
// MARK: - Modulo 9 Filtri Colore (docs/SPEC.md §5)
// ============================================================================

inline float3 applyColorFilter(float3 rgb,
                               float2 uv,
                               constant FisheyeFilterUniforms &u,
                               texture2d<float, access::sample> texY,
                               texture2d<float, access::sample> texCbCr,
                               texture2d<float, access::sample> texRGBA) {
    if (u.filterIndex == 0u) {
        return rgb; // 0: none (passthrough integrale)
    }

    float luma = dot(rgb, float3(0.2126, 0.7152, 0.0722));
    float3 filtered = rgb;

    switch (u.filterIndex) {
        case 1u: { // mono
            float y = clamp((luma - 0.5) * 1.10 + 0.5, 0.0, 1.0);
            filtered = float3(y);
            break;
        }
        case 2u: { // negative
            filtered = float3(1.0) - rgb;
            break;
        }
        case 3u: { // solarize
            float thresh = u.extraParams.x;
            float3 inv = float3(1.0) - rgb;
            float3 blend = smoothstep(thresh - 0.04, thresh + 0.04, rgb);
            float3 sol = mix(rgb, inv, blend);
            filtered = clamp((sol - 0.5) * 1.18 + 0.5, 0.0, 1.0);
            break;
        }
        case 4u: { // sepia
            float3 sep;
            sep.r = 0.393 * rgb.r + 0.769 * rgb.g + 0.189 * rgb.b;
            sep.g = 0.349 * rgb.r + 0.686 * rgb.g + 0.168 * rgb.b;
            sep.b = 0.272 * rgb.r + 0.534 * rgb.g + 0.131 * rgb.b;
            filtered = clamp((sep - 0.5) * 1.05 + 0.5, 0.0, 1.0);
            break;
        }
        case 5u: { // posterize
            float levels = max(u.extraParams.y, 2.0);
            float3 q = floor(rgb * levels + 0.5) / levels;
            filtered = clamp(mix(float3(luma), q, 1.15), 0.0, 1.0);
            break;
        }
        case 6u: { // aqua
            float3 aq;
            aq.r = 0.22 * rgb.r + 0.28 * rgb.g + 0.12 * rgb.b;
            aq.g = 0.18 * rgb.r + 0.72 * rgb.g + 0.34 * rgb.b;
            aq.b = 0.15 * rgb.r + 0.48 * rgb.g + 0.85 * rgb.b;
            float3 shadowTint = float3(0.0, 0.06, 0.09) * (1.0 - luma);
            float3 highlightTint = float3(0.02, 0.08, 0.10) * luma;
            filtered = clamp(aq + shadowTint + highlightTint, 0.0, 1.0);
            break;
        }
        case 7u: { // blackboard (lavagna ardesia + tratti gesso via gradiente Sobel 4-tap)
            float dx = 2.0 * u.texelWidth;
            float dy = 2.0 * u.texelHeight;
            float tmpRn, tmpR, tmpEdge;
            float3 cR = sampleSceneAt(clamp(uv + float2( dx, 0.0), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cL = sampleSceneAt(clamp(uv + float2(-dx, 0.0), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cD = sampleSceneAt(clamp(uv + float2(0.0,  dy), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cU = sampleSceneAt(clamp(uv + float2(0.0, -dy), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);

            float lR = dot(cR, float3(0.2126, 0.7152, 0.0722));
            float lL = dot(cL, float3(0.2126, 0.7152, 0.0722));
            float lD = dot(cD, float3(0.2126, 0.7152, 0.0722));
            float lU = dot(cU, float3(0.2126, 0.7152, 0.0722));

            float edge = length(float2(lR - lL, lD - lU));
            float3 baseSlate = float3(0.07, 0.09, 0.10) + rgb * 0.18;
            float3 tintedChalk = normalize(rgb + float3(0.25)) * 1.3;
            float3 chalk = smoothstep(0.06, 0.32, edge) * mix(float3(0.95), tintedChalk, 0.35);
            filtered = clamp(baseSlate + chalk, 0.0, 1.0);
            break;
        }
        case 8u: { // whiteboard (sfondo lavagna bianca + inchiostro nitido)
            float dx = 3.0 * u.texelWidth;
            float dy = 3.0 * u.texelHeight;
            float tmpRn, tmpR, tmpEdge;
            float3 cR = sampleSceneAt(clamp(uv + float2( dx, 0.0), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cL = sampleSceneAt(clamp(uv + float2(-dx, 0.0), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cD = sampleSceneAt(clamp(uv + float2(0.0,  dy), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);
            float3 cU = sampleSceneAt(clamp(uv + float2(0.0, -dy), 0.0, 1.0), u, texY, texCbCr, texRGBA, tmpRn, tmpR, tmpEdge);

            float3 localMean = (cR + cL + cD + cU + rgb) * 0.2;
            float lR = dot(cR, float3(0.2126, 0.7152, 0.0722));
            float lL = dot(cL, float3(0.2126, 0.7152, 0.0722));
            float lD = dot(cD, float3(0.2126, 0.7152, 0.0722));
            float lU = dot(cU, float3(0.2126, 0.7152, 0.0722));
            float edge = length(float2(lR - lL, lD - lU));

            float3 rel = clamp(rgb / max(localMean, float3(0.08)), 0.0, 2.0);
            float paper = smoothstep(0.62, 0.96, luma) * 0.96;
            float3 ink = clamp(pow(max(rel, float3(0.0001)), float3(2.2)) * (1.0 - smoothstep(0.08, 0.35, edge) * 0.75), 0.0, 1.0);
            filtered = clamp(mix(ink, float3(0.97, 0.98, 0.99), paper * (1.0 - smoothstep(0.06, 0.26, edge))), 0.0, 1.0);
            break;
        }
        default:
            filtered = rgb;
            break;
    }

    return mix(rgb, filtered, clamp(u.filterIntensity, 0.0, 1.0));
}

// ============================================================================
// MARK: - Pass 1: Vertex & Fragment Shader Mirino 1:1 Fisheye + Filtri
// ============================================================================

vertex QuadVertexOut fisheyeVertexShader(uint vertexID [[vertex_id]]) {
    // Full-screen quad (triangleStrip)
    const float2 positions[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };
    const float2 uvs[4] = {
        float2(0.0, 1.0),
        float2(1.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 0.0)
    };

    QuadVertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.uv = uvs[vertexID];
    return out;
}

fragment float4 fisheyeFragmentShader(QuadVertexOut in [[stage_in]],
                                      texture2d<float, access::sample> texY [[texture(0)]],
                                      texture2d<float, access::sample> texCbCr [[texture(1)]],
                                      texture2d<float, access::sample> texRGBA [[texture(2)]],
                                      constant FisheyeFilterUniforms &u [[buffer(0)]]) {
    float rn = 0.0;
    float r = 0.0;
    float edgeBlend = 0.0;

    // 1. Distorsione ottica lente fisheye + eventuale sfondo composito
    float3 rgb = sampleSceneAt(in.uv, u, texY, texCbCr, texRGBA, rn, r, edgeBlend);

    // 2. Filtro colore pellicola (9 filtri reali)
    rgb = applyColorFilter(rgb, in.uv, u, texY, texCbCr, texRGBA);

    // 3. Vignettatura ottica interna alla sfera (attenuata dolcemente fuori dal raggio)
    float insideWeight = (u.outerMode == 5u) ? 1.0 : (1.0 - edgeBlend);
    float vigPow = pow(max(rn, 0.0001), max(u.vignettePower, 0.5));
    float vig = 1.0 - u.vignetteStrength * vigPow * insideWeight;
    rgb *= clamp(vig, 0.0, 1.0);

    // 4. Fine-tuning opzionale contrasto / gamma
    if (abs(u.brightness) > 1e-4 || abs(u.contrast - 1.0) > 1e-4) {
        rgb = clamp((rgb - 0.5) * u.contrast + 0.5 + u.brightness, 0.0, 1.0);
    }

    // 5. Maschera circolare bordo nero puro (outerMode == 0: Lenti 1, 3, 8)
    // Applicata DOPO il filtro colore così resta #000000 anche con negative/whiteboard.
    if (u.outerMode == 0u) {
        rgb = mix(rgb, u.borderColor.rgb, edgeBlend);
    }

    return float4(clamp(rgb, 0.0, 1.0), 1.0);
}

// ============================================================================
// MARK: - Pass 2: Sistema Particellare GPU Instanced + 8 SDF Analitici
// ============================================================================

vertex ParticleVertexOut particleVertexShader(uint vertexID [[vertex_id]],
                                              uint instanceID [[instance_id]],
                                              constant ParticleInstance *instances [[buffer(0)]],
                                              constant ParticleGlobalUniforms &globals [[buffer(1)]]) {
    const float2 quadCorners[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };

    ParticleInstance inst = instances[instanceID];
    float2 corner = quadCorners[vertexID];

    // Animazione scala / compressione X per tipi specifici (Heart pulse, Maple flip 3D)
    float2 scaledCorner = corner;
    if (inst.particleType == 4u) {
        // Maple Leaf: rotolamento pseudo-3D su asse X
        float flipX = 0.35 + 0.65 * abs(cos(inst.phase * 2.2));
        scaledCorner.x *= flipX;
    } else if (inst.particleType == 5u) {
        // Heart: pulsazione dolce
        float pulse = 1.0 + 0.10 * sin(inst.phase * 4.0);
        scaledCorner *= pulse;
    } else if (inst.particleType == 7u) {
        // Flower: lieve tilt 3D
        float tilt = 0.72 + 0.28 * cos(inst.phase * 1.9);
        scaledCorner.y *= tilt;
    }

    float c = cos(inst.rotation);
    float s = sin(inst.rotation);
    float2 rotated = float2(
        scaledCorner.x * c - scaledCorner.y * s,
        scaledCorner.x * s + scaledCorner.y * c
    );

    float2 worldPos = inst.position + rotated * inst.size;

    ParticleVertexOut out;
    out.position = float4(worldPos, 0.0, 1.0);
    out.localPos = corner; // Coordinate pulite [-1, 1]^2 per valutazione SDF
    out.color = inst.color;
    out.alpha = inst.alpha;
    out.phase = inst.phase;
    out.particleType = inst.particleType;
    out.seed = inst.seed;
    return out;
}

/// SDF stella regolare a 5 punte (Inigo Quilez esatto)
inline float sdStar5(float2 p, float r, float rf) {
    const float2 k1 = float2(0.809016994375, -0.587785252292);
    const float2 k2 = float2(-k1.x, k1.y);
    p.x = abs(p.x);
    p -= 2.0 * max(dot(k1, p), 0.0) * k1;
    p -= 2.0 * max(dot(k2, p), 0.0) * k2;
    p.x = abs(p.x);
    p.y -= r;
    float2 ba = rf * float2(-k1.y, k1.x) - float2(0.0, 1.0);
    float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
    return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

/// SDF segmento tra due punti a e b
inline float sdSegment(float2 p, float2 a, float2 b) {
    float2 pa = p - a;
    float2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

/// SDF cuore classico centrato con lobi in alto (+y) e punta in basso (-y)
inline float sdHeart(float2 p) {
    p.x = abs(p.x);
    p.y += 0.48;
    if (p.y + p.x > 1.0) {
        return sqrt(dot(p - float2(0.25, 0.75), p - float2(0.25, 0.75))) - 0.35355339;
    }
    float d1 = dot(p - float2(0.0, 1.0), p - float2(0.0, 1.0));
    float2 q = p - 0.5 * max(p.x + p.y, 0.0);
    float d2 = dot(q, q);
    return sqrt(min(d1, d2)) * sign(p.x - p.y);
}

fragment float4 particleFragmentShader(ParticleVertexOut in [[stage_in]],
                                       constant ParticleGlobalUniforms &globals [[buffer(1)]]) {
    if (in.alpha <= 0.002 || in.particleType == 0u) {
        discard_fragment();
    }

    float2 p = in.localPos; // [-1, 1]^2, +y verso l'alto
    float r = length(p);
    float aa = max(fwidth(r), 0.015);
    float3 col = in.color.rgb;
    float shapeAlpha = 0.0;

    switch (in.particleType) {
        case 1u: { // Star: stella a 5 punte nitida + scintillio radiale + twinkle
            float twinkle = 0.45 + 0.55 * sin(in.phase * 3.5);
            float dStar = sdStar5(p, 0.68, 0.42);
            float core = 1.0 - smoothstep(-aa, aa * 1.4, dStar);
            float glow = exp(-r * 3.6) * 0.65;
            float crossFlare = exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 2.5)
                             + exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 2.5);
            shapeAlpha = clamp(core + glow + crossFlare * 0.35, 0.0, 1.0) * twinkle;
            col = mix(col, float3(1.0), core * 0.55);
            break;
        }
        case 2u: { // Snow: 50% fiocco cristallino a 6 rami / 50% bokeh morbido
            if (in.seed < 0.5) {
                // Cristallo 6-bracci simmetrico
                float angle = (r > 1e-5) ? atan2(p.y, p.x) : 0.0;
                float sector = 3.14159265 / 3.0; // 60 deg
                float a = abs(fmod(angle + 3.14159265 + sector * 0.5, sector) - sector * 0.5);
                float2 q = float2(cos(a), sin(a)) * r;

                float mainArm = sdSegment(q, float2(0.0, 0.0), float2(0.78, 0.0)) - 0.042;
                float twig1 = sdSegment(q, float2(0.36, 0.0), float2(0.56, 0.22)) - 0.032;
                float twig2 = sdSegment(q, float2(0.56, 0.0), float2(0.72, 0.16)) - 0.028;
                float hexCore = length(q) - 0.13;
                float d = min(min(mainArm, min(twig1, twig2)), hexCore);
                shapeAlpha = (1.0 - smoothstep(-aa, aa * 1.3, d)) * 0.92;
            } else {
                // Fiocco morbido bokeh
                float soft = 1.0 - smoothstep(0.15, 0.88, r);
                shapeAlpha = soft * soft * 0.85;
            }
            break;
        }
        case 3u: { // Light: cerchio bokeh morbido + anello luminoso + respiro
            float breath = 0.35 + 0.65 * (0.5 + 0.5 * sin(in.phase * 1.8));
            float disc = 1.0 - smoothstep(0.12, 0.88, r);
            float dRing = (r - 0.62) / 0.12;
            float ring = exp(-(dRing * dRing)) * 0.55;
            float center = exp(-r * r * 5.0) * 0.65;
            shapeAlpha = clamp(disc * 0.45 + ring + center, 0.0, 1.0) * breath;
            col = mix(col, float3(1.0), center * 0.5);
            break;
        }
        case 4u: { // Maple Leaf: foglia d'acero a 5 lobi acuminati + picciolo
            float2 q = float2(abs(p.x), p.y - 0.05);
            float angle = (length(q) > 1e-5) ? atan2(q.y, q.x) : 0.0;
            // Profilo polare a 5 lobi appuntiti nella metà superiore/laterale (zero pow su negativi!)
            float aTop = (angle - 1.5708) / 0.28;
            float aMid = (angle - 0.55) / 0.32;
            float aLow = (angle + 0.38) / 0.26;
            float lobeTop = exp(-(aTop * aTop)) * 0.78;
            float lobeMid = exp(-(aMid * aMid)) * 0.68;
            float lobeLow = exp(-(aLow * aLow)) * 0.42;
            float serration = 1.0 + 0.06 * sin(angle * 22.0);
            float leafR = max(max(lobeTop, lobeMid), lobeLow) * serration + 0.16;
            float dLeaf = length(q) - leafR;
            // Taglio base morbido sotto la foglia
            float dBaseCut = -(p.y + 0.42);
            dLeaf = max(dLeaf, dBaseCut);
            // Picciolo
            float dStem = sdSegment(p, float2(0.0, -0.35), float2(0.04, -0.84)) - 0.036;
            float d = min(dLeaf, dStem);
            shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.3, d);
            // Venatura più calda al centro
            float vein = exp(-abs(p.x) * 16.0) * smoothstep(-0.35, 0.5, p.y);
            col = mix(col, col * 1.25 + float3(0.12, 0.06, 0.0), vein * 0.35);
            break;
        }
        case 5u: { // Heart: cuore SDF pieno con highlight lucido
            float d = sdHeart(p * 1.22);
            shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.3, d);
            float highlight = exp(-length(p - float2(-0.22, 0.22)) * 4.5) * 0.45;
            col = clamp(col + float3(highlight), 0.0, 1.0);
            break;
        }
        case 6u: { // Butterfly: ali superiori + inferiori con battito real-time + corpo centrale
            float flap = 0.25 + 0.75 * abs(sin(in.phase * 9.0));
            float2 q = float2(abs(p.x) / max(flap, 0.15), p.y);

            // Ala superiore ellittica inclinata verso l'alto
            float2 uWing = q - float2(0.42, 0.24);
            float2 uRot = float2(uWing.x * 0.86 + uWing.y * 0.50, -uWing.x * 0.50 + uWing.y * 0.86);
            float dUpper = length(uRot / float2(0.46, 0.31)) - 1.0;

            // Ala inferiore più arrotondata verso il basso
            float2 lWing = q - float2(0.32, -0.26);
            float2 lRot = float2(lWing.x * 0.90 - lWing.y * 0.42, lWing.x * 0.42 + lWing.y * 0.90);
            float dLower = length(lRot / float2(0.32, 0.25)) - 1.0;

            float dWings = min(dUpper, dLower) * 0.32;
            float dBody = sdSegment(p, float2(0.0, -0.45), float2(0.0, 0.42)) - 0.055;
            float dAnt = sdSegment(float2(abs(p.x), p.y), float2(0.02, 0.40), float2(0.16, 0.66)) - 0.018;

            float wingMask = 1.0 - smoothstep(-aa, aa * 1.5, dWings);
            float bodyMask = 1.0 - smoothstep(-aa, aa * 1.3, min(dBody, dAnt));
            shapeAlpha = max(wingMask, bodyMask);

            // Motivo luminoso interno ali + corpo scuro elegante
            float spot = exp(-length(q - float2(0.46, 0.26)) * 5.0) * 0.45;
            float3 wingCol = clamp(col * (0.75 + 0.35 * q.x) + float3(spot), 0.0, 1.0);
            col = mix(wingCol, float3(0.14, 0.10, 0.18), bodyMask);
            break;
        }
        case 7u: { // Flower: fiore di ciliegio 5 petali con leggera tacca + pistillo dorato #FFD95A
            float angle = (r > 1e-5) ? atan2(p.y, p.x) : 0.0;
            float petalWave = cos(angle * 5.0);
            float pw = max(petalWave, 0.0);
            float pw2 = pw * pw;
            float notch = 0.07 * (pw2 * pw2);
            float petalR = 0.56 + 0.24 * petalWave - notch;
            float dPetal = r - petalR;
            float petalMask = 1.0 - smoothstep(-aa, aa * 1.4, dPetal);
            float pistilMask = 1.0 - smoothstep(0.13 - aa, 0.17 + aa, r);

            shapeAlpha = petalMask;
            float3 gradPetal = mix(col * 0.92, float3(1.0, 0.96, 0.98), clamp(r * 0.6, 0.0, 0.5));
            col = mix(gradPetal, float3(1.0, 0.851, 0.353), pistilMask); // #FFD95A
            break;
        }
        case 8u: { // Clover: quadrifoglio 4 foglioline cuoriformi simmetriche + gambo curvo
            // 4 foglie a 45, 135, 225, 315 gradi
            float2 a = abs(p);
            // Ruota nel quadrante +45 deg per ottenere la fogliolina cuoriforme
            float2 leafP = float2((a.x + a.y) * 0.70710678, (a.y - a.x) * 0.70710678);
            // Fogliolina a cuore radiale lungo +x di leafP
            float2 c1 = leafP - float2(0.44,  0.14);
            float2 c2 = leafP - float2(0.44, -0.14);
            float dLeaf = min(length(c1) - 0.25, length(c2) - 0.25);
            float dInner = sdSegment(leafP, float2(0.0, 0.0), float2(0.42, 0.0)) - 0.16;
            dLeaf = min(dLeaf, dInner);

            // Gambo curvo verso basso-destra
            float2 stemP = p - float2(0.14 * (p.y * p.y), 0.0);
            float dStem = sdSegment(stemP, float2(0.0, -0.05), float2(0.05, -0.84)) - 0.04;
            float d = min(dLeaf, dStem);

            shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.4, d);
            // Chiaroscuro venature foglia
            float centerShade = smoothstep(0.05, 0.55, r);
            col = mix(col * 0.75, col * 1.15, centerShade);
            break;
        }
        default:
            discard_fragment();
    }

    float finalAlpha = clamp(shapeAlpha * in.alpha, 0.0, 1.0);
    if (finalAlpha <= 0.002) {
        discard_fragment();
    }

    if (globals.blendMode == 1u) {
        // Additive: emette colore pre-moltiplicato per alpha con canale alpha = 0/1
        return float4(col * finalAlpha, finalAlpha);
    } else {
        // Premultiplied Alpha
        return float4(col * finalAlpha, finalAlpha);
    }
}
