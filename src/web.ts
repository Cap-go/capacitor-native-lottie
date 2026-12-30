import { WebPlugin } from '@capacitor/core';

import type {
  LoadAnimationOptions,
  NativeLottiePlugin,
  PluginVersionResult,
  SeekAnimationOptions,
  SetSpeedOptions,
  SurfacePlaybackOptions,
} from './definitions';
import { getWebLottieController } from './web-registry';

export const PLUGIN_VERSION = '9.0.0';

export class NativeLottieWeb extends WebPlugin implements NativeLottiePlugin {
  async getPluginVersion(): Promise<PluginVersionResult> {
    return {
      version: PLUGIN_VERSION,
    };
  }

  async loadAnimation(options: LoadAnimationOptions): Promise<void> {
    const controller = getWebLottieController(options.surfaceId);
    if (!controller) {
      return;
    }
    controller.loadAnimation({
      preset: options.preset,
      animationJson: options.animationJson,
      loop: options.loop,
      speed: options.speed,
      autoplay: options.autoplay,
    });
  }

  async play(options: SurfacePlaybackOptions): Promise<void> {
    getWebLottieController(options.surfaceId)?.play();
  }

  async pause(options: SurfacePlaybackOptions): Promise<void> {
    getWebLottieController(options.surfaceId)?.pause();
  }

  async seek(options: SeekAnimationOptions): Promise<void> {
    const clamped = Math.min(1, Math.max(0, Number.isFinite(options.progress) ? options.progress : 0));
    getWebLottieController(options.surfaceId)?.seek(clamped);
  }

  async setSpeed(options: SetSpeedOptions): Promise<void> {
    const clamped = Math.min(8, Math.max(-8, Number.isFinite(options.speed) ? options.speed : 1));
    getWebLottieController(options.surfaceId)?.setSpeed(clamped);
  }
}
