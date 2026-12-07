import {
  FISHEYE_LENSES,
  COLOR_FILTERS,
  PHOTO_RESOLUTIONS,
  VIDEO_RESOLUTIONS,
  FISHEYE_VERT_SRC,
  FISHEYE_FRAG_SRC,
  PARTICLE_VERT_SRC,
  PARTICLE_FRAG_SRC
} from './shaders.js';
import { PARTICLE_EFFECTS, ParticleSimulator } from './particles.js';

// ============================================================================
// FishEyeVideo Square — WebGL2 Live Android Preview Controller
// ============================================================================

const state = {
  captureMode: 'photo', // 'photo' | 'video'
  facingMode: 'environment', // 'environment' | 'user'
  flashMode: 'auto', // 'auto' | 'off' | 'on'
  flashExpanded: false,
  selectedLensIndex: 0,
  selectedFilterIndex: 0,
  selectedParticleId: 0,
  particleDensity: 0.50,
  selectedPhotoResIndex: 0,
  selectedVideoResIndex: 0,
  activeDrawer: 'none', // 'none' | 'lenses' | 'particles'
  isRecording: false,
  isImportMode: false,
  isDemoMode: false,
  digitalZoom: 1.0,
  sourceAspect: 1.0,

  // Media gallery in-session
  mediaItems: [],
  galleryIndex: 0,
  galleryGridOpen: false,
  gridSelectionMode: false,
  selectedGridIds: new Set(),
  deleteMode: 'single' // 'single' | 'batch'
};

// DOM References
const $ = (id) => document.getElementById(id);
const canvas = $('glCanvas');
const videoEl = $('cameraVideo');

const particleSim = new ParticleSimulator();
let gl = null;
let fisheyeProg = null;
let particleProg = null;
let fisheyeUniforms = {};
let sourceTexture = null;
let particleVAO = null;
let particleVBO = null;

let mediaStream = null;
let activeVideoTrack = null;
let mediaRecorder = null;
let recordedChunks = [];
let recTimerHandle = null;
let recStartTime = 0;

let importedImgEl = null;
let demoImgEl = null;
let zoomHideTimeout = null;
let focusHideTimeout = null;
let toastHideTimeout = null;

// ============================================================================
// 1. WebGL2 Initialization & Unified Render Pass
// ============================================================================

function compileShader(type, source) {
  const sh = gl.createShader(type);
  gl.shaderSource(sh, source);
  gl.compileShader(sh);
  if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
    throw new Error('Shader compile error: ' + gl.getShaderInfoLog(sh));
  }
  return sh;
}

function linkProgram(vertSrc, fragSrc) {
  const prog = gl.createProgram();
  const vs = compileShader(gl.VERTEX_SHADER, vertSrc);
  const fs = compileShader(gl.FRAGMENT_SHADER, fragSrc);
  gl.attachShader(prog, vs);
  gl.attachShader(prog, fs);
  gl.linkProgram(prog);
  if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
    throw new Error('Program link error: ' + gl.getProgramInfoLog(prog));
  }
  gl.deleteShader(vs);
  gl.deleteShader(fs);
  return prog;
}

function initWebGL() {
  canvas.width = 1080;
  canvas.height = 1080;
  gl = canvas.getContext('webgl2', {
    alpha: false,
    antialias: false,
    depth: false,
    stencil: false,
    preserveDrawingBuffer: true,
    powerPreference: 'high-performance'
  });
  if (!gl) {
    showToast('WebGL2 non supportato su questo browser');
    return false;
  }

  fisheyeProg = linkProgram(FISHEYE_VERT_SRC, FISHEYE_FRAG_SRC);
  particleProg = linkProgram(PARTICLE_VERT_SRC, PARTICLE_FRAG_SRC);

  const uNames = [
    'uTexture', 'uRadius', 'uFovRadians', 'uK1', 'uK2', 'uZoom', 'uEdgeSoftness',
    'uVignetteStrength', 'uVignettePower', 'uChromaticAberration', 'uBlurRadius',
    'uOuterMode', 'uFilterIndex', 'uSourceAspect', 'uMirrorHorizontal',
    'uDigitalZoom', 'uBorderColor', 'uTexelSize'
  ];
  for (const name of uNames) {
    fisheyeUniforms[name] = gl.getUniformLocation(fisheyeProg, name);
  }

  sourceTexture = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 255]));

  // Particle Instanced VAO + VBO (12 floats = 48 bytes per particle)
  particleVAO = gl.createVertexArray();
  gl.bindVertexArray(particleVAO);
  particleVBO = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, particleVBO);
  gl.bufferData(gl.ARRAY_BUFFER, particleSim.instanceData.byteLength, gl.DYNAMIC_DRAW);

  const stride = 12 * 4;
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 4, gl.FLOAT, false, stride, 0);
  gl.vertexAttribDivisor(0, 1);

  gl.enableVertexAttribArray(1);
  gl.vertexAttribPointer(1, 4, gl.FLOAT, false, stride, 16);
  gl.vertexAttribDivisor(1, 1);

  gl.enableVertexAttribArray(2);
  gl.vertexAttribPointer(2, 4, gl.FLOAT, false, stride, 32);
  gl.vertexAttribDivisor(2, 1);

  gl.bindVertexArray(null);
  return true;
}

