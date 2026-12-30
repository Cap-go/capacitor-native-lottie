import type { SurfaceTelemetry } from '@capgo/capacitor-native-surface';

import type { LoadAnimationOptions, LottiePreset } from './definitions';
import type { WebLottieController } from './web-registry';

interface LottieKeyframe {
  t: number;
  s?: number[];
  e?: number[];
  o?: { x?: number | number[]; y?: number | number[] };
  i?: { x?: number | number[]; y?: number | number[] };
  h?: number;
}

interface LottieAnimProp {
  a?: number;
  k?: number | number[] | LottieKeyframe[];
}

interface LottieTransform {
  a?: LottieAnimProp;
  p?: LottieAnimProp;
  s?: LottieAnimProp;
  r?: LottieAnimProp;
  o?: LottieAnimProp;
}

interface LottieBezierData {
  v?: number[][];
  i?: number[][];
  o?: number[][];
  c?: boolean;
}

interface LottieShapeItem {
  ty?: string;
  it?: LottieShapeItem[];
  p?: LottieAnimProp;
  s?: LottieAnimProp;
  r?: LottieAnimProp;
  ir?: LottieAnimProp;
  or?: LottieAnimProp;
  pt?: LottieAnimProp;
  sy?: number;
  ks?: { k?: LottieBezierData | { t: number; s?: LottieBezierData[] }[] };
  c?: LottieAnimProp;
  o?: LottieAnimProp;
  w?: LottieAnimProp;
  lc?: number;
  lj?: number;
  a?: LottieAnimProp;
}

interface LottieLayer {
  ty?: number;
  ip?: number;
  op?: number;
  ks?: LottieTransform;
  shapes?: LottieShapeItem[];
  hd?: boolean;
}

interface LottieJsonDoc {
  w: number;
  h: number;
  fr: number;
  ip: number;
  op: number;
  layers: LottieLayer[];
}

interface BurstParticle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  angle: number;
  spin: number;
  hue: number;
  shape: number;
  age: number;
  life: number;
}

interface BurstRing {
  x: number;
  y: number;
  age: number;
  life: number;
  hue: number;
}

const VALID_PRESETS: LottiePreset[] = [
  'confetti-burst',
  'pulse-loader',
  'success-check',
  'orbital-rings',
  'waveform-eq',
];

const CONFETTI_PALETTE = ['#38bdf8', '#f472b6', '#fbbf24', '#34d399', '#a78bfa', '#fb7185', '#60a5fa'];

export function normalizePreset(preset?: string): LottiePreset {
  if (preset && (VALID_PRESETS as string[]).includes(preset)) {
    return preset as LottiePreset;
  }
  return 'confetti-burst';
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}

function easeOutCubic(t: number): number {
  const inv = 1 - clamp01(t);
  return 1 - inv * inv * inv;
}

function easeOutBack(t: number): number {
  const clamped = clamp01(t);
  const c1 = 1.70158;
  const c3 = c1 + 1;
  return 1 + c3 * Math.pow(clamped - 1, 3) + c1 * Math.pow(clamped - 1, 2);
}

function sampleCubicBezier(t: number, x1: number, y1: number, x2: number, y2: number): number {
  const clamped = clamp01(t);
  if (clamped <= 0) return 0;
  if (clamped >= 1) return 1;
  let u = clamped;
  for (let iter = 0; iter < 5; iter += 1) {
    const inv = 1 - u;
    const x = 3 * inv * inv * u * x1 + 3 * inv * u * u * x2 + u * u * u;
    const dx = 3 * inv * inv * x1 + 6 * inv * u * (x2 - x1) + 3 * u * u * (1 - x2);
    if (Math.abs(dx) < 1e-5) break;
    u = clamp01(u - (x - clamped) / dx);
  }
  const inv = 1 - u;
  return 3 * inv * inv * u * y1 + 3 * inv * u * u * y2 + u * u * u;
}

function readAxisValue(value: number | number[] | undefined, fallback: number): number {
  if (typeof value === 'number') return value;
  if (Array.isArray(value) && typeof value[0] === 'number') return value[0];
  return fallback;
}

function evalVectorProp(prop: LottieAnimProp | undefined, frame: number, fallback: number[]): number[] {
  if (prop?.k === undefined) return fallback;
  const raw = prop.k;
  if (typeof raw === 'number') return [raw];
  if (Array.isArray(raw) && raw.length > 0 && typeof raw[0] === 'number') {
    return raw as number[];
  }
  if (!Array.isArray(raw) || raw.length === 0) return fallback;

  const keyframes = raw as LottieKeyframe[];
  if (frame <= keyframes[0].t) return keyframes[0].s ?? fallback;
  const last = keyframes[keyframes.length - 1];
  if (frame >= last.t) return last.s ?? last.e ?? fallback;

  for (let idx = 0; idx < keyframes.length - 1; idx += 1) {
    const cur = keyframes[idx];
    const next = keyframes[idx + 1];
    if (frame >= cur.t && frame <= next.t) {
      const startVal = cur.s ?? fallback;
      if (cur.h === 1) return startVal;
      const endVal = cur.e ?? next.s ?? startVal;
      const span = Math.max(1e-5, next.t - cur.t);
      const linearT = clamp01((frame - cur.t) / span);
      const ox = readAxisValue(cur.o?.x, 0.33);
      const oy = readAxisValue(cur.o?.y, 0.33);
      const ix = readAxisValue(cur.i?.x, 0.67);
      const iy = readAxisValue(cur.i?.y, 0.67);
      const eased = sampleCubicBezier(linearT, ox, oy, ix, iy);
      const len = Math.max(startVal.length, endVal.length);
      const out: number[] = [];
      for (let comp = 0; comp < len; comp += 1) {
        const a = startVal[comp] ?? 0;
        const b = endVal[comp] ?? a;
        out.push(a + (b - a) * eased);
      }
      return out;
    }
  }
  return last.s ?? fallback;
}

