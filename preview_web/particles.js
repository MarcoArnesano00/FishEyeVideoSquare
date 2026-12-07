// ============================================================================
// Simulatore Particellare dt-indipendente (port 1:1 di ParticleSystem.swift)
// ============================================================================

function hexToRgba(hex) {
  return [
    ((hex >> 16) & 0xff) / 255.0,
    ((hex >> 8) & 0xff) / 255.0,
    (hex & 0xff) / 255.0,
    1.0
  ];
}

export const PARTICLE_EFFECTS = [
  { id: 0, name: 'None', shortLabel: 'None', maxCount: 0, sizeRange: [0, 0], blend: 'premult', previewHex: '#9E9E9E', icon: '⊘', palette: [] },
  { id: 1, name: 'Star', shortLabel: 'Star', maxCount: 90, sizeRange: [0.022, 0.065], blend: 'additive', previewHex: '#FFE066', icon: '★', palette: [0xFFF8CC, 0xFFE066, 0xFFFFFF, 0xFFD180].map(hexToRgba) },
  { id: 2, name: 'Snow', shortLabel: 'Snow', maxCount: 120, sizeRange: [0.016, 0.055], blend: 'premult', previewHex: '#D9F0FF', icon: '❄', palette: [0xFFFFFF, 0xEBF7FF, 0xD9F0FF].map(hexToRgba) },
  { id: 3, name: 'Light', shortLabel: 'Light', maxCount: 65, sizeRange: [0.045, 0.145], blend: 'additive', previewHex: '#A3ECFF', icon: '✦', palette: [0xFFE5A3, 0xA3ECFF, 0xFFC2DE, 0xFFFDF5].map(hexToRgba) },
  { id: 4, name: 'Maple Leaf', shortLabel: 'Maple', maxCount: 45, sizeRange: [0.045, 0.095], blend: 'premult', previewHex: '#E86F1C', icon: '🍁', palette: [0xD9381E, 0xE86F1C, 0xF2A922, 0xB82814].map(hexToRgba) },
  { id: 5, name: 'Heart', shortLabel: 'Heart', maxCount: 55, sizeRange: [0.032, 0.078], blend: 'premult', previewHex: '#FF4D79', icon: '♥', palette: [0xFF4D79, 0xFF7A9E, 0xE62E5C, 0xFFB3C6].map(hexToRgba) },
  { id: 6, name: 'Butterfly', shortLabel: 'Butterfly', maxCount: 28, sizeRange: [0.048, 0.092], blend: 'premult', previewHex: '#5CD6FF', icon: '🦋', palette: [0x5CD6FF, 0xC78BFF, 0xFFD44D, 0xFF88A8].map(hexToRgba) },
  { id: 7, name: 'Flower', shortLabel: 'Flower', maxCount: 55, sizeRange: [0.036, 0.082], blend: 'premult', previewHex: '#FFB7C5', icon: '🌸', palette: [0xFFB7C5, 0xFFF0F5, 0xFFD1DC, 0xFFA3B8].map(hexToRgba) },
  { id: 8, name: 'Clover', shortLabel: 'Clover', maxCount: 48, sizeRange: [0.038, 0.080], blend: 'premult', previewHex: '#2ECC71', icon: '🍀', palette: [0x2ECC71, 0x58D68D, 0x82E0AA, 0x27AE60].map(hexToRgba) }
];

function smoothstep(e0, e1, x) {
  const t = Math.min(Math.max((x - e0) / Math.max(e1 - e0, 1e-5), 0), 1);
  return t * t * (3 - 2 * t);
}

export class ParticleSimulator {
  constructor() {
    this.maxPool = 120;
    this.effect = PARTICLE_EFFECTS[0];
    this.density = 0.50;
    this.particles = [];
    this.lastTime = 0;
    // 12 float per istanza (48 byte)
    this.instanceData = new Float32Array(this.maxPool * 12);
  }

  setEffect(effectId) {
    const next = PARTICLE_EFFECTS.find(e => e.id === effectId) || PARTICLE_EFFECTS[0];
    if (next.id === this.effect.id) return;
    this.effect = next;
    this.particles = [];
    if (next.id === 0) return;
    const count = Math.min(next.maxCount, this.maxPool);
    for (let i = 0; i < count; i++) {
      this.particles.push(this._spawn(next, true));
    }
  }

  setDensity(value) {
    this.density = Math.min(Math.max(value, 0), 1);
  }