function renderPass(lens, filterIndex, aspect, mirrorH, digitalZoom, drawParticles, nowSec) {
  gl.viewport(0, 0, canvas.width, canvas.height);
  gl.disable(gl.BLEND);
  gl.useProgram(fisheyeProg);

  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
  gl.uniform1i(fisheyeUniforms.uTexture, 0);
  gl.uniform1f(fisheyeUniforms.uRadius, lens.radius);
  gl.uniform1f(fisheyeUniforms.uFovRadians, lens.fovRadians);
  gl.uniform1f(fisheyeUniforms.uK1, lens.k1);
  gl.uniform1f(fisheyeUniforms.uK2, lens.k2);
  gl.uniform1f(fisheyeUniforms.uZoom, lens.zoom);
  gl.uniform1f(fisheyeUniforms.uEdgeSoftness, lens.edgeSoftness);
  gl.uniform1f(fisheyeUniforms.uVignetteStrength, lens.vignetteStrength);
  gl.uniform1f(fisheyeUniforms.uVignettePower, lens.vignettePower);
  gl.uniform1f(fisheyeUniforms.uChromaticAberration, lens.chromaticAberration);
  gl.uniform1f(fisheyeUniforms.uBlurRadius, lens.blurRadius);
  gl.uniform1i(fisheyeUniforms.uOuterMode, lens.outerMode);
  gl.uniform1i(fisheyeUniforms.uFilterIndex, filterIndex);
  gl.uniform1f(fisheyeUniforms.uSourceAspect, aspect);
  gl.uniform1i(fisheyeUniforms.uMirrorHorizontal, mirrorH ? 1 : 0);
  gl.uniform1f(fisheyeUniforms.uDigitalZoom, digitalZoom);
  gl.uniform4fv(fisheyeUniforms.uBorderColor, lens.borderColor);
  gl.uniform1f(fisheyeUniforms.uTexelSize, 1.0 / canvas.width);

  gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

  if (drawParticles) {
    const count = particleSim.stepAndPack(nowSec);
    if (count > 0) {
      gl.enable(gl.BLEND);
      if (particleSim.effect.blend === 'additive') {
        gl.blendFuncSeparate(gl.ONE, gl.ONE, gl.ZERO, gl.ONE);
      } else {
        gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      }
      gl.useProgram(particleProg);
      gl.bindVertexArray(particleVAO);
      gl.bindBuffer(gl.ARRAY_BUFFER, particleVBO);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, particleSim.instanceData.subarray(0, count * 12));
      gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, count);
      gl.bindVertexArray(null);
      gl.disable(gl.BLEND);
    }
  }
}

function uploadSourceFrame() {
  if (state.isImportMode && importedImgEl) {
    gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, importedImgEl);
    state.sourceAspect = importedImgEl.naturalWidth / Math.max(importedImgEl.naturalHeight, 1);
    return true;
  }
  if (state.isDemoMode && demoImgEl) {
    gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, demoImgEl);
    state.sourceAspect = demoImgEl.naturalWidth / Math.max(demoImgEl.naturalHeight, 1);
    return true;
  }
  if (videoEl.readyState >= 2 && videoEl.videoWidth > 0) {
    gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, videoEl);
    state.sourceAspect = videoEl.videoWidth / Math.max(videoEl.videoHeight, 1);
    return true;
  }
  return false;
}

function animationLoop(nowMs) {
  requestAnimationFrame(animationLoop);
  if (!gl) return;
  if (!uploadSourceFrame()) return;

  const lens = FISHEYE_LENSES[state.selectedLensIndex];
  const mirrorH = !state.isImportMode && !state.isDemoMode && state.facingMode === 'user';
  const zoom = (state.isImportMode || state.isDemoMode) ? 1.0 : state.digitalZoom;

  renderPass(lens, state.selectedFilterIndex, state.sourceAspect, mirrorH, zoom, true, nowMs * 0.001);
}

// ============================================================================
// 2. WYSIWYG 9 Lens Thumbnails (generated via same WebGL2 shader!)
// ============================================================================

async function generateLensThumbnails() {
  const refImg = await loadImage('assets/LensThumbReference.png');
  demoImgEl = refImg;

  const prevW = canvas.width;
  const prevH = canvas.height;
  canvas.width = 180;
  canvas.height = 180;

  gl.bindTexture(gl.TEXTURE_2D, sourceTexture);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, refImg);
  const aspect = refImg.naturalWidth / Math.max(refImg.naturalHeight, 1);

  const track = $('lensTrack');
  track.innerHTML = '';

  FISHEYE_LENSES.forEach((lens, idx) => {
    renderPass(lens, 0, aspect, false, 1.0, false, 0);
    const dataUrl = canvas.toDataURL('image/jpeg', 0.9);
    const btn = document.createElement('button');
    btn.className = 'lens-tile' + (idx === state.selectedLensIndex ? ' active' : '');
    btn.title = lens.name;
    btn.dataset.index = String(idx);
    btn.innerHTML = `<img src="${dataUrl}" alt="${lens.name}" />`;
    btn.addEventListener('click', () => selectLens(idx));
    track.appendChild(btn);
  });

  canvas.width = prevW;
  canvas.height = prevH;
}

