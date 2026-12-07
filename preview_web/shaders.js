// ============================================================================
// FishEyeVideo Square — Catalogo 1:1 (docs/SPEC.md) + Shader GLSL ES 3.00
// Port fedele riga-per-riga di FisheyeLens.swift, ColorFilter.swift e Shaders.metal
// ============================================================================

export const FISHEYE_LENSES = [
  {
    id: 'circularClassic', index: 1, name: 'Classic Circular',
    outerMode: 0, radius: 0.860, fovRadians: 2.688, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.005, vignetteStrength: 0.16, vignettePower: 3.4,
    chromaticAberration: 0.0015, blurRadius: 0.0, borderColor: [0, 0, 0, 1]
  },
  {
    id: 'crystalOrbSmall', index: 2, name: 'Crystal Orb Small',
    outerMode: 1, radius: 0.620, fovRadians: 2.723, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.004, vignetteStrength: 0.12, vignettePower: 3.6,
    chromaticAberration: 0.0012, blurRadius: 0.0, borderColor: [0, 0, 0, 0]
  },
  {
    id: 'circularCompact', index: 3, name: 'Peephole Compact',
    outerMode: 0, radius: 0.650, fovRadians: 2.758, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.005, vignetteStrength: 0.18, vignettePower: 3.2,
    chromaticAberration: 0.0018, blurRadius: 0.0, borderColor: [0, 0, 0, 1]
  },
  {
    id: 'fullInverted', index: 4, name: 'Full Inverted 180°',
    outerMode: 2, radius: 0.980, fovRadians: 2.653, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.004, vignetteStrength: 0.14, vignettePower: 3.5,
    chromaticAberration: 0.0015, blurRadius: 0.0, borderColor: [0, 0, 0, 0]
  },
  {
    id: 'crystalBokeh', index: 5, name: 'Crystal Bokeh Blur',
    outerMode: 3, radius: 0.780, fovRadians: 2.688, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.005, vignetteStrength: 0.14, vignettePower: 3.4,
    chromaticAberration: 0.0014, blurRadius: 0.018, borderColor: [0, 0, 0, 0]
  },
  {
    id: 'crystalMirror', index: 6, name: 'Crystal Mirror X',
    outerMode: 4, radius: 0.620, fovRadians: 2.723, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.004, vignetteStrength: 0.12, vignettePower: 3.6,
    chromaticAberration: 0.0012, blurRadius: 0.0, borderColor: [0, 0, 0, 0]
  },
  {
    id: 'crystalOrbLarge', index: 7, name: 'Crystal Orb Large',
    outerMode: 1, radius: 0.780, fovRadians: 2.688, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.004, vignetteStrength: 0.12, vignettePower: 3.5,
    chromaticAberration: 0.0012, blurRadius: 0.0, borderColor: [0, 0, 0, 0]
  },
  {
    id: 'circularFull', index: 8, name: 'Full Circular Edge',
    outerMode: 0, radius: 0.980, fovRadians: 2.688, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.005, vignetteStrength: 0.18, vignettePower: 3.3,
    chromaticAberration: 0.0016, blurRadius: 0.0, borderColor: [0, 0, 0, 1]
  },
  {
    id: 'diagonalFullFrame', index: 9, name: 'Full-Frame Diagonal',
    outerMode: 5, radius: 1.4142136, fovRadians: 2.374, k1: 0.0, k2: 0.0, zoom: 1.0,
    edgeSoftness: 0.0, vignetteStrength: 0.24, vignettePower: 2.8,
    chromaticAberration: 0.0022, blurRadius: 0.0, borderColor: [0, 0, 0, 1]
  }
];

export const COLOR_FILTERS = [
  { id: 0, name: 'none' },
  { id: 1, name: 'mono' },
  { id: 2, name: 'negative' },
  { id: 3, name: 'solarize' },
  { id: 4, name: 'sepia' },
  { id: 5, name: 'posterize' },
  { id: 6, name: 'aqua' },
  { id: 7, name: 'blackboard' },
  { id: 8, name: 'whiteboard' }
];

export const PHOTO_RESOLUTIONS = [
  { side: 3024, label: '3024 x 3024' },
  { side: 2048, label: '2048 x 2048' },
  { side: 1080, label: '1080 x 1080' },
  { side: 720,  label: '720 x 720' },
  { side: 480,  label: '480 x 480' }
];