  stepAndPack(nowSeconds) {
    let dt = this.lastTime === 0 ? (1 / 60) : Math.min(Math.max(0, nowSeconds - this.lastTime), 1 / 15);
    this.lastTime = nowSeconds;

    if (this.effect.id === 0 || this.density <= 0.005 || this.particles.length === 0) {
      return 0;
    }

    const eff = this.effect;
    const maxCount = Math.max(eff.maxCount, 1);
    let outCount = 0;

    for (let i = 0; i < this.particles.length; i++) {
      const p = this.particles[i];
      this._updateParticle(p, eff, dt);

      const ti = i / maxCount;
      const densityAlpha = smoothstep(ti - 0.06, ti + 0.06, this.density);
      if (densityAlpha <= 0.003) continue;

      const lifeFrac = p.life / Math.max(p.maxLife, 0.01);
      const lifeFade = smoothstep(0.0, 0.12, lifeFrac) * (1.0 - smoothstep(0.88, 1.0, lifeFrac));
      const edgeFadeX = 1.0 - smoothstep(0.92, 1.18, Math.abs(p.x));
      const edgeFadeY = 1.0 - smoothstep(0.92, 1.18, Math.abs(p.y));
      const finalAlpha = densityAlpha * lifeFade * edgeFadeX * edgeFadeY;
      if (finalAlpha <= 0.003) continue;

      const o = outCount * 12;
      this.instanceData[o + 0] = p.x;
      this.instanceData[o + 1] = p.y;
      this.instanceData[o + 2] = p.size;
      this.instanceData[o + 3] = p.rot;
      this.instanceData[o + 4] = p.color[0];
      this.instanceData[o + 5] = p.color[1];
      this.instanceData[o + 6] = p.color[2];
      this.instanceData[o + 7] = p.color[3];
      this.instanceData[o + 8] = finalAlpha;
      this.instanceData[o + 9] = p.phase;
      this.instanceData[o + 10] = eff.id;
      this.instanceData[o + 11] = p.seed;
      outCount++;
    }
    return outCount;
  }

  _rand(min, max) {
    return min + Math.random() * (max - min);
  }

  _updateParticle(p, eff, dt) {
    p.life += dt;
    p.phase += dt;

    switch (eff.id) {
      case 1: // Star
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.rot += p.angVel * dt;
        break;
      case 2: // Snow
        p.x += (p.vx + Math.sin(p.phase * p.swayFreq) * p.swayAmp) * dt;
        p.y += p.vy * dt;
        p.rot += p.angVel * dt;
        break;
      case 3: // Light
        p.x += (p.vx + Math.cos(p.phase * p.swayFreq) * p.swayAmp) * dt;
        p.y += p.vy * dt;
        break;
      case 4: // Maple Leaf
        p.x += (p.vx + Math.sin(p.phase * p.swayFreq) * p.swayAmp) * dt;
        p.y += p.vy * dt;
        p.rot += p.angVel * dt;
        break;
      case 5: // Heart
        p.x += (p.vx + Math.sin(p.phase * p.swayFreq) * p.swayAmp) * dt;
        p.y += p.vy * dt;
        p.rot = Math.sin(p.phase * 1.8) * 0.28;
        break;
      case 6: { // Butterfly
        const vx = p.vx + Math.sin(p.phase * p.swayFreq) * p.swayAmp;
        const vy = p.vy + Math.cos(p.phase * p.swayFreq * 0.7) * (p.swayAmp * 0.45);
        p.x += vx * dt;
        p.y += vy * dt;
        p.rot = Math.atan2(vy, vx) - Math.PI * 0.5;
        break;
      }
      case 7: // Flower
      case 8: // Clover
        p.x += (p.vx + Math.sin(p.phase * p.swayFreq) * p.swayAmp) * dt;
        p.y += p.vy * dt;
        p.rot += p.angVel * dt;
        break;
    }

    if (Math.abs(p.x) > 1.24 || Math.abs(p.y) > 1.24 || p.life >= p.maxLife) {
      Object.assign(p, this._spawn(eff, false));
    }
  }