function buildParticleDrawer() {
  const track = $('particleTrack');
  track.innerHTML = '';
  PARTICLE_EFFECTS.forEach((eff) => {
    const btn = document.createElement('button');
    btn.className = 'particle-tile' + (eff.id === state.selectedParticleId ? ' active' : '');
    btn.dataset.id = String(eff.id);
    btn.innerHTML = `
      <span class="p-icon" style="color:${eff.previewHex}">${eff.icon}</span>
      <span class="p-name">${eff.shortLabel}</span>
    `;
    btn.addEventListener('click', () => selectParticle(eff.id));
    track.appendChild(btn);
  });
}

// ============================================================================
// 3. Camera Hardware (getUserMedia, Switch, Torch, Focus, Pinch Zoom)
// ============================================================================

async function startCamera() {
  stopCamera();
  const preset = VIDEO_RESOLUTIONS[state.selectedVideoResIndex];

  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    showPermissionOverlay(
      'Camera API richiede HTTPS (es. https://<IP-PC>:8443) o localhost via USB. Puoi comunque provare subito la modalità Demo!'
    );
    return;
  }

  try {
    const constraints = {
      video: {
        facingMode: { ideal: state.facingMode },
        width: { ideal: 1920 },
        height: { ideal: 1080 },
        frameRate: { ideal: preset.fps, max: 60 }
      },
      audio: true
    };
    mediaStream = await navigator.mediaDevices.getUserMedia(constraints);
  } catch (err) {
    // Riprova senza audio se il microfono è negato
    try {
      mediaStream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: state.facingMode }, width: { ideal: 1920 }, height: { ideal: 1080 } },
        audio: false
      });
      showToast('Mic disabled — recording muted');
    } catch (camErr) {
      showPermissionOverlay(
        'Consenti l\'accesso alla fotocamera nelle impostazioni del browser (oppure usa la scena Demo).'
      );
      return;
    }
  }

  $('permissionOverlay').classList.add('hidden');
  state.isDemoMode = false;
  videoEl.srcObject = mediaStream;
  activeVideoTrack = mediaStream.getVideoTracks()[0] || null;
  await videoEl.play().catch(() => {});

  updateFlashAvailabilityUI();
  applyTorchIfSupported();
}

function stopCamera() {
  if (mediaStream) {
    mediaStream.getTracks().forEach((t) => t.stop());
    mediaStream = null;
    activeVideoTrack = null;
  }
}

function showPermissionOverlay(msg) {
  $('permMessage').textContent = msg;
  $('permissionOverlay').classList.remove('hidden');
}

function updateFlashAvailabilityUI() {
  const isFront = state.facingMode === 'user';
  $('flashCluster').classList.toggle('hidden', isFront || state.isRecording);
}

async function applyTorchIfSupported() {
  if (!activeVideoTrack || state.facingMode === 'user') return;
  const caps = activeVideoTrack.getCapabilities ? activeVideoTrack.getCapabilities() : {};
  if (!caps.torch) return;
  const enableTorch = (state.captureMode === 'video' && state.flashMode === 'on');
  try {
    await activeVideoTrack.applyConstraints({ advanced: [{ torch: enableTorch }] });
  } catch (_) {}
}

// ============================================================================
// 4. Photo Capture, 1:1 Video Recording (MediaRecorder) & In-Recording Photo
// ============================================================================

function makeFilename(ext) {
  const d = new Date();
  const p = (n) => String(n).padStart(2, '0');
  return `Fisheye_${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}_${p(d.getHours())}${p(d.getMinutes())}${p(d.getSeconds())}.${ext}`;
}

function triggerShutterFlash() {
  const el = $('shutterFlash');
  el.style.transition = 'none';
  el.style.opacity = '0.8';
  requestAnimationFrame(() => {
    el.style.transition = 'opacity 0.14s ease-out';
    el.style.opacity = '0';
  });
}

function vibrate(ms) {
  if (navigator.vibrate) navigator.vibrate(ms);
}

function capturePhotoFromCanvas(toastLabel = null) {
  vibrate(18);
  triggerShutterFlash();
  canvas.toBlob((blob) => {
    if (!blob) return;
    const url = URL.createObjectURL(blob);
    const item = {
      id: crypto.randomUUID ? crypto.randomUUID() : String(Date.now() + Math.random()),
      isVideo: false,
      url,
      blob,
      filename: makeFilename('jpg'),
      width: canvas.width,
      height: canvas.height,
      durationSec: 0,
      sizeKB: Math.max(1, Math.round(blob.size / 1024))
    };
    state.mediaItems.unshift(item);
    updateGalleryThumbUI();
    if (toastLabel) showToast(toastLabel);
  }, 'image/jpeg', 0.94);
}