function evalScalarProp(prop: LottieAnimProp | undefined, frame: number, fallback: number): number {
  const vec = evalVectorProp(prop, frame, [fallback]);
  return vec[0] ?? fallback;
}

function parseLottieJson(raw?: string): LottieJsonDoc | null {
  if (!raw || raw.trim().length === 0) return null;
  try {
    const parsed = JSON.parse(raw) as Partial<LottieJsonDoc>;
    if (!parsed || typeof parsed !== 'object') return null;
    const width = typeof parsed.w === 'number' && parsed.w > 0 ? parsed.w : 512;
    const height = typeof parsed.h === 'number' && parsed.h > 0 ? parsed.h : 512;
    const fr = typeof parsed.fr === 'number' && parsed.fr > 0 ? parsed.fr : 60;
    const ip = typeof parsed.ip === 'number' ? parsed.ip : 0;
    const op = typeof parsed.op === 'number' && parsed.op > ip ? parsed.op : ip + fr * 2;
    const layers = Array.isArray(parsed.layers) ? parsed.layers : [];
    return { w: width, h: height, fr, ip, op, layers };
  } catch {
    return null;
  }
}

function hash01(seed: number): number {
  const x = Math.sin(seed * 12.9898 + 78.233) * 43758.5453;
  return x - Math.floor(x);
}

/**
 * Interactive desktop Canvas2D fallback renderer for `@capgo/capacitor-native-lottie`.
 */
export class WebLottieCanvasRenderer implements WebLottieController {
  private readonly canvas: HTMLCanvasElement;
  private readonly alpha: boolean;
  private readonly forwardInput: boolean;
  private readonly onTelemetry?: (stats: SurfaceTelemetry) => void;

  private preset: LottiePreset = 'confetti-burst';
  private document: LottieJsonDoc | null = null;
  private loop = true;
  private speed = 1.0;
  private isPlaying = true;
  private progress = 0;

  private rafId: number | null = null;
  private started = false;
  private lastTickMs = 0;
  private lastStatsMs = 0;
  private frameCount = 0;
  private frameSeq = 0;

  private particles: BurstParticle[] = [];
  private rings: BurstRing[] = [];
  private dragging = false;
  private dragStartX = 0;
  private dragStartProgress = 0;
  private cleanupListeners: (() => void) | null = null;

  constructor(
    canvas: HTMLCanvasElement,
    options: {
      preset?: LottiePreset;
      animationJson?: string;
      loop?: boolean;
      speed?: number;
      autoplay?: boolean;
      alpha?: boolean;
      forwardInput?: boolean;
      onTelemetry?: (stats: SurfaceTelemetry) => void;
    },
  ) {
    this.canvas = canvas;
    this.alpha = options.alpha ?? true;
    this.forwardInput = options.forwardInput ?? true;
    this.onTelemetry = options.onTelemetry;
    this.loadAnimation({
      preset: options.preset,
      animationJson: options.animationJson,
      loop: options.loop,
      speed: options.speed,
      autoplay: options.autoplay,
    });
  }

  public start(): void {
    if (this.started) return;
    this.started = true;
    this.lastTickMs = performance.now();
    this.lastStatsMs = this.lastTickMs;
    this.syncCanvasSize();
    if (this.forwardInput) {
      this.attachPointerHandlers();
    }
    const tick = (now: number) => {
      if (!this.started) return;
      const dtSec = Math.min(0.1, Math.max(0, (now - this.lastTickMs) / 1000));
      this.lastTickMs = now;
      this.step(dtSec);
      this.render();
      this.emitTelemetry(now);
      this.rafId = requestAnimationFrame(tick);
    };
    this.rafId = requestAnimationFrame(tick);
  }

  public stop(): void {
    this.started = false;
    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
    this.cleanupListeners?.();
    this.cleanupListeners = null;
  }

  public syncCanvasSize(): void {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const rect = this.canvas.getBoundingClientRect();
    const width = Math.max(128, Math.round(((rect.width || 320) * dpr) / 2) * 2);
    const height = Math.max(128, Math.round(((rect.height || 240) * dpr) / 2) * 2);
    if (this.canvas.width !== width || this.canvas.height !== height) {
      this.canvas.width = width;
      this.canvas.height = height;
    }
  }