  _spawn(eff, initialSpread) {
    const color = eff.palette[Math.floor(Math.random() * eff.palette.length)] || [1, 1, 1, 1];
    const size = this._rand(eff.sizeRange[0], eff.sizeRange[1]);
    const phase = this._rand(0, Math.PI * 2);
    const seed = Math.random();

    switch (eff.id) {
      case 1: {
        const maxLife = this._rand(4.5, 9.0);
        return { x: this._rand(-0.98, 0.98), y: this._rand(-0.98, 0.98), vx: this._rand(-0.05, 0.05), vy: this._rand(-0.06, 0.08), size, rot: this._rand(0, 6.28), angVel: this._rand(-0.6, 0.6), color, phase, swayAmp: 0, swayFreq: 0, seed, life: initialSpread ? this._rand(0, maxLife) : 0, maxLife };
      }
      case 2: {
        const maxLife = this._rand(5.0, 10.0);
        return { x: this._rand(-1.05, 1.05), y: initialSpread ? this._rand(-1.05, 1.05) : this._rand(1.04, 1.18), vx: this._rand(-0.04, 0.04), vy: -this._rand(0.28, 0.72), size, rot: this._rand(0, 6.28), angVel: this._rand(-1.2, 1.2), color, phase, swayAmp: 0.12, swayFreq: 2.2, seed, life: initialSpread ? this._rand(0, maxLife * 0.7) : 0, maxLife };
      }
      case 3: {
        const maxLife = this._rand(5.5, 11.0);
        return { x: this._rand(-0.95, 0.95), y: initialSpread ? this._rand(-0.95, 0.95) : this._rand(-1.14, -0.95), vx: this._rand(-0.06, 0.06), vy: this._rand(0.06, 0.24), size, rot: 0, angVel: 0, color, phase, swayAmp: 0.08, swayFreq: 1.1, seed, life: initialSpread ? this._rand(0, maxLife) : 0, maxLife };
      }
      case 4: {
        const maxLife = this._rand(5.5, 9.5);
        return { x: this._rand(-1.05, 1.05), y: initialSpread ? this._rand(-1.0, 1.0) : this._rand(1.06, 1.18), vx: this._rand(-0.06, 0.06), vy: -this._rand(0.32, 0.60), size, rot: this._rand(0, 6.28), angVel: this._rand(-1.8, 1.8), color, phase, swayAmp: 0.28, swayFreq: 1.8, seed, life: initialSpread ? this._rand(0, maxLife * 0.7) : 0, maxLife };
      }
      case 5: {
        const maxLife = this._rand(4.5, 8.5);
        return { x: this._rand(-0.98, 0.98), y: initialSpread ? this._rand(-1.0, 1.0) : this._rand(-1.16, -1.02), vx: this._rand(-0.04, 0.04), vy: this._rand(0.24, 0.56), size, rot: 0, angVel: 0, color, phase, swayAmp: 0.16, swayFreq: 2.0, seed, life: initialSpread ? this._rand(0, maxLife * 0.7) : 0, maxLife };
      }
      case 6: {
        const maxLife = this._rand(6.0, 11.0);
        const spawnLeft = Math.random() < 0.5;
        const dirX = initialSpread ? (Math.random() < 0.5 ? 1 : -1) : (spawnLeft ? 1 : -1);
        return { x: initialSpread ? this._rand(-0.95, 0.95) : (spawnLeft ? -1.12 : 1.12), y: initialSpread ? this._rand(-0.95, 0.95) : this._rand(-0.95, 0.25), vx: dirX * this._rand(0.14, 0.32), vy: this._rand(0.16, 0.44), size, rot: 0, angVel: 0, color, phase, swayAmp: 0.24, swayFreq: 2.2, seed, life: initialSpread ? this._rand(0, maxLife * 0.6) : 0, maxLife };
      }
      case 7: {
        const maxLife = this._rand(5.0, 9.0);
        return { x: initialSpread ? this._rand(-1.05, 1.05) : this._rand(-1.15, 0.85), y: initialSpread ? this._rand(-1.05, 1.05) : this._rand(1.04, 1.18), vx: this._rand(0.12, 0.28), vy: -this._rand(0.28, 0.52), size, rot: this._rand(0, 6.28), angVel: this._rand(-1.5, 1.5), color, phase, swayAmp: 0.14, swayFreq: 1.6, seed, life: initialSpread ? this._rand(0, maxLife * 0.7) : 0, maxLife };
      }
      case 8:
      default: {
        const maxLife = this._rand(6.0, 10.5);
        return { x: this._rand(-1.02, 1.02), y: initialSpread ? this._rand(-1.0, 1.0) : this._rand(1.05, 1.18), vx: this._rand(-0.04, 0.04), vy: -this._rand(0.20, 0.44), size, rot: this._rand(0, 6.28), angVel: this._rand(-1.3, 1.3), color, phase, swayAmp: 0.20, swayFreq: 1.5, seed, life: initialSpread ? this._rand(0, maxLife * 0.7) : 0, maxLife };
      }
    }
  }
}