function startVideoRecording() {
  if (state.isRecording) return;
  const preset = VIDEO_RESOLUTIONS[state.selectedVideoResIndex];
  const canvasStream = canvas.captureStream(preset.fps);
  const combined = new MediaStream();
  canvasStream.getVideoTracks().forEach((t) => combined.addTrack(t));
  if (mediaStream) {
    mediaStream.getAudioTracks().forEach((t) => combined.addTrack(t));
  }

  const mimeCandidates = [
    'video/mp4;codecs=avc1.42E01E,mp4a.40.2',
    'video/webm;codecs=vp9,opus',
    'video/webm;codecs=vp8,opus',
    'video/webm'
  ];
  const mimeType = mimeCandidates.find((m) => window.MediaRecorder && MediaRecorder.isTypeSupported(m)) || '';

  try {
    mediaRecorder = new MediaRecorder(combined, {
      ...(mimeType ? { mimeType } : {}),
      videoBitsPerSecond: preset.bitrate
    });
  } catch (err) {
    showToast('MediaRecorder non supportato');
    return;
  }

  recordedChunks = [];
  mediaRecorder.ondataavailable = (e) => {
    if (e.data && e.data.size > 0) recordedChunks.push(e.data);
  };
  mediaRecorder.onstop = () => {
    const ext = (mimeType.includes('mp4')) ? 'mp4' : 'webm';
    const blob = new Blob(recordedChunks, { type: mimeType || 'video/webm' });
    const durationSec = Math.max(1, Math.round((Date.now() - recStartTime) / 1000));
    const url = URL.createObjectURL(blob);
    const posterUrl = canvas.toDataURL('image/jpeg', 0.75);
    const item = {
      id: crypto.randomUUID ? crypto.randomUUID() : String(Date.now() + Math.random()),
      isVideo: true,
      url,
      posterUrl,
      blob,
      filename: makeFilename(ext),
      width: canvas.width,
      height: canvas.height,
      durationSec,
      sizeKB: Math.max(1, Math.round(blob.size / 1024))
    };
    state.mediaItems.unshift(item);
    updateGalleryThumbUI();
    showToast('Video saved to Gallery');
  };

  mediaRecorder.start(250);
  state.isRecording = true;
  state.flashExpanded = false;
  recStartTime = Date.now();
  vibrate(30);
  applyTorchIfSupported();
  syncUI();

  $('recTimerLabel').textContent = '00:00:00';
  recTimerHandle = setInterval(() => {
    const sec = Math.floor((Date.now() - recStartTime) / 1000);
    const h = String(Math.floor(sec / 3600)).padStart(2, '0');
    const m = String(Math.floor((sec % 3600) / 60)).padStart(2, '0');
    const s = String(sec % 60).padStart(2, '0');
    $('recTimerLabel').textContent = `${h}:${m}:${s}`;
  }, 250);
}

function stopVideoRecording() {
  if (!state.isRecording) return;
  state.isRecording = false;
  clearInterval(recTimerHandle);
  recTimerHandle = null;
  vibrate(25);
  if (mediaRecorder && mediaRecorder.state !== 'inactive') {
    mediaRecorder.stop();
  }
  applyTorchIfSupported();
  syncUI();
}

// ============================================================================
// 5. UI Controls, Drawers, Settings & Import Photo
// ============================================================================

function flashSvg(mode) {
  if (mode === 'on') {
    return `<svg viewBox="0 0 24 24" width="22" height="24" fill="currentColor"><path d="M13 2L5 14h6l-2 8 9-12h-6l1-8z"/></svg>`;
  }
  if (mode === 'off') {
    return `<svg viewBox="0 0 28 24" width="26" height="24" fill="currentColor">
      <path d="M4.2 12.2l2.1 2.1-2.1 2.1 1.4 1.4 2.1-2.1 2.1 2.1 1.4-1.4-2.1-2.1 2.1-2.1-1.4-1.4-2.1 2.1-2.1-2.1z"/>
      <path d="M16.5 2L10 13.5h5.2L13.5 22l8.5-11.5h-5.2L16.5 2z"/>
    </svg>`;
  }
  // auto
  return `<svg viewBox="0 0 28 24" width="26" height="24" fill="currentColor">
    <circle cx="7" cy="14" r="5.5"/>
    <text x="7" y="17" text-anchor="middle" font-size="8.5" font-weight="900" fill="#000">A</text>
    <path d="M16.5 2L10.5 13.5h5L14 22l8-11.5h-5L16.5 2z"/>
  </svg>`;
}

function renderFlashIcons() {
  $('btnFlashToggle').innerHTML = flashSvg(state.flashMode);
  $('btnFlashToggle').classList.toggle('active-cyan', state.flashExpanded);
  document.querySelectorAll('.flash-opt').forEach((el) => {
    const m = el.dataset.flash;
    el.innerHTML = flashSvg(m);
    el.classList.toggle('active-cyan', m === state.flashMode);
  });
}

function selectLens(index) {
  state.selectedLensIndex = index;
  vibrate(8);
  document.querySelectorAll('.lens-tile').forEach((el) => {
    el.classList.toggle('active', Number(el.dataset.index) === index);
  });
}

function selectParticle(effectId) {
  state.selectedParticleId = effectId;
  particleSim.setEffect(effectId);
  vibrate(8);
  document.querySelectorAll('.particle-tile').forEach((el) => {
    el.classList.toggle('active', Number(el.dataset.id) === effectId);
  });
  syncUI();
}