export const VIDEO_RESOLUTIONS = [
  { id: 'p1080_60', side: 1080, fps: 60, bitrate: 12000000, label: '1080 x 1080 (60 fps)' },
  { id: 'p1080_30', side: 1080, fps: 30, bitrate: 8000000,  label: '1080 x 1080 (30 fps)' },
  { id: 'p720_60',  side: 720,  fps: 60, bitrate: 6000000,  label: '720 x 720 (60 fps)' },
  { id: 'p720_30',  side: 720,  fps: 30, bitrate: 4500000,  label: '720 x 720 (30 fps)' },
  { id: 'p480_30',  side: 480,  fps: 30, bitrate: 2500000,  label: '480 x 480 (30 fps)' }
];

// ============================================================================
// PASS 1: Fisheye + 9 Color Filters (GLSL ES 3.00)
// ============================================================================

export const FISHEYE_VERT_SRC = `#version 300 es
precision highp float;

out vec2 vUV;

void main() {
  const vec2 positions[4] = vec2[4](
    vec2(-1.0, -1.0),
    vec2( 1.0, -1.0),
    vec2(-1.0,  1.0),
    vec2( 1.0,  1.0)
  );
  const vec2 uvs[4] = vec2[4](
    vec2(0.0, 1.0),
    vec2(1.0, 1.0),
    vec2(0.0, 0.0),
    vec2(1.0, 0.0)
  );
  gl_Position = vec4(positions[gl_VertexID], 0.0, 1.0);
  vUV = uvs[gl_VertexID];
}
`;

