import { Capacitor } from '@capacitor/core';
import { NativeSurfaceClient } from '@capgo/capacitor-native-surface';
import type { SendSurfaceCommandResult } from '@capgo/capacitor-native-surface';

import type { LoadAnimationOptions, NativeLottieSurfaceOptions } from './definitions';
import { normalizePreset, WebLottieCanvasRenderer } from './lottie-web-renderer';
import { registerWebLottieController, unregisterWebLottieController } from './web-registry';

/**
 * High-level wrapper managing a native GPU Lottie/vector surface (`producer: 'native-lottie'`)
 * with stacked RGB+Alpha transparency (`alpha: true` by default) and interactive Canvas2D web fallback.
 */
export class NativeLottieSurface {
  public readonly surfaceId: string;
  private readonly canvas: HTMLCanvasElement;
  private readonly options: NativeLottieSurfaceOptions;

  private surfaceClient: NativeSurfaceClient | null = null;
  private webRenderer: WebLottieCanvasRenderer | null = null;
  private webResizeObserver: ResizeObserver | null = null;
  private started = false;

  constructor(canvas: HTMLCanvasElement, options: NativeLottieSurfaceOptions = {}) {
    this.canvas = canvas;
    this.options = options;
    this.surfaceId = options.surfaceId ?? `lottie_${Math.random().toString(36).slice(2, 10)}`;
  }

  public async start(): Promise<void> {
    if (this.started) return;
    this.started = true;

    const alpha = this.options.alpha ?? true;
    const preset = normalizePreset(this.options.preset);
    const loop = this.options.loop ?? true;
    const speed = this.options.speed ?? 1.0;
    const autoplay = this.options.autoplay ?? true;

    if (!Capacitor.isNativePlatform()) {
      const renderer = new WebLottieCanvasRenderer(this.canvas, {
        preset,
        animationJson: this.options.animationJson,
        loop,
        speed,
        autoplay,
        alpha,
        forwardInput: this.options.forwardInput ?? true,
        onTelemetry: this.options.onTelemetry,
      });
      this.webRenderer = renderer;
      registerWebLottieController(this.surfaceId, renderer);
      renderer.start();

      if (this.options.autoResize !== false && typeof ResizeObserver !== 'undefined') {
        this.webResizeObserver = new ResizeObserver(() => {
          renderer.syncCanvasSize();
        });
        this.webResizeObserver.observe(this.canvas);
      }
      return;
    }

    const producerOptions: Record<string, string> = {
      preset,
      loop: loop ? 'true' : 'false',
      speed: String(speed),
      autoplay: autoplay ? 'true' : 'false',
    };
    if (this.options.animationJson) {
      producerOptions.animationJson = this.options.animationJson;
    }

    this.surfaceClient = new NativeSurfaceClient(this.canvas, {
      surfaceId: this.surfaceId,
      producer: 'native-lottie',
      width: this.options.width,
      height: this.options.height,
      fps: this.options.fps ?? 60,
      bitrate: this.options.bitrate ?? 12_000_000,
      alpha,
      useWorker: this.options.useWorker ?? true,
      forwardInput: this.options.forwardInput ?? true,
      autoResize: this.options.autoResize ?? true,
      options: producerOptions,
      onTelemetry: this.options.onTelemetry,
      onError: this.options.onError,
    });

    await this.surfaceClient.start();
  }

  public async stop(): Promise<void> {
    if (!this.started) return;
    this.started = false;

    this.webResizeObserver?.disconnect();
    this.webResizeObserver = null;

    if (this.webRenderer) {
      unregisterWebLottieController(this.surfaceId);
      this.webRenderer.stop();
      this.webRenderer = null;
    }

    if (this.surfaceClient) {
      await this.surfaceClient.stop();
      this.surfaceClient = null;
    }
  }

  public async loadAnimation(options: Omit<LoadAnimationOptions, 'surfaceId'>): Promise<void> {
    if (this.webRenderer) {
      this.webRenderer.loadAnimation(options);
      return;
    }
    const payload: Record<string, string> = {};
    if (options.preset !== undefined) payload.preset = normalizePreset(options.preset);
    if (options.animationJson !== undefined) payload.animationJson = options.animationJson;
    if (options.loop !== undefined) payload.loop = options.loop ? 'true' : 'false';
    if (options.speed !== undefined) payload.speed = String(options.speed);
    if (options.autoplay !== undefined) payload.autoplay = options.autoplay ? 'true' : 'false';
    await this.sendCommand('loadAnimation', payload);
  }

  public async play(): Promise<void> {
    if (this.webRenderer) {
      this.webRenderer.play();
      return;
    }
    await this.sendCommand('play');
  }

  public async pause(): Promise<void> {
    if (this.webRenderer) {
      this.webRenderer.pause();
      return;
    }
    await this.sendCommand('pause');
  }

  public async seek(progress: number): Promise<void> {
    const clamped = Math.min(1, Math.max(0, Number.isFinite(progress) ? progress : 0));
    if (this.webRenderer) {
      this.webRenderer.seek(clamped);
      return;
    }
    await this.sendCommand('seek', { progress: String(clamped) });
  }

  public async setSpeed(speed: number): Promise<void> {
    const clamped = Math.min(8, Math.max(-8, Number.isFinite(speed) ? speed : 1));
    if (this.webRenderer) {
      this.webRenderer.setSpeed(clamped);
      return;
    }
    await this.sendCommand('setSpeed', { speed: String(clamped) });
  }

  public async triggerBurst(x = 0.5, y = 0.5): Promise<void> {
    if (this.webRenderer) {
      this.webRenderer.triggerBurst(x, y);
      return;
    }
    await this.sendCommand('burst', { x: String(x), y: String(y) });
  }

  public async sendCommand(command: string, payload?: Record<string, string>): Promise<SendSurfaceCommandResult> {
    if (!this.surfaceClient) {
      return { result: {} };
    }
    return this.surfaceClient.sendCommand(command, payload);
  }
}