function setCaptureMode(mode) {
  if (state.isRecording || state.captureMode === mode) return;
  state.captureMode = mode;
  state.flashExpanded = false;
  vibrate(8);
  applyTorchIfSupported();
  syncUI();
}

function toggleDrawer(drawer) {
  vibrate(8);
  state.flashExpanded = false;
  state.activeDrawer = (state.activeDrawer === drawer) ? 'none' : drawer;
  syncUI();
}

function syncUI() {
  renderFlashIcons();

  // Top bar rows
  $('topIdleRow').classList.toggle('hidden', state.isRecording || state.isImportMode);
  $('topRecRow').classList.toggle('hidden', !state.isRecording);
  $('topImportRow').classList.toggle('hidden', !state.isImportMode);

  $('flashInlineOptions').classList.toggle('hidden', !state.flashExpanded);
  $('btnSwitchCamera').classList.toggle('hidden', state.flashExpanded);
  updateFlashAvailabilityUI();

  // Floating side buttons
  $('btnImportFloating').classList.toggle('hidden', state.isRecording || state.isImportMode);
  $('btnParticlesFloating').classList.toggle('active-cyan', state.selectedParticleId !== 0);

  // Mode buttons
  const isPhoto = state.captureMode === 'photo';
  $('btnModePhoto').classList.toggle('active', isPhoto);
  $('btnModeVideo').classList.toggle('active', !isPhoto);
  $('btnDrawerModePhoto').classList.toggle('active', isPhoto);
  $('btnDrawerModeVideo').classList.toggle('active', !isPhoto);
  $('modeSelectorRow').classList.toggle('invisible', state.isRecording);
  $('drawerModeSelector').classList.toggle('invisible', state.isRecording || state.isImportMode);

  // Shutter & Left slot
  const shutter = $('btnShutter');
  shutter.classList.toggle('mode-photo', isPhoto && !state.isRecording);
  shutter.classList.toggle('mode-video', !isPhoto && !state.isRecording);
  shutter.classList.toggle('recording', state.isRecording);

  $('btnGallery').classList.toggle('hidden', state.isRecording);
  $('btnInRecPhoto').classList.toggle('hidden', !state.isRecording);

  // Bottom zone switching
  $('bottomMainBar').classList.toggle('hidden', state.isImportMode || state.activeDrawer !== 'none');
  $('bottomImportBar').classList.toggle('hidden', !state.isImportMode || state.activeDrawer !== 'none');
  $('lensDrawer').classList.toggle('hidden', state.activeDrawer !== 'lenses');
  $('particleDrawer').classList.toggle('hidden', state.activeDrawer !== 'particles');

  // Density slider visibility
  const hasParticles = state.selectedParticleId !== 0;
  $('densitySliderGroup').classList.toggle('hidden', !hasParticles);
  $('particlesTitle').classList.toggle('hidden', hasParticles);

  // Settings display text
  const resText = (state.isImportMode || state.captureMode === 'photo')
    ? PHOTO_RESOLUTIONS[state.selectedPhotoResIndex].label
    : VIDEO_RESOLUTIONS[state.selectedVideoResIndex].label;
  $('currentResolutionText').textContent = resText;
  $('btnOpenResolutionList').disabled = state.isRecording && !state.isImportMode;
  $('currentFilterText').textContent = COLOR_FILTERS[state.selectedFilterIndex].name;
}

function updateGalleryThumbUI() {
  const img = $('latestThumbImg');
  if (state.mediaItems.length === 0) {
    img.classList.add('hidden');
    img.src = '';
    return;
  }
  const first = state.mediaItems[0];
  img.src = first.isVideo ? first.posterUrl : first.url;
  img.classList.remove('hidden');
}

// ============================================================================
// 6. Settings Modal & Classic Dropdowns
// ============================================================================

function openSettings() {
  vibrate(8);
  state.flashExpanded = false;
  syncUI();
  $('settingsModal').classList.remove('hidden');
}

function openDropdown(kind) {
  const list = $('dropdownList');
  list.innerHTML = '';

  if (kind === 'resolution') {
    const isPhoto = state.isImportMode || state.captureMode === 'photo';
    const items = isPhoto ? PHOTO_RESOLUTIONS : VIDEO_RESOLUTIONS;
    const activeIdx = isPhoto ? state.selectedPhotoResIndex : state.selectedVideoResIndex;
    items.forEach((item, idx) => {
      const btn = document.createElement('button');
      btn.className = 'dropdown-item' + (idx === activeIdx ? ' selected' : '');
      btn.textContent = item.label;
      btn.addEventListener('click', () => {
        vibrate(8);
        if (isPhoto) {
          state.selectedPhotoResIndex = idx;
        } else {
          state.selectedVideoResIndex = idx;
        }
        $('dropdownModal').classList.add('hidden');
        syncUI();
      });
      list.appendChild(btn);
    });
  } else {
    COLOR_FILTERS.forEach((f, idx) => {
      const btn = document.createElement('button');
      btn.className = 'dropdown-item' + (idx === state.selectedFilterIndex ? ' selected' : '');
      btn.textContent = f.name;
      btn.addEventListener('click', () => {
        vibrate(8);
        state.selectedFilterIndex = idx;
        $('dropdownModal').classList.add('hidden');
        syncUI();
      });
      list.appendChild(btn);
    });
  }

  $('dropdownModal').classList.remove('hidden');
}