export const FISHEYE_FRAG_SRC = `#version 300 es
precision highp float;

in vec2 vUV;
out vec4 fragColor;

uniform sampler2D uTexture;
uniform float uRadius;
uniform float uFovRadians;
uniform float uK1;
uniform float uK2;
uniform float uZoom;
uniform float uEdgeSoftness;
uniform float uVignetteStrength;
uniform float uVignettePower;
uniform float uChromaticAberration;
uniform float uBlurRadius;
uniform int uOuterMode;
uniform int uFilterIndex;
uniform float uSourceAspect;
uniform int uMirrorHorizontal;
uniform float uDigitalZoom;
uniform vec4 uBorderColor;
uniform float uTexelSize;

vec2 squareUVToSourceUV(vec2 uv) {
  vec2 p = uv;
  if (uMirrorHorizontal != 0) {
    p.x = 1.0 - p.x;
  }
  // Zoom digitale fluido attorno al centro (per dispositivi senza optical zoom Web API)
  p = (p - 0.5) / max(uDigitalZoom, 1.0) + 0.5;

  float aspect = max(uSourceAspect, 0.01);
  vec2 sUV = p;
  if (aspect > 1.0) {
    sUV.x = (p.x - 0.5) / aspect + 0.5;
  } else if (aspect < 1.0) {
    sUV.y = (p.y - 0.5) * aspect + 0.5;
  }
  return clamp(sUV, vec2(0.0005), vec2(0.9995));
}

vec3 sampleSource(vec2 uv) {
  return texture(uTexture, squareUVToSourceUV(uv)).rgb;
}

vec3 sampleGaussianBlur13(vec2 uv, float blurR) {
  vec3 sum = sampleSource(uv) * 0.16;
  float r1 = blurR * 0.45;
  sum += sampleSource(uv + vec2( 1.0,  0.0) * r1) * 0.09;
  sum += sampleSource(uv + vec2(-1.0,  0.0) * r1) * 0.09;
  sum += sampleSource(uv + vec2( 0.0,  1.0) * r1) * 0.09;
  sum += sampleSource(uv + vec2( 0.0, -1.0) * r1) * 0.09;

  const float d = 0.70710678;
  sum += sampleSource(uv + vec2( 1.0,  0.0) * blurR) * 0.06;
  sum += sampleSource(uv + vec2(-1.0,  0.0) * blurR) * 0.06;
  sum += sampleSource(uv + vec2( 0.0,  1.0) * blurR) * 0.06;
  sum += sampleSource(uv + vec2( 0.0, -1.0) * blurR) * 0.06;
  sum += sampleSource(uv + vec2(   d,    d) * blurR) * 0.06;
  sum += sampleSource(uv + vec2(  -d,    d) * blurR) * 0.06;
  sum += sampleSource(uv + vec2(   d,   -d) * blurR) * 0.06;
  sum += sampleSource(uv + vec2(  -d,   -d) * blurR) * 0.06;
  return sum;
}

vec2 computeFisheyeUV(vec2 uv, out float outRn, out float outR) {
  vec2 p = uv * 2.0 - 1.0;
  float r = length(p);
  outR = r;
  float rSafe = max(r, 1e-5);
  vec2 dir = p / rSafe;

  float R = max(uRadius, 0.05);
  float rn = clamp(r / R, 0.0, 1.0);
  outRn = rn;

  // Proiezione semisferica inversa calibrata su foto reale originale (RMS 0.0030):
  float alpha = clamp(uFovRadians * 0.5, 0.05, 1.56);
  float sinAlpha = sin(alpha);
  float rProj = asin(clamp(rn * sinAlpha, 0.0, 0.9999)) / alpha;

  float rn2 = rn * rn;
  float rn4 = rn2 * rn2;
  float denomPoly = max(1.0 + uK1 + uK2, 1e-4);
  float rPoly = (1.0 + uK1 * rn2 + uK2 * rn4) / denomPoly;
  float rs = (rProj * rPoly) / max(uZoom, 0.05);

  if (uOuterMode == 5) {
    vec2 pSrc = dir * rs * 1.41421356;
    return pSrc * 0.5 + 0.5;
  } else {
    vec2 pSrc = dir * rs;
    return pSrc * 0.5 + 0.5;
  }
}

vec3 sampleFisheyeSphere(vec2 uv, out float outRn, out float outR) {
  vec2 baseUV = computeFisheyeUV(uv, outRn, outR);
  if (uChromaticAberration <= 1e-5) {
    return sampleSource(baseUV);
  }
  vec2 delta = baseUV - 0.5;
  float caScale = uChromaticAberration * outRn * outRn;
  vec2 uvR = clamp(0.5 + delta * (1.0 + caScale), vec2(0.0), vec2(1.0));
  vec2 uvB = clamp(0.5 + delta * (1.0 - caScale), vec2(0.0), vec2(1.0));
  float rCh = sampleSource(uvR).r;
  float gCh = sampleSource(baseUV).g;
  float bCh = sampleSource(uvB).b;
  return vec3(rCh, gCh, bCh);
}

vec3 sampleSceneAt(vec2 uv, out float outRn, out float outR, out float outEdgeBlend) {
  vec2 p = uv * 2.0 - 1.0;
  float r = length(p);
  outR = r;

  float R = max(uRadius, 0.05);
  float eps = max(uEdgeSoftness, 1e-5);

  if (uOuterMode == 5) {
    outEdgeBlend = 0.0;
    return sampleFisheyeSphere(uv, outRn, outR);
  }

  outEdgeBlend = smoothstep(R - eps, R + eps, r);

  if (uOuterMode == 0 && r > R + eps) {
    outRn = 1.0;
    return vec3(0.0);
  }

  vec3 innerRGB = vec3(0.0);
  if (r <= R + eps) {
    innerRGB = sampleFisheyeSphere(uv, outRn, outR);
  } else {
    outRn = 1.0;
  }

  if (uOuterMode == 0 || r < R - eps) {
    return innerRGB;
  }

  vec3 outerRGB = vec3(0.0);
  if (uOuterMode == 1) {
    outerRGB = sampleSource(uv);
  } else if (uOuterMode == 2) {
    outerRGB = sampleSource(vec2(1.0) - uv);
  } else if (uOuterMode == 3) {
    outerRGB = sampleGaussianBlur13(uv, max(uBlurRadius, 0.008));
  } else if (uOuterMode == 4) {
    outerRGB = sampleSource(vec2(1.0 - uv.x, uv.y));
  }
  return mix(innerRGB, outerRGB, outEdgeBlend);
}

vec3 applyColorFilter(vec3 rgb, vec2 uv) {
  if (uFilterIndex == 0) return rgb;
  float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));

  if (uFilterIndex == 1) { // mono
    float y = clamp((luma - 0.5) * 1.10 + 0.5, 0.0, 1.0);
    return vec3(y);
  } else if (uFilterIndex == 2) { // negative
    return vec3(1.0) - rgb;
  } else if (uFilterIndex == 3) { // solarize
    vec3 inv = vec3(1.0) - rgb;
    vec3 blend = smoothstep(0.46, 0.54, rgb);
    vec3 sol = mix(rgb, inv, blend);
    return clamp((sol - 0.5) * 1.18 + 0.5, 0.0, 1.0);
  } else if (uFilterIndex == 4) { // sepia
    vec3 sep;
    sep.r = 0.393 * rgb.r + 0.769 * rgb.g + 0.189 * rgb.b;
    sep.g = 0.349 * rgb.r + 0.686 * rgb.g + 0.168 * rgb.b;
    sep.b = 0.272 * rgb.r + 0.534 * rgb.g + 0.131 * rgb.b;
    return clamp((sep - 0.5) * 1.05 + 0.5, 0.0, 1.0);
  } else if (uFilterIndex == 5) { // posterize
    vec3 q = floor(rgb * 5.0 + 0.5) / 5.0;
    return clamp(mix(vec3(luma), q, 1.15), 0.0, 1.0);
  } else if (uFilterIndex == 6) { // aqua
    vec3 aq;
    aq.r = 0.22 * rgb.r + 0.28 * rgb.g + 0.12 * rgb.b;
    aq.g = 0.18 * rgb.r + 0.72 * rgb.g + 0.34 * rgb.b;
    aq.b = 0.15 * rgb.r + 0.48 * rgb.g + 0.85 * rgb.b;
    vec3 shadowTint = vec3(0.0, 0.06, 0.09) * (1.0 - luma);
    vec3 highlightTint = vec3(0.02, 0.08, 0.10) * luma;
    return clamp(aq + shadowTint + highlightTint, 0.0, 1.0);
  } else if (uFilterIndex == 7) { // blackboard
    float stepD = 2.0 * uTexelSize;
    float trn, tr, te;
    vec3 cR = sampleSceneAt(clamp(uv + vec2( stepD, 0.0), 0.0, 1.0), trn, tr, te);
    vec3 cL = sampleSceneAt(clamp(uv + vec2(-stepD, 0.0), 0.0, 1.0), trn, tr, te);
    vec3 cD = sampleSceneAt(clamp(uv + vec2(0.0,  stepD), 0.0, 1.0), trn, tr, te);
    vec3 cU = sampleSceneAt(clamp(uv + vec2(0.0, -stepD), 0.0, 1.0), trn, tr, te);
    float lR = dot(cR, vec3(0.2126, 0.7152, 0.0722));
    float lL = dot(cL, vec3(0.2126, 0.7152, 0.0722));
    float lD = dot(cD, vec3(0.2126, 0.7152, 0.0722));
    float lU = dot(cU, vec3(0.2126, 0.7152, 0.0722));
    float edge = length(vec2(lR - lL, lD - lU));
    vec3 baseSlate = vec3(0.07, 0.09, 0.10) + rgb * 0.18;
    vec3 tintedChalk = normalize(rgb + vec3(0.25)) * 1.3;
    vec3 chalk = smoothstep(0.06, 0.32, edge) * mix(vec3(0.95), tintedChalk, 0.35);
    return clamp(baseSlate + chalk, 0.0, 1.0);
  } else if (uFilterIndex == 8) { // whiteboard
    float stepD = 3.0 * uTexelSize;
    float trn, tr, te;
    vec3 cR = sampleSceneAt(clamp(uv + vec2( stepD, 0.0), 0.0, 1.0), trn, tr, te);
    vec3 cL = sampleSceneAt(clamp(uv + vec2(-stepD, 0.0), 0.0, 1.0), trn, tr, te);
    vec3 cD = sampleSceneAt(clamp(uv + vec2(0.0,  stepD), 0.0, 1.0), trn, tr, te);
    vec3 cU = sampleSceneAt(clamp(uv + vec2(0.0, -stepD), 0.0, 1.0), trn, tr, te);
    vec3 localMean = (cR + cL + cD + cU + rgb) * 0.2;
    float lR = dot(cR, vec3(0.2126, 0.7152, 0.0722));
    float lL = dot(cL, vec3(0.2126, 0.7152, 0.0722));
    float lD = dot(cD, vec3(0.2126, 0.7152, 0.0722));
    float lU = dot(cU, vec3(0.2126, 0.7152, 0.0722));
    float edge = length(vec2(lR - lL, lD - lU));
    vec3 rel = clamp(rgb / max(localMean, vec3(0.08)), 0.0, 2.0);
    float paper = smoothstep(0.62, 0.96, luma) * 0.96;
    vec3 ink = clamp(pow(max(rel, vec3(0.0001)), vec3(2.2)) * (1.0 - smoothstep(0.08, 0.35, edge) * 0.75), 0.0, 1.0);
    return clamp(mix(ink, vec3(0.97, 0.98, 0.99), paper * (1.0 - smoothstep(0.06, 0.26, edge))), 0.0, 1.0);
  }
  return rgb;
}

void main() {
  float rn = 0.0;
  float r = 0.0;
  float edgeBlend = 0.0;

  vec3 rgb = sampleSceneAt(vUV, rn, r, edgeBlend);
  rgb = applyColorFilter(rgb, vUV);

  float insideWeight = (uOuterMode == 5) ? 1.0 : (1.0 - edgeBlend);
  float vigPow = pow(max(rn, 0.0001), max(uVignettePower, 0.5));
  float vig = 1.0 - uVignetteStrength * vigPow * insideWeight;
  rgb *= clamp(vig, 0.0, 1.0);

  if (uOuterMode == 0) {
    rgb = mix(rgb, uBorderColor.rgb, edgeBlend);
  }

  fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0);
}
`;

