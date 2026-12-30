import type { LoadAnimationOptions } from './definitions';

/**
 * Internal controller interface allowing `NativeLottieWeb` to drive desktop Canvas2D surfaces.
 */
export interface WebLottieController {
  loadAnimation(options: Omit<LoadAnimationOptions, 'surfaceId'>): void;
  play(): void;
  pause(): void;
  seek(progress: number): void;
  setSpeed(speed: number): void;
  triggerBurst(x?: number, y?: number): void;
}

const controllers = new Map<string, WebLottieController>();

export function registerWebLottieController(surfaceId: string, controller: WebLottieController): void {
  controllers.set(surfaceId, controller);
}

export function unregisterWebLottieController(surfaceId: string): void {
  controllers.delete(surfaceId);
}

export function getWebLottieController(surfaceId: string): WebLottieController | undefined {
  return controllers.get(surfaceId);
}