// ============================================================================
// 7. Import Photo Mode
// ============================================================================

function handleImportedFile(file) {
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    const img = new Image();
    img.onload = () => {
      importedImgEl = img;
      state.isImportMode = true;
      state.activeDrawer = 'none';
      syncUI();
    };
    img.src = reader.result;
  };
  reader.readAsDataURL(file);
}

// ============================================================================
// 8. Internal Gallery Viewer & 3-Column Grid (Ref 20-24)
// ============================================================================

function formatDuration(sec) {
  const s = Math.max(0, Math.floor(sec));
  const h = Math.floor(s / 3600);
  const m = String(Math.floor((s % 3600) / 60)).padStart(2, '0');
  const r = String(s % 60).padStart(2, '0');
  return `${h}:${m}:${r}`;
}

function openGallery() {
  if (state.isRecording) return;
  vibrate(8);
  state.galleryIndex = 0;
  state.galleryGridOpen = false;
  state.gridSelectionMode = false;
  state.selectedGridIds.clear();
  $('galleryScreen').classList.remove('hidden');
  renderGallery();
}

function renderGallery() {
  const items = state.mediaItems;
  if (state.galleryIndex >= items.length) state.galleryIndex = Math.max(0, items.length - 1);

  $('galViewerHeader').classList.toggle('hidden', state.galleryGridOpen);
  $('galGridHeader').classList.toggle('hidden', !state.galleryGridOpen);
  $('galViewerStage').classList.toggle('hidden', state.galleryGridOpen);
  $('galGridStage').classList.toggle('hidden', !state.galleryGridOpen);

  if (!state.galleryGridOpen) {
    const cur = items[state.galleryIndex] || null;
    $('galEmptyState').classList.toggle('hidden', !!cur);
    $('galNavArrows').classList.toggle('hidden', items.length <= 1);
    const vEl = $('galViewerVid');
    const iEl = $('galViewerImg');

    if (!cur) {
      vEl.pause();
      vEl.classList.add('hidden');
      iEl.classList.add('hidden');
    } else if (cur.isVideo) {
      iEl.classList.add('hidden');
      vEl.src = cur.url;
      vEl.classList.remove('hidden');
    } else {
      vEl.pause();
      vEl.classList.add('hidden');
      iEl.src = cur.url;
      iEl.classList.remove('hidden');
    }
    $('galCounter').textContent = `${state.galleryIndex + 1} / ${items.length}`;
  } else {
    $('galViewerVid').pause();
    const selMode = state.gridSelectionMode;
    $('btnGridBack').classList.toggle('hidden', selMode);
    $('btnGridSelect').classList.toggle('hidden', selMode);
    $('btnGridCancelSelect').classList.toggle('hidden', !selMode);
    $('gridSelectedCount').classList.toggle('hidden', !selMode);
    $('gridBatchActions').classList.toggle('hidden', !selMode);
    $('gridSelectedCount').textContent = `${state.selectedGridIds.size} Selected`;

    const grid = $('galGridStage');
    grid.innerHTML = '';
    items.forEach((item, idx) => {
      const cell = document.createElement('div');
      cell.className = 'grid-cell';
      const thumb = item.isVideo ? item.posterUrl : item.url;
      const checked = state.selectedGridIds.has(item.id);
      cell.innerHTML = `
        <img src="${thumb}" alt="" />
        ${item.isVideo ? `<span class="grid-duration">${formatDuration(item.durationSec)}</span>` : ''}
        ${selMode ? `<span class="grid-check ${checked ? 'checked' : ''}">${checked ? '✓' : ''}</span>` : ''}
      `;
      cell.addEventListener('click', () => {
        if (state.gridSelectionMode) {
          vibrate(8);
          if (state.selectedGridIds.has(item.id)) state.selectedGridIds.delete(item.id);
          else state.selectedGridIds.add(item.id);
          renderGallery();
        } else {
          state.galleryIndex = idx;
          state.galleryGridOpen = false;
          renderGallery();
        }
      });
      grid.appendChild(cell);
    });
  }
}

async function shareOrDownloadItems(targets) {
  if (!targets.length) return;
  const files = targets.map((t) => new File([t.blob], t.filename, { type: t.blob.type || 'image/jpeg' }));
  if (navigator.canShare && navigator.canShare({ files })) {
    try {
      await navigator.share({ files, title: 'FishEyeVideo Square' });
      return;
    } catch (_) {}
  }
  // Fallback: download diretto su Android/PC
  targets.forEach((t) => {
    const a = document.createElement('a');
    a.href = t.url;
    a.download = t.filename;
    a.click();
  });
  showToast('Downloaded to device');
}

// ============================================================================
// 9. Viewfinder Gestures (Tap-to-Focus & Pinch-to-Zoom)
// ============================================================================