// ============================================================================
// PASS 2: Instanced GPU Particles + 8 Analytical SDFs (GLSL ES 3.00)
// ============================================================================

export const PARTICLE_VERT_SRC = `#version 300 es
precision highp float;

layout(location = 0) in vec4 aPosSizeRot;   // xy = position NDC, z = size, w = rotation
layout(location = 1) in vec4 aColor;        // rgba
layout(location = 2) in vec4 aMeta;         // x = alpha, y = phase, z = particleType, w = seed

out vec2 vLocalPos;
out vec4 vColor;
out vec4 vMeta;

void main() {
  const vec2 corners[4] = vec2[4](
    vec2(-1.0, -1.0),
    vec2( 1.0, -1.0),
    vec2(-1.0,  1.0),
    vec2( 1.0,  1.0)
  );

  vec2 corner = corners[gl_VertexID];
  vec2 scaledCorner = corner;
  int pType = int(aMeta.z + 0.5);
  float phase = aMeta.y;

  if (pType == 4) {
    scaledCorner.x *= (0.35 + 0.65 * abs(cos(phase * 2.2)));
  } else if (pType == 5) {
    scaledCorner *= (1.0 + 0.10 * sin(phase * 4.0));
  } else if (pType == 7) {
    scaledCorner.y *= (0.72 + 0.28 * cos(phase * 1.9));
  }

  float rot = aPosSizeRot.w;
  float c = cos(rot);
  float s = sin(rot);
  vec2 rotated = vec2(
    scaledCorner.x * c - scaledCorner.y * s,
    scaledCorner.x * s + scaledCorner.y * c
  );

  vec2 worldPos = aPosSizeRot.xy + rotated * aPosSizeRot.z;
  gl_Position = vec4(worldPos, 0.0, 1.0);
  vLocalPos = corner;
  vColor = aColor;
  vMeta = aMeta;
}
`;