  public loadAnimation(options: Omit<LoadAnimationOptions, 'surfaceId'>): void {
    if (options.preset !== undefined) {
      this.preset = normalizePreset(options.preset);
    }
    if (options.animationJson !== undefined) {
      this.document = parseLottieJson(options.animationJson);
    } else if (options.preset !== undefined) {
      this.document = null;
    }
    if (options.loop !== undefined) {
      this.loop = Boolean(options.loop);
    }
    if (options.speed !== undefined && Number.isFinite(options.speed)) {
      this.speed = Math.min(8, Math.max(-8, options.speed));
    }
    if (options.autoplay !== undefined) {
      this.isPlaying = Boolean(options.autoplay);
    }
    this.progress = 0;
  }

  public play(): void {
    if (!this.loop && this.progress >= 0.999 && this.speed > 0) {
      this.progress = 0;
    } else if (!this.loop && this.progress <= 0.001 && this.speed < 0) {
      this.progress = 1;
    }
    this.isPlaying = true;
  }

  public pause(): void {
    this.isPlaying = false;
  }

  public seek(progress: number): void {
    this.progress = clamp01(progress);
  }

  public setSpeed(speed: number): void {
    this.speed = Math.min(8, Math.max(-8, speed));
  }

  public triggerBurst(normX = 0.5, normY = 0.5): void {
    const x = clamp01(normX);
    const y = clamp01(normY);
    const baseHue = (this.frameSeq * 17) % 360;
    this.rings.push({ x, y, age: 0, life: 0.75, hue: baseHue });
    for (let idx = 0; idx < 22; idx += 1) {
      const angle = (idx / 22) * Math.PI * 2 + (hash01(idx + this.frameSeq) - 0.5) * 0.25;
      const speed = 0.22 + hash01(idx * 3.1 + this.frameSeq) * 0.48;
      this.particles.push({
        x,
        y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed - 0.12,
        size: 5 + hash01(idx * 7.3) * 8,
        angle: hash01(idx * 5.7) * Math.PI * 2,
        spin: (hash01(idx * 11.1) - 0.5) * 14,
        hue: (baseHue + idx * 19) % 360,
        shape: idx % 3,
        age: 0,
        life: 0.7 + hash01(idx * 2.3) * 0.55,
      });
    }
    if (this.particles.length > 160) {
      this.particles.splice(0, this.particles.length - 160);
    }
  }

  private getDurationSeconds(): number {
    if (this.document) {
      return Math.max(0.25, (this.document.op - this.document.ip) / Math.max(1, this.document.fr));
    }
    switch (this.preset) {
      case 'confetti-burst':
        return 2.6;
      case 'pulse-loader':
        return 2.0;
      case 'success-check':
        return 2.2;
      case 'orbital-rings':
        return 3.6;
      case 'waveform-eq':
        return 2.4;
    }
  }

  private step(dtSec: number): void {
    if (this.isPlaying && !this.dragging) {
      const delta = (dtSec * this.speed) / this.getDurationSeconds();
      let next = this.progress + delta;
      if (this.loop) {
        next = ((next % 1) + 1) % 1;
      } else if (next >= 1) {
        next = 1;
        this.isPlaying = false;
      } else if (next <= 0) {
        next = 0;
        this.isPlaying = false;
      }
      this.progress = next;
    }

    for (let idx = this.particles.length - 1; idx >= 0; idx -= 1) {
      const p = this.particles[idx];
      p.age += dtSec;
      if (p.age >= p.life) {
        this.particles.splice(idx, 1);
        continue;
      }
      p.vy += 0.65 * dtSec;
      p.vx *= 1 - 0.8 * dtSec;
      p.x += p.vx * dtSec;
      p.y += p.vy * dtSec;
      p.angle += p.spin * dtSec;
    }

    for (let idx = this.rings.length - 1; idx >= 0; idx -= 1) {
      const ring = this.rings[idx];
      ring.age += dtSec;
      if (ring.age >= ring.life) {
        this.rings.splice(idx, 1);
      }
    }
  }

  private attachPointerHandlers(): void {
    const normPoint = (e: PointerEvent): [number, number] => {
      const rect = this.canvas.getBoundingClientRect();
      const nx = rect.width > 0 ? clamp01((e.clientX - rect.left) / rect.width) : 0.5;
      const ny = rect.height > 0 ? clamp01((e.clientY - rect.top) / rect.height) : 0.5;
      return [nx, ny];
    };

    const onDown = (e: PointerEvent) => {
      const [nx, ny] = normPoint(e);
      this.dragging = true;
      this.dragStartX = nx;
      this.dragStartProgress = this.progress;
      this.triggerBurst(nx, ny);
    };

    const onMove = (e: PointerEvent) => {
      if (!this.dragging) return;
      const [nx] = normPoint(e);
      const delta = nx - this.dragStartX;
      if (Math.abs(delta) > 0.015) {
        this.progress = (((this.dragStartProgress + delta) % 1) + 1) % 1;
      }
    };

    const onUp = () => {
      this.dragging = false;
    };

    this.canvas.addEventListener('pointerdown', onDown);
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onUp);