function setupViewfinderGestures() {
  const box = $('viewfinderBox');
  let pinchStartDist = 0;
  let pinchStartZoom = 1.0;

  box.addEventListener('click', (e) => {
    if (e.target.closest('button') || e.target.closest('label')) return;
    if (state.isImportMode) return;
    if (state.flashExpanded) {
      state.flashExpanded = false;
      syncUI();
    }
    const rect = box.getBoundingClientRect();
    const x = e.clientX - rect.left;
    const y = e.clientY - rect.top;
    const reticle = $('focusReticle');
    reticle.style.left = `${x}px`;
    reticle.style.top = `${y}px`;
    reticle.classList.remove('hidden');
    reticle.style.animation = 'none';
    void reticle.offsetWidth;
    reticle.style.animation = '';

    clearTimeout(focusHideTimeout);
    focusHideTimeout = setTimeout(() => reticle.classList.add('hidden'), 1000);
  });

  box.addEventListener('touchstart', (e) => {
    if (e.touches.length === 2 && !state.isImportMode) {
      pinchStartDist = Math.hypot(
        e.touches[0].clientX - e.touches[1].clientX,
        e.touches[0].clientY - e.touches[1].clientY
      );
      pinchStartZoom = state.digitalZoom;
    }
  }, { passive: true });

  box.addEventListener('touchmove', (e) => {
    if (e.touches.length === 2 && pinchStartDist > 0 && !state.isImportMode) {
      const dist = Math.hypot(
        e.touches[0].clientX - e.touches[1].clientX,
        e.touches[0].clientY - e.touches[1].clientY
      );
      state.digitalZoom = Math.min(Math.max(pinchStartZoom * (dist / pinchStartDist), 1.0), 8.0);
      const badge = $('zoomBadge');
      badge.textContent = `${state.digitalZoom.toFixed(1)}x`;
      badge.classList.remove('hidden');
      clearTimeout(zoomHideTimeout);
      zoomHideTimeout = setTimeout(() => badge.classList.add('hidden'), 1200);
    }
  }, { passive: true });

  box.addEventListener('touchend', (e) => {
    if (e.touches.length < 2) pinchStartDist = 0;
  }, { passive: true });
}

// ============================================================================
// 10. Event Wiring & Bootstrap
// ============================================================================

function showToast(text) {
  const el = $('toastBanner');
  el.textContent = text;
  el.classList.remove('hidden');
  clearTimeout(toastHideTimeout);
  toastHideTimeout = setTimeout(() => el.classList.add('hidden'), 2000);
}

function loadImage(src) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = reject;
    img.src = src;
  });
}