export const PARTICLE_FRAG_SRC = `#version 300 es
precision highp float;

in vec2 vLocalPos;
in vec4 vColor;
in vec4 vMeta;
out vec4 fragColor;

float sdStar5(vec2 p, float r, float rf) {
  const vec2 k1 = vec2(0.809016994375, -0.587785252292);
  const vec2 k2 = vec2(-k1.x, k1.y);
  p.x = abs(p.x);
  p -= 2.0 * max(dot(k1, p), 0.0) * k1;
  p -= 2.0 * max(dot(k2, p), 0.0) * k2;
  p.x = abs(p.x);
  p.y -= r;
  vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
  float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
  return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a;
  vec2 ba = b - a;
  float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
  return length(pa - ba * h);
}

float sdHeart(vec2 p) {
  p.x = abs(p.x);
  p.y += 0.48;
  if (p.y + p.x > 1.0) {
    return sqrt(dot(p - vec2(0.25, 0.75), p - vec2(0.25, 0.75))) - 0.35355339;
  }
  float d1 = dot(p - vec2(0.0, 1.0), p - vec2(0.0, 1.0));
  vec2 q = p - 0.5 * max(p.x + p.y, 0.0);
  float d2 = dot(q, q);
  return sqrt(max(min(d1, d2), 0.0)) * sign(p.x - p.y);
}

void main() {
  float alpha = vMeta.x;
  float phase = vMeta.y;
  int pType = int(vMeta.z + 0.5);
  float seed = vMeta.w;

  if (alpha <= 0.002 || pType == 0) discard;

  vec2 p = vLocalPos;
  float r = length(p);
  float aa = max(fwidth(r), 0.015);
  vec3 col = vColor.rgb;
  float shapeAlpha = 0.0;

  if (pType == 1) { // Star
    float twinkle = 0.45 + 0.55 * sin(phase * 3.5);
    float dStar = sdStar5(p, 0.68, 0.42);
    float core = 1.0 - smoothstep(-aa, aa * 1.4, dStar);
    float glow = exp(-r * 3.6) * 0.65;
    float crossFlare = exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 2.5)
                     + exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 2.5);
    shapeAlpha = clamp(core + glow + crossFlare * 0.35, 0.0, 1.0) * twinkle;
    col = mix(col, vec3(1.0), core * 0.55);
  } else if (pType == 2) { // Snow
    if (seed < 0.5) {
      float angle = (r > 1e-5) ? atan(p.y, p.x) : 0.0;
      float sector = 3.14159265 / 3.0;
      float a = abs(mod(angle + 3.14159265 + sector * 0.5, sector) - sector * 0.5);
      vec2 q = vec2(cos(a), sin(a)) * r;
      float mainArm = sdSegment(q, vec2(0.0), vec2(0.78, 0.0)) - 0.042;
      float twig1 = sdSegment(q, vec2(0.36, 0.0), vec2(0.56, 0.22)) - 0.032;
      float twig2 = sdSegment(q, vec2(0.56, 0.0), vec2(0.72, 0.16)) - 0.028;
      float hexCore = length(q) - 0.13;
      float d = min(min(mainArm, min(twig1, twig2)), hexCore);
      shapeAlpha = (1.0 - smoothstep(-aa, aa * 1.3, d)) * 0.92;
    } else {
      float soft = 1.0 - smoothstep(0.15, 0.88, r);
      shapeAlpha = soft * soft * 0.85;
    }
  } else if (pType == 3) { // Light
    float breath = 0.35 + 0.65 * (0.5 + 0.5 * sin(phase * 1.8));
    float disc = 1.0 - smoothstep(0.12, 0.88, r);
    float dRing = (r - 0.62) / 0.12;
    float ring = exp(-(dRing * dRing)) * 0.55;
    float center = exp(-r * r * 5.0) * 0.65;
    shapeAlpha = clamp(disc * 0.45 + ring + center, 0.0, 1.0) * breath;
    col = mix(col, vec3(1.0), center * 0.5);
  } else if (pType == 4) { // Maple Leaf
    vec2 q = vec2(abs(p.x), p.y - 0.05);
    float angle = (length(q) > 1e-5) ? atan(q.y, q.x) : 0.0;
    float aTop = (angle - 1.5708) / 0.28;
    float aMid = (angle - 0.55) / 0.32;
    float aLow = (angle + 0.38) / 0.26;
    float lobeTop = exp(-(aTop * aTop)) * 0.78;
    float lobeMid = exp(-(aMid * aMid)) * 0.68;
    float lobeLow = exp(-(aLow * aLow)) * 0.42;
    float serration = 1.0 + 0.06 * sin(angle * 22.0);
    float leafR = max(max(lobeTop, lobeMid), lobeLow) * serration + 0.16;
    float dLeaf = max(length(q) - leafR, -(p.y + 0.42));
    float dStem = sdSegment(p, vec2(0.0, -0.35), vec2(0.04, -0.84)) - 0.036;
    float d = min(dLeaf, dStem);
    shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.3, d);
    float vein = exp(-abs(p.x) * 16.0) * smoothstep(-0.35, 0.5, p.y);
    col = mix(col, col * 1.25 + vec3(0.12, 0.06, 0.0), vein * 0.35);
  } else if (pType == 5) { // Heart
    float d = sdHeart(p * 1.22);
    shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.3, d);
    float highlight = exp(-length(p - vec2(-0.22, 0.22)) * 4.5) * 0.45;
    col = clamp(col + vec3(highlight), 0.0, 1.0);
  } else if (pType == 6) { // Butterfly
    float flap = 0.25 + 0.75 * abs(sin(phase * 9.0));
    vec2 q = vec2(abs(p.x) / max(flap, 0.15), p.y);
    vec2 uWing = q - vec2(0.42, 0.24);
    vec2 uRot = vec2(uWing.x * 0.86 + uWing.y * 0.50, -uWing.x * 0.50 + uWing.y * 0.86);
    float dUpper = length(uRot / vec2(0.46, 0.31)) - 1.0;
    vec2 lWing = q - vec2(0.32, -0.26);
    vec2 lRot = vec2(lWing.x * 0.90 - lWing.y * 0.42, lWing.x * 0.42 + lWing.y * 0.90);
    float dLower = length(lRot / vec2(0.32, 0.25)) - 1.0;
    float dWings = min(dUpper, dLower) * 0.32;
    float dBody = sdSegment(p, vec2(0.0, -0.45), vec2(0.0, 0.42)) - 0.055;
    float dAnt = sdSegment(vec2(abs(p.x), p.y), vec2(0.02, 0.40), vec2(0.16, 0.66)) - 0.018;
    float wingMask = 1.0 - smoothstep(-aa, aa * 1.5, dWings);
    float bodyMask = 1.0 - smoothstep(-aa, aa * 1.3, min(dBody, dAnt));
    shapeAlpha = max(wingMask, bodyMask);
    float spot = exp(-length(q - vec2(0.46, 0.26)) * 5.0) * 0.45;
    vec3 wingCol = clamp(col * (0.75 + 0.35 * q.x) + vec3(spot), 0.0, 1.0);
    col = mix(wingCol, vec3(0.14, 0.10, 0.18), bodyMask);
  } else if (pType == 7) { // Flower
    float angle = (r > 1e-5) ? atan(p.y, p.x) : 0.0;
    float petalWave = cos(angle * 5.0);
    float pw = max(petalWave, 0.0);
    float pw2 = pw * pw;
    float notch = 0.07 * (pw2 * pw2);
    float petalR = 0.56 + 0.24 * petalWave - notch;
    float petalMask = 1.0 - smoothstep(-aa, aa * 1.4, r - petalR);
    float pistilMask = 1.0 - smoothstep(0.13 - aa, 0.17 + aa, r);
    shapeAlpha = petalMask;
    vec3 gradPetal = mix(col * 0.92, vec3(1.0, 0.96, 0.98), clamp(r * 0.6, 0.0, 0.5));
    col = mix(gradPetal, vec3(1.0, 0.851, 0.353), pistilMask);
  } else if (pType == 8) { // Clover
    vec2 a = abs(p);
    vec2 leafP = vec2((a.x + a.y) * 0.70710678, (a.y - a.x) * 0.70710678);
    float dLeaf = min(length(leafP - vec2(0.44, 0.14)) - 0.25, length(leafP - vec2(0.44, -0.14)) - 0.25);
    dLeaf = min(dLeaf, sdSegment(leafP, vec2(0.0), vec2(0.42, 0.0)) - 0.16);
    vec2 stemP = p - vec2(0.14 * (p.y * p.y), 0.0);
    float dStem = sdSegment(stemP, vec2(0.0, -0.05), vec2(0.05, -0.84)) - 0.04;
    shapeAlpha = 1.0 - smoothstep(-aa, aa * 1.4, min(dLeaf, dStem));
    float centerShade = smoothstep(0.05, 0.55, r);
    col = mix(col * 0.75, col * 1.15, centerShade);
  } else {
    discard;
  }

  float finalAlpha = clamp(shapeAlpha * alpha, 0.0, 1.0);
  if (finalAlpha <= 0.002) discard;

  fragColor = vec4(col * finalAlpha, finalAlpha);
}
`;