    this.cleanupListeners = () => {
      this.canvas.removeEventListener('pointerdown', onDown);
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onUp);
    };
  }

  private emitTelemetry(now: number): void {
    this.frameCount += 1;
    this.frameSeq += 1;
    const elapsed = now - this.lastStatsMs;
    if (elapsed < 500) return;
    const fps = Math.round((this.frameCount / (elapsed / 1000)) * 10) / 10;
    this.onTelemetry?.({
      fps,
      nativeEncodeMs: 0,
      webDecodeMs: 0.4,
      bitrateMbps: 0,
      frameSeq: this.frameSeq,
      droppedFrames: 0,
      width: this.canvas.width,
      height: this.canvas.height,
      stackedAlpha: this.alpha,
      rendererMode: 'web-fallback',
      codec: 'web-canvas2d-lottie',
    });
    this.frameCount = 0;
    this.lastStatsMs = now;
  }

  private render(): void {
    const ctx = this.canvas.getContext('2d', { alpha: true });
    if (!ctx) return;

    const w = this.canvas.width;
    const h = this.canvas.height;
    ctx.clearRect(0, 0, w, h);

    if (!this.alpha) {
      const bg = ctx.createLinearGradient(0, 0, w, h);
      bg.addColorStop(0, '#090e1a');
      bg.addColorStop(1, '#111c34');
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, w, h);
    }

    if (this.document) {
      this.drawLottieDocument(ctx, this.document, w, h);
    } else {
      switch (this.preset) {
        case 'confetti-burst':
          this.drawConfettiBurst(ctx, w, h, this.progress);
          break;
        case 'pulse-loader':
          this.drawPulseLoader(ctx, w, h, this.progress);
          break;
        case 'success-check':
          this.drawSuccessCheck(ctx, w, h, this.progress);
          break;
        case 'orbital-rings':
          this.drawOrbitalRings(ctx, w, h, this.progress);
          break;
        case 'waveform-eq':
          this.drawWaveformEq(ctx, w, h, this.progress);
          break;
      }
    }

    this.drawInteractiveBursts(ctx, w, h);
  }

  private drawConfettiBurst(ctx: CanvasRenderingContext2D, w: number, h: number, p: number): void {
    const cx = w * 0.5;
    const cy = h * 0.52;
    const scale = Math.min(w, h);

    // Shockwave ring
    if (p < 0.55) {
      const ringT = easeOutCubic(p / 0.55);
      const alpha = Math.max(0, 1 - p / 0.55);
      ctx.save();
      ctx.strokeStyle = `rgba(56, 189, 248, ${(alpha * 0.85).toFixed(3)})`;
      ctx.lineWidth = Math.max(2, scale * 0.018 * (1 - ringT * 0.7));
      ctx.beginPath();
      ctx.arc(cx, cy, scale * (0.06 + ringT * 0.36), 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // Center star emblem pop
    const popT = easeOutBack(Math.min(1, p * 3.5));
    const fadeOut = p > 0.82 ? Math.max(0, (1 - p) / 0.18) : 1;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.scale(popT, popT);
    ctx.rotate(p * Math.PI * 0.5);
    ctx.globalAlpha = fadeOut;
    const starGrad = ctx.createRadialGradient(0, 0, 2, 0, 0, scale * 0.12);
    starGrad.addColorStop(0, '#fef08a');
    starGrad.addColorStop(0.55, '#f59e0b');
    starGrad.addColorStop(1, '#ec4899');
    ctx.fillStyle = starGrad;
    this.traceStarPath(ctx, 0, 0, 5, scale * 0.11, scale * 0.048);
    ctx.fill();
    ctx.restore();

    // 44 deterministic vector confetti ribbons + shards
    for (let idx = 0; idx < 44; idx += 1) {
      const delay = hash01(idx * 1.7) * 0.14;
      const local = clamp01((p - delay) / (1 - delay));
      if (local <= 0) continue;

      const angle = (idx / 44) * Math.PI * 2 + (hash01(idx * 3.9) - 0.5) * 0.35;
      const velocity = (0.28 + hash01(idx * 5.3) * 0.38) * scale;
      const drag = 1 - Math.exp(-local * 2.8);
      const px = cx + Math.cos(angle) * velocity * drag;
      const py = cy + Math.sin(angle) * velocity * drag + scale * 0.34 * local * local;
      const alpha = local > 0.72 ? Math.max(0, (1 - local) / 0.28) : 1;
      const rot = angle + local * (4 + hash01(idx * 9.1) * 8);
      const flip = Math.cos(local * 11 + idx);

      ctx.save();
      ctx.translate(px, py);
      ctx.rotate(rot);
      ctx.scale(1, Math.max(0.25, Math.abs(flip)));
      ctx.globalAlpha = alpha;
      ctx.fillStyle = CONFETTI_PALETTE[idx % CONFETTI_PALETTE.length];

      const size = scale * (0.02 + hash01(idx * 6.7) * 0.022);
      if (idx % 3 === 0) {
        ctx.beginPath();
        ctx.roundRect(-size * 0.9, -size * 0.35, size * 1.8, size * 0.7, size * 0.25);
        ctx.fill();
      } else if (idx % 3 === 1) {
        ctx.beginPath();
        ctx.arc(0, 0, size * 0.48, 0, Math.PI * 2);
        ctx.fill();
      } else {
        ctx.beginPath();
        ctx.moveTo(0, -size * 0.7);
        ctx.lineTo(size * 0.65, size * 0.55);
        ctx.lineTo(-size * 0.65, size * 0.55);
        ctx.closePath();
        ctx.fill();
      }
      ctx.restore();
    }
  }

  private drawPulseLoader(ctx: CanvasRenderingContext2D, w: number, h: number, p: number): void {
    const cx = w * 0.5;
    const cy = h * 0.5;
    const scale = Math.min(w, h);
    const tau = Math.PI * 2;

    // 4 staggered expanding sonar rings
    for (let ring = 0; ring < 4; ring += 1) {
      const phase = (p + ring * 0.25) % 1;
      const eased = easeOutCubic(phase);
      const radius = scale * (0.08 + eased * 0.34);
      const alpha = Math.pow(1 - phase, 1.5);
      ctx.save();
      ctx.strokeStyle = `rgba(56, 189, 248, ${(alpha * 0.9).toFixed(3)})`;
      ctx.lineWidth = Math.max(2, scale * 0.016 * (1 - phase * 0.65));
      ctx.beginPath();
      ctx.arc(cx, cy, radius, 0, tau);
      ctx.stroke();
      ctx.restore();
    }

    // Sweeping arc ring
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(p * tau);
    ctx.strokeStyle = '#a78bfa';
    ctx.lineCap = 'round';
    ctx.lineWidth = Math.max(3, scale * 0.022);
    ctx.beginPath();
    ctx.arc(0, 0, scale * 0.2, 0, Math.PI * 1.15);
    ctx.stroke();
    ctx.restore();

    // 6 orbiting micro-dots
    for (let dot = 0; dot < 6; dot += 1) {
      const angle = p * tau + (dot / 6) * tau;
      const orbitR = scale * (0.26 + 0.025 * Math.sin(p * tau * 2 + dot));
      const dx = cx + Math.cos(angle) * orbitR;
      const dy = cy + Math.sin(angle) * orbitR;
      const dotR = scale * (0.014 + 0.006 * Math.sin(p * tau + dot * 1.1));
      ctx.fillStyle = dot % 2 === 0 ? '#38bdf8' : '#34d399';
      ctx.beginPath();
      ctx.arc(dx, dy, dotR, 0, tau);
      ctx.fill();
    }

    // Luminous breathing core
    const breathe = 1 + 0.12 * Math.sin(p * tau);
    const coreR = scale * 0.105 * breathe;
    const grad = ctx.createRadialGradient(cx - coreR * 0.3, cy - coreR * 0.3, coreR * 0.1, cx, cy, coreR * 1.25);
    grad.addColorStop(0, '#ffffff');
    grad.addColorStop(0.35, '#38bdf8');
    grad.addColorStop(0.75, '#6366f1');
    grad.addColorStop(1, 'rgba(99, 102, 241, 0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(cx, cy, coreR * 1.25, 0, tau);
    ctx.fill();
  }

  private drawSuccessCheck(ctx: CanvasRenderingContext2D, w: number, h: number, p: number): void {
    const cx = w * 0.5;
    const cy = h * 0.5;
    const scale = Math.min(w, h);
    const radius = scale * 0.27;

    const ringDraw = easeOutCubic(clamp01(p / 0.42));
    const fillAlpha = easeOutCubic(clamp01((p - 0.25) / 0.22));
    const checkDraw = easeOutCubic(clamp01((p - 0.36) / 0.3));
    const bounce = p > 0.6 && p < 0.85 ? 1 + 0.06 * Math.sin(((p - 0.6) / 0.25) * Math.PI) : 1;

    ctx.save();
    ctx.translate(cx, cy);
    ctx.scale(bounce, bounce);

    // Soft emerald halo
    if (fillAlpha > 0) {
      const halo = ctx.createRadialGradient(0, 0, radius * 0.4, 0, 0, radius * 1.45);
      halo.addColorStop(0, `rgba(16, 185, 129, ${(fillAlpha * 0.36).toFixed(3)})`);
      halo.addColorStop(1, 'rgba(16, 185, 129, 0)');
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(0, 0, radius * 1.45, 0, Math.PI * 2);
      ctx.fill();

      // Solid emerald badge disc
      const disc = ctx.createLinearGradient(-radius, -radius, radius, radius);
      disc.addColorStop(0, `rgba(52, 211, 153, ${(fillAlpha * 0.94).toFixed(3)})`);
      disc.addColorStop(1, `rgba(5, 150, 105, ${(fillAlpha * 0.96).toFixed(3)})`);
      ctx.fillStyle = disc;
      ctx.beginPath();
      ctx.arc(0, 0, radius * 0.92, 0, Math.PI * 2);
      ctx.fill();
    }

    // Animated outer ring stroke
    ctx.strokeStyle = '#6ee7b7';
    ctx.lineWidth = Math.max(4, scale * 0.03);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.arc(0, 0, radius, -Math.PI * 0.5, -Math.PI * 0.5 + ringDraw * Math.PI * 2);
    ctx.stroke();

    // Progressive checkmark stroke
    if (checkDraw > 0) {
      const p0x = -radius * 0.42;
      const p0y = radius * 0.03;
      const p1x = -radius * 0.1;
      const p1y = radius * 0.34;
      const p2x = radius * 0.45;
      const p2y = -radius * 0.28;

      ctx.strokeStyle = '#ffffff';
      ctx.lineWidth = Math.max(5, scale * 0.044);
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.beginPath();
      ctx.moveTo(p0x, p0y);
      const seg1 = clamp01(checkDraw / 0.42);
      ctx.lineTo(p0x + (p1x - p0x) * seg1, p0y + (p1y - p0y) * seg1);
      if (checkDraw > 0.42) {
        const seg2 = clamp01((checkDraw - 0.42) / 0.58);
        ctx.lineTo(p1x + (p2x - p1x) * seg2, p1y + (p2y - p1y) * seg2);
      }
      ctx.stroke();
    }

    // Celebratory radial sparks
    if (p > 0.52 && p < 0.95) {
      const sparkT = clamp01((p - 0.52) / 0.43);
      const sparkAlpha = Math.sin(sparkT * Math.PI);
      ctx.strokeStyle = `rgba(167, 243, 208, ${sparkAlpha.toFixed(3)})`;
      ctx.lineWidth = Math.max(2, scale * 0.015);
      ctx.lineCap = 'round';
      for (let idx = 0; idx < 12; idx += 1) {
        const angle = (idx / 12) * Math.PI * 2;
        const rInner = radius * (1.1 + sparkT * 0.22);
        const rOuter = radius * (1.22 + sparkT * 0.35);
        ctx.beginPath();
        ctx.moveTo(Math.cos(angle) * rInner, Math.sin(angle) * rInner);
        ctx.lineTo(Math.cos(angle) * rOuter, Math.sin(angle) * rOuter);
        ctx.stroke();
      }
    }

    ctx.restore();
  }

  private drawOrbitalRings(ctx: CanvasRenderingContext2D, w: number, h: number, p: number): void {
    const cx = w * 0.5;
    const cy = h * 0.5;
    const scale = Math.min(w, h);
    const tau = Math.PI * 2;

    const orbits = [
      { rx: scale * 0.36, ry: scale * 0.14, tilt: -0.45, color: '#38bdf8', phase: 0, speed: 1 },
      { rx: scale * 0.33, ry: scale * 0.15, tilt: 0.62, color: '#a78bfa', phase: 2.1, speed: -1 },
      { rx: scale * 0.28, ry: scale * 0.12, tilt: 1.57, color: '#f472b6', phase: 4.2, speed: 2 },
    ];

    // Glowing nucleus
    const coreGrad = ctx.createRadialGradient(cx - scale * 0.02, cy - scale * 0.02, 2, cx, cy, scale * 0.12);
    coreGrad.addColorStop(0, '#ffffff');
    coreGrad.addColorStop(0.38, '#38bdf8');
    coreGrad.addColorStop(0.8, '#4f46e5');
    coreGrad.addColorStop(1, 'rgba(79, 70, 229, 0)');
    ctx.fillStyle = coreGrad;
    ctx.beginPath();
    ctx.arc(cx, cy, scale * 0.12, 0, tau);
    ctx.fill();

    for (const orbit of orbits) {
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(orbit.tilt + Math.sin(p * tau) * 0.08);
      ctx.strokeStyle = orbit.color;
      ctx.globalAlpha = 0.45;
      ctx.lineWidth = Math.max(2, scale * 0.012);
      ctx.beginPath();
      ctx.ellipse(0, 0, orbit.rx, orbit.ry, 0, 0, tau);
      ctx.stroke();

      // Comet trail + planetary node
      const headAngle = p * tau * orbit.speed + orbit.phase;
      for (let step = 12; step >= 0; step -= 1) {
        const trailAngle = headAngle - step * 0.09 * Math.sign(orbit.speed);
        const tx = Math.cos(trailAngle) * orbit.rx;
        const ty = Math.sin(trailAngle) * orbit.ry;
        const depth = 0.72 + 0.28 * Math.sin(trailAngle);
        const frac = 1 - step / 13;
        ctx.globalAlpha = frac * (step === 0 ? 1 : 0.65);
        ctx.fillStyle = step === 0 ? '#ffffff' : orbit.color;
        ctx.beginPath();
        ctx.arc(tx, ty, scale * (step === 0 ? 0.026 : 0.018 * frac) * depth, 0, tau);
        ctx.fill();
      }
      ctx.restore();
    }
  }

  private drawWaveformEq(ctx: CanvasRenderingContext2D, w: number, h: number, p: number): void {
    const bars = 15;
    const scale = Math.min(w, h);
    const totalW = w * 0.74;
    const slotW = totalW / bars;
    const barW = slotW * 0.62;
    const startX = (w - totalW) * 0.5 + (slotW - barW) * 0.5;
    const centerY = h * 0.5;
    const maxBarH = h * 0.66;
    const tau = Math.PI * 2;

    for (let idx = 0; idx < bars; idx += 1) {
      const norm = idx / (bars - 1);
      const envelope = Math.sin(norm * Math.PI);
      const wave1 = Math.sin(p * tau * 2 + idx * 0.55) * 0.5 + 0.5;
      const wave2 = Math.cos(p * tau * 3 - idx * 0.85) * 0.5 + 0.5;
      const amp = 0.14 + (0.28 + 0.72 * envelope) * (wave1 * 0.62 + wave2 * 0.38);
      const barH = Math.max(barW, amp * maxBarH);
      const x = startX + idx * slotW;
      const y = centerY - barH * 0.5;

      const grad = ctx.createLinearGradient(x, y, x, y + barH);
      grad.addColorStop(0, '#38bdf8');
      grad.addColorStop(0.5, '#818cf8');
      grad.addColorStop(1, '#f472b6');

      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.roundRect(x, y, barW, barH, barW * 0.5);
      ctx.fill();

      // Floating peak cap
      const peakOffset = barH * 0.5 + scale * 0.025 + wave1 * scale * 0.025;
      ctx.fillStyle = 'rgba(248, 250, 252, 0.88)';
      ctx.beginPath();
      ctx.roundRect(x, centerY - peakOffset - barW * 0.35, barW, barW * 0.35, barW * 0.2);
      ctx.fill();
    }
  }

  private drawLottieDocument(ctx: CanvasRenderingContext2D, doc: LottieJsonDoc, w: number, h: number): void {
    const frame = doc.ip + this.progress * (doc.op - doc.ip);
    const scale = Math.min(w / Math.max(1, doc.w), h / Math.max(1, doc.h));
    const offsetX = (w - doc.w * scale) * 0.5;
    const offsetY = (h - doc.h * scale) * 0.5;

    ctx.save();
    ctx.translate(offsetX, offsetY);
    ctx.scale(scale, scale);

    // Draw layers in reverse (Lottie bottom-most layer is last in array)
    for (let idx = doc.layers.length - 1; idx >= 0; idx -= 1) {
      const layer = doc.layers[idx];
      if (layer.hd || layer.ty !== 4 || !Array.isArray(layer.shapes)) continue;
      const layerIn = layer.ip ?? doc.ip;
      const layerOut = layer.op ?? doc.op;
      if (frame < layerIn || frame > layerOut) continue;

      ctx.save();
      this.applyTransform(ctx, layer.ks, frame);
      this.drawShapeItems(ctx, layer.shapes, frame);
      ctx.restore();
    }

    ctx.restore();
  }

  private applyTransform(ctx: CanvasRenderingContext2D, ks: LottieTransform | undefined, frame: number): void {
    if (!ks) return;
    const pos = evalVectorProp(ks.p, frame, [0, 0]);
    const anchor = evalVectorProp(ks.a, frame, [0, 0]);
    const scale = evalVectorProp(ks.s, frame, [100, 100]);
    const rot = evalScalarProp(ks.r, frame, 0);
    const opacity = clamp01(evalScalarProp(ks.o, frame, 100) / 100);

    ctx.globalAlpha *= opacity;
    ctx.translate(pos[0] ?? 0, pos[1] ?? 0);
    if (rot !== 0) {
      ctx.rotate((rot * Math.PI) / 180);
    }
    ctx.scale((scale[0] ?? 100) / 100, (scale[1] ?? 100) / 100);
    ctx.translate(-(anchor[0] ?? 0), -(anchor[1] ?? 0));
  }

  private drawShapeItems(ctx: CanvasRenderingContext2D, items: LottieShapeItem[], frame: number): void {
    const geomItems: LottieShapeItem[] = [];
    const paintItems: LottieShapeItem[] = [];
    let groupTransform: LottieTransform | undefined;

    for (const item of items) {
      if (item.ty === 'tr') {
        groupTransform = item;
      } else if (item.ty === 'fl' || item.ty === 'st') {
        paintItems.push(item);
      } else if (item.ty === 'gr') {
        ctx.save();
        if (Array.isArray(item.it)) {
          this.drawShapeItems(ctx, item.it, frame);
        }
        ctx.restore();
      } else {
        geomItems.push(item);
      }
    }

    if (groupTransform) {
      this.applyTransform(ctx, groupTransform, frame);
    }

    if (geomItems.length === 0 || paintItems.length === 0) return;

    ctx.beginPath();
    for (const geom of geomItems) {
      this.traceLottieGeometry(ctx, geom, frame);
    }

    for (const paint of paintItems) {
      const color = evalVectorProp(paint.c, frame, [1, 1, 1]);
      const r = Math.round(clamp01(color[0] ?? 1) * 255);
      const g = Math.round(clamp01(color[1] ?? 1) * 255);
      const b = Math.round(clamp01(color[2] ?? 1) * 255);
      const a = clamp01(evalScalarProp(paint.o, frame, 100) / 100);
      const rgba = `rgba(${r}, ${g}, ${b}, ${a.toFixed(3)})`;

      if (paint.ty === 'fl') {
        ctx.fillStyle = rgba;
        ctx.fill();
      } else if (paint.ty === 'st') {
        ctx.strokeStyle = rgba;
        ctx.lineWidth = Math.max(0.5, evalScalarProp(paint.w, frame, 2));
        ctx.lineCap = paint.lc === 2 ? 'round' : paint.lc === 3 ? 'square' : 'butt';
        ctx.lineJoin = paint.lj === 2 ? 'round' : paint.lj === 3 ? 'bevel' : 'miter';
        ctx.stroke();
      }
    }
  }

  private traceLottieGeometry(ctx: CanvasRenderingContext2D, geom: LottieShapeItem, frame: number): void {
    if (geom.ty === 'el') {
      const pos = evalVectorProp(geom.p, frame, [0, 0]);
      const size = evalVectorProp(geom.s, frame, [100, 100]);
      ctx.ellipse(
        pos[0] ?? 0,
        pos[1] ?? 0,
        Math.abs(size[0] ?? 0) * 0.5,
        Math.abs(size[1] ?? 0) * 0.5,
        0,
        0,
        Math.PI * 2,
      );
      return;
    }

    if (geom.ty === 'rc') {
      const pos = evalVectorProp(geom.p, frame, [0, 0]);
      const size = evalVectorProp(geom.s, frame, [100, 100]);
      const rad = Math.max(0, evalScalarProp(geom.r, frame, 0));
      const rw = Math.abs(size[0] ?? 0);
      const rh = Math.abs(size[1] ?? 0);
      ctx.roundRect((pos[0] ?? 0) - rw * 0.5, (pos[1] ?? 0) - rh * 0.5, rw, rh, Math.min(rad, rw * 0.5, rh * 0.5));
      return;
    }

    if (geom.ty === 'sr') {
      const pos = evalVectorProp(geom.p, frame, [0, 0]);
      const points = Math.max(3, Math.round(evalScalarProp(geom.pt, frame, 5)));
      const outerR = evalScalarProp(geom.or, frame, 60);
      const innerR = geom.sy === 2 ? outerR : evalScalarProp(geom.ir, frame, outerR * 0.48);
      const rot = (evalScalarProp(geom.r, frame, 0) * Math.PI) / 180;
      this.traceStarPath(ctx, pos[0] ?? 0, pos[1] ?? 0, points, outerR, innerR, rot);
      return;
    }

    if (geom.ty === 'sh' && geom.ks?.k) {
      let data: LottieBezierData | undefined;
      if (Array.isArray(geom.ks.k)) {
        data = geom.ks.k[0]?.s?.[0];
      } else {
        data = geom.ks.k;
      }
      const verts = data?.v;
      if (!verts || verts.length < 2) return;
      const inTan = data?.i ?? [];
      const outTan = data?.o ?? [];
      ctx.moveTo(verts[0][0], verts[0][1]);
      for (let idx = 1; idx < verts.length; idx += 1) {
        const prev = verts[idx - 1];
        const curr = verts[idx];
        const cp1x = prev[0] + (outTan[idx - 1]?.[0] ?? 0);
        const cp1y = prev[1] + (outTan[idx - 1]?.[1] ?? 0);
        const cp2x = curr[0] + (inTan[idx]?.[0] ?? 0);
        const cp2y = curr[1] + (inTan[idx]?.[1] ?? 0);
        ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, curr[0], curr[1]);
      }
      if (data?.c) {
        const last = verts[verts.length - 1];
        const first = verts[0];
        const cp1x = last[0] + (outTan[verts.length - 1]?.[0] ?? 0);
        const cp1y = last[1] + (outTan[verts.length - 1]?.[1] ?? 0);
        const cp2x = first[0] + (inTan[0]?.[0] ?? 0);
        const cp2y = first[1] + (inTan[0]?.[1] ?? 0);
        ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, first[0], first[1]);
        ctx.closePath();
      }
    }
  }

  private traceStarPath(
    ctx: CanvasRenderingContext2D,
    cx: number,
    cy: number,
    points: number,
    outerR: number,
    innerR: number,
    rotation = 0,
  ): void {
    const total = points * 2;
    for (let idx = 0; idx < total; idx += 1) {
      const r = idx % 2 === 0 ? outerR : innerR;
      const angle = rotation - Math.PI * 0.5 + (idx / total) * Math.PI * 2;
      const px = cx + Math.cos(angle) * r;
      const py = cy + Math.sin(angle) * r;
      if (idx === 0) {
        ctx.moveTo(px, py);
      } else {
        ctx.lineTo(px, py);
      }
    }
    ctx.closePath();
  }

  private drawInteractiveBursts(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const scale = Math.min(w, h);
    for (const ring of this.rings) {
      const t = clamp01(ring.age / ring.life);
      const alpha = (1 - t) * 0.85;
      ctx.save();
      ctx.strokeStyle = `hsla(${ring.hue}, 90%, 70%, ${alpha.toFixed(3)})`;
      ctx.lineWidth = Math.max(2, scale * 0.014 * (1 - t * 0.6));
      ctx.beginPath();
      ctx.arc(ring.x * w, ring.y * h, scale * (0.03 + easeOutCubic(t) * 0.28), 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    for (const p of this.particles) {
      const t = clamp01(p.age / p.life);
      const alpha = 1 - t;
      ctx.save();
      ctx.translate(p.x * w, p.y * h);
      ctx.rotate(p.angle);
      ctx.globalAlpha = alpha;
      ctx.fillStyle = `hsl(${p.hue}, 92%, 65%)`;
      if (p.shape === 0) {
        ctx.fillRect(-p.size * 0.8, -p.size * 0.35, p.size * 1.6, p.size * 0.7);
      } else if (p.shape === 1) {
        ctx.beginPath();
        ctx.arc(0, 0, p.size * 0.45, 0, Math.PI * 2);
        ctx.fill();
      } else {
        ctx.beginPath();
        ctx.moveTo(0, -p.size * 0.65);
        ctx.lineTo(p.size * 0.6, p.size * 0.55);
        ctx.lineTo(-p.size * 0.6, p.size * 0.55);
        ctx.closePath();
        ctx.fill();
      }
      ctx.restore();
    }
  }
}