function wireEvents() {
  $('btnFlashToggle').addEventListener('click', () => {
    vibrate(8);
    state.flashExpanded = !state.flashExpanded;
    syncUI();
  });

  document.querySelectorAll('.flash-opt').forEach((btn) => {
    btn.addEventListener('click', () => {
      vibrate(8);
      state.flashMode = btn.dataset.flash;
      state.flashExpanded = false;
      applyTorchIfSupported();
      syncUI();
    });
  });

  $('btnSwitchCamera').addEventListener('click', () => {
    if (state.isRecording) return;
    vibrate(12);
    state.facingMode = (state.facingMode === 'environment') ? 'user' : 'environment';
    state.digitalZoom = 1.0;
    state.flashExpanded = false;
    startCamera();
    syncUI();
  });

  $('btnSettings').addEventListener('click', openSettings);
  $('btnSettingsRec').addEventListener('click', openSettings);
  $('btnSettingsImport').addEventListener('click', openSettings);
  $('btnSettingsOk').addEventListener('click', () => $('settingsModal').classList.add('hidden'));
  $('settingsModal').addEventListener('click', (e) => {
    if (e.target.id === 'settingsModal') $('settingsModal').classList.add('hidden');
  });
  $('btnOpenResolutionList').addEventListener('click', () => openDropdown('resolution'));
  $('btnOpenFilterList').addEventListener('click', () => openDropdown('filter'));
  $('dropdownModal').addEventListener('click', (e) => {
    if (e.target.id === 'dropdownModal') $('dropdownModal').classList.add('hidden');
  });

  $('btnModePhoto').addEventListener('click', () => setCaptureMode('photo'));
  $('btnModeVideo').addEventListener('click', () => setCaptureMode('video'));
  $('btnDrawerModePhoto').addEventListener('click', () => setCaptureMode('photo'));
  $('btnDrawerModeVideo').addEventListener('click', () => setCaptureMode('video'));

  $('btnShutter').addEventListener('click', () => {
    if (state.captureMode === 'photo') {
      capturePhotoFromCanvas('Photo saved');
    } else if (state.isRecording) {
      stopVideoRecording();
    } else {
      startVideoRecording();
    }
  });

  $('btnInRecPhoto').addEventListener('click', () => {
    if (state.isRecording) capturePhotoFromCanvas('Photo saved');
  });

  $('btnFishLenses').addEventListener('click', () => toggleDrawer('lenses'));
  $('btnFishLensesImport').addEventListener('click', () => toggleDrawer('lenses'));
  $('btnParticlesFloating').addEventListener('click', () => toggleDrawer('particles'));
  $('btnCloseLensDrawer').addEventListener('click', () => toggleDrawer('none'));
  $('btnCloseParticleDrawer').addEventListener('click', () => toggleDrawer('none'));

  $('densitySlider').addEventListener('input', (e) => {
    const val = Number(e.target.value) / 100;
    state.particleDensity = val;
    particleSim.setDensity(val);
    $('densityValue').textContent = `${e.target.value}%`;
  });

  // Import Photo
  $('importFileInput').addEventListener('change', (e) => {
    handleImportedFile(e.target.files?.[0]);
    e.target.value = '';
  });
  $('importNewFileInput').addEventListener('change', (e) => {
    handleImportedFile(e.target.files?.[0]);
    e.target.value = '';
  });
  $('btnImportCancel').addEventListener('click', () => {
    state.isImportMode = false;
    importedImgEl = null;
    state.activeDrawer = 'none';
    syncUI();
  });
  $('btnSaveImported').addEventListener('click', () => {
    capturePhotoFromCanvas('Saved to Gallery');
    state.isImportMode = false;
    importedImgEl = null;
    state.activeDrawer = 'none';
    syncUI();
  });

  // Gallery
  $('btnGallery').addEventListener('click', openGallery);
  $('btnGalBack').addEventListener('click', () => {
    $('galViewerVid').pause();
    $('galleryScreen').classList.add('hidden');
  });
  $('btnGalGrid').addEventListener('click', () => {
    state.galleryGridOpen = true;
    renderGallery();
  });
  $('btnGridBack').addEventListener('click', () => {
    state.galleryGridOpen = false;
    renderGallery();
  });
  $('btnGridSelect').addEventListener('click', () => {
    state.gridSelectionMode = true;
    state.selectedGridIds.clear();
    renderGallery();
  });
  $('btnGridCancelSelect').addEventListener('click', () => {
    state.gridSelectionMode = false;
    state.selectedGridIds.clear();
    renderGallery();
  });
  $('btnGalPrev').addEventListener('click', () => {
    if (state.galleryIndex > 0) { state.galleryIndex--; renderGallery(); }
  });
  $('btnGalNext').addEventListener('click', () => {
    if (state.galleryIndex < state.mediaItems.length - 1) { state.galleryIndex++; renderGallery(); }
  });
  $('btnGalInfo').addEventListener('click', () => {
    const cur = state.mediaItems[state.galleryIndex];
    if (!cur) return;
    $('pathFilename').textContent = `/Photos/FishEyeVideo Square/${cur.filename}`;
    $('pathMeta').textContent = `${cur.width} × ${cur.height} • ${cur.isVideo ? 'Video (' + formatDuration(cur.durationSec) + ')' : 'Photo'} • ${cur.sizeKB} KB`;
    $('pathModal').classList.remove('hidden');
  });
  $('btnPathOk').addEventListener('click', () => $('pathModal').classList.add('hidden'));
  $('btnGalShare').addEventListener('click', () => {
    const cur = state.mediaItems[state.galleryIndex];
    if (cur) shareOrDownloadItems([cur]);
  });
  $('btnBatchShare').addEventListener('click', () => {
    const targets = state.mediaItems.filter((i) => state.selectedGridIds.has(i.id));
    shareOrDownloadItems(targets);
  });
  $('btnGalDelete').addEventListener('click', () => {
    if (!state.mediaItems[state.galleryIndex]) return;
    state.deleteMode = 'single';
    $('deleteDialogMsg').textContent = 'Are you sure to delete?';
    $('deleteModal').classList.remove('hidden');
  });
  $('btnBatchDelete').addEventListener('click', () => {
    if (state.selectedGridIds.size === 0) return;
    state.deleteMode = 'batch';
    const n = state.selectedGridIds.size;
    $('deleteDialogMsg').textContent = n === 1 ? 'Are you sure to delete?' : `Are you sure to delete ${n} items?`;
    $('deleteModal').classList.remove('hidden');
  });
  $('btnDeleteCancel').addEventListener('click', () => $('deleteModal').classList.add('hidden'));
  $('btnDeleteYes').addEventListener('click', () => {
    if (state.deleteMode === 'single') {
      const removed = state.mediaItems.splice(state.galleryIndex, 1);
      removed.forEach((r) => URL.revokeObjectURL(r.url));
    } else {
      state.mediaItems = state.mediaItems.filter((item) => {
        if (state.selectedGridIds.has(item.id)) {
          URL.revokeObjectURL(item.url);
          return false;
        }
        return true;
      });
      state.selectedGridIds.clear();
      state.gridSelectionMode = false;
    }
    $('deleteModal').classList.add('hidden');
    updateGalleryThumbUI();
    renderGallery();
  });

  // Permission / Demo buttons
  $('btnRetryCamera').addEventListener('click', startCamera);
  $('btnStartDemoMode').addEventListener('click', () => {
    state.isDemoMode = true;
    $('permissionOverlay').classList.add('hidden');
    showToast('Demo Mode Active');
  });

  setupViewfinderGestures();
}

async function bootstrap() {
  if (!initWebGL()) return;
  buildParticleDrawer();
  wireEvents();
  syncUI();
  await generateLensThumbnails();
  requestAnimationFrame(animationLoop);
  await startCamera();
}

bootstrap();
