import type { SurfaceTelemetry } from '@capgo/capacitor-native-surface';

import type { LoadAnimationOptions } from './definitions';
import { NativeLottieSurface } from './lottie-surface';
import { normalizePreset } from './lottie-web-renderer';

/**
 * Zero-framework Custom Element: `<native-lottie-canvas preset="success-check" alpha></native-lottie-canvas>`
 * Renders native GPU vector, Lottie JSON, and particle animations with stacked RGB+Alpha transparency.
 */
export class NativeLottieElement extends HTMLElement {
  private readonly canvas: HTMLCanvasElement;
  private surface: NativeLottieSurface | null = null;

  static get observedAttributes(): string[] {
    return ['preset', 'animation-json', 'loop', 'speed', 'autoplay', 'fps', 'bitrate', 'alpha', 'surface-id'];
  }

  constructor() {
    super();
    const shadow = this.attachShadow({ mode: 'open' });
    const style = document.createElement('style');
    style.textContent = `
      :host {
        display: block;
        position: relative;
        overflow: hidden;
        touch-action: none;
      }
      canvas {
        display: block;
        width: 100%;
        height: 100%;
        touch-action: none;
      }
    `;
    this.canvas = document.createElement('canvas');
    shadow.append(style, this.canvas);
  }

  public get surfaceId(): string | undefined {
    return this.surface?.surfaceId;
  }

  connectedCallback(): void {
    void this.restart();
  }

  disconnectedCallback(): void {
    void this.surface?.stop();
    this.surface = null;
  }

  attributeChangedCallback(name: string, oldValue: string | null, newValue: string | null): void {
    if (!this.isConnected || oldValue === newValue) {
      return;
    }
    if (this.surface && (name === 'preset' || name === 'animation-json' || name === 'loop' || name === 'speed')) {
      void this.applyLiveAttributes();
      return;
    }
    void this.restart();
  }

  public async restart(): Promise<void> {
    if (this.surface) {
      await this.surface.stop();
      this.surface = null;
    }

    const preset = normalizePreset(this.getAttribute('preset') ?? undefined);
    const animationJson = this.getAttribute('animation-json') ?? undefined;
    const loopAttr = this.getAttribute('loop');
    const loop = loopAttr === null ? true : loopAttr !== 'false';
    const speedRaw = Number(this.getAttribute('speed') ?? '1');
    const speed = Number.isFinite(speedRaw) ? speedRaw : 1;
    const autoplayAttr = this.getAttribute('autoplay');
    const autoplay = autoplayAttr === null ? true : autoplayAttr !== 'false';
    const fpsRaw = Number(this.getAttribute('fps') ?? '60');
    const fps = Number.isFinite(fpsRaw) ? fpsRaw : 60;
    const bitrateRaw = Number(this.getAttribute('bitrate') ?? '12000000');
    const bitrate = Number.isFinite(bitrateRaw) ? bitrateRaw : 12_000_000;
    const alphaAttr = this.getAttribute('alpha');
    const alpha = alphaAttr === null ? true : alphaAttr !== 'false';
    const surfaceId = this.getAttribute('surface-id') ?? undefined;

    this.surface = new NativeLottieSurface(this.canvas, {
      surfaceId,
      preset,
      animationJson,
      loop,
      speed,
      autoplay,
      fps,
      bitrate,
      alpha,
      onTelemetry: (stats: SurfaceTelemetry) => {
        this.dispatchEvent(new CustomEvent('telemetry', { detail: stats }));
      },
      onError: (err: Error) => {
        this.dispatchEvent(new CustomEvent('surface-error', { detail: err }));
      },
    });

    await this.surface.start();
  }

  public async loadAnimation(options: Omit<LoadAnimationOptions, 'surfaceId'>): Promise<void> {
    await this.surface?.loadAnimation(options);
  }

  public async play(): Promise<void> {
    await this.surface?.play();
  }

  public async pause(): Promise<void> {
    await this.surface?.pause();
  }

  public async seek(progress: number): Promise<void> {
    await this.surface?.seek(progress);
  }

  public async setSpeed(speed: number): Promise<void> {
    await this.surface?.setSpeed(speed);
  }

  public async triggerBurst(x = 0.5, y = 0.5): Promise<void> {
    await this.surface?.triggerBurst(x, y);
  }

  private async applyLiveAttributes(): Promise<void> {
    if (!this.surface) return;
    const preset = normalizePreset(this.getAttribute('preset') ?? undefined);
    const animationJson = this.getAttribute('animation-json') ?? '';
    const loopAttr = this.getAttribute('loop');
    const loop = loopAttr === null ? true : loopAttr !== 'false';
    const speedRaw = Number(this.getAttribute('speed') ?? '1');
    const speed = Number.isFinite(speedRaw) ? speedRaw : 1;
    await this.surface.loadAnimation({
      preset,
      animationJson,
      loop,
      speed,
    });
  }
}

export function defineNativeLottieElement(tagName = 'native-lottie-canvas'): void {
  if (typeof customElements !== 'undefined' && !customElements.get(tagName)) {
    customElements.define(tagName, NativeLottieElement);
  }
}
