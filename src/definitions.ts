import type { SurfaceTelemetry } from '@capgo/capacitor-native-surface';

/**
 * Built-in procedural vector & particle animation presets rendered natively at 60–120 FPS.
 */
export type LottiePreset = 'confetti-burst' | 'pulse-loader' | 'success-check' | 'orbital-rings' | 'waveform-eq';

/**
 * Plugin version response payload.
 */
export interface PluginVersionResult {
  /**
   * Plugin version identifier returned by the platform implementation.
   */
  version: string;
}

/**
 * Options for loading a built-in vector preset or custom Lottie JSON animation onto a surface.
 */
export interface LoadAnimationOptions {
  /**
   * Target active surface identifier.
   */
  surfaceId: string;
  /**
   * Built-in procedural vector animation preset.
   *
   * @default 'confetti-burst'
   */
  preset?: LottiePreset;
  /**
   * Optional raw Lottie JSON string (`ip`, `op`, `fr`, `w`, `h`, `layers` shape/transform keyframes).
   * When provided and valid, renders the parsed Lottie document instead of `preset`.
   */
  animationJson?: string;
  /**
   * Whether the animation should loop continuously.
   *
   * @default true
   */
  loop?: boolean;
  /**
   * Playback speed multiplier (negative values play in reverse).
   *
   * @default 1.0
   */
  speed?: number;
  /**
   * Whether playback starts immediately after loading.
   *
   * @default true
   */
  autoplay?: boolean;
}

/**
 * Options targeting an active native Lottie surface for playback control.
 */
export interface SurfacePlaybackOptions {
  /**
   * Target active surface identifier.
   */
  surfaceId: string;
}

/**
 * Options for seeking an active animation to a normalized progress position.
 */
export interface SeekAnimationOptions {
  /**
   * Target active surface identifier.
   */
  surfaceId: string;
  /**
   * Normalized timeline progress between `0.0` (start) and `1.0` (end).
   */
  progress: number;
}

/**
 * Options for updating playback speed on an active animation surface.
 */
export interface SetSpeedOptions {
  /**
   * Target active surface identifier.
   */
  surfaceId: string;
  /**
   * Playback speed multiplier (clamped to `-8.0..8.0`).
   */
  speed: number;
}

/**
 * Options for creating a high-level `NativeLottieSurface` bound to a `<canvas>` element.
 */
export interface NativeLottieSurfaceOptions {
  /**
   * Optional explicit surface identifier. Generated automatically when omitted.
   */
  surfaceId?: string;
  /**
   * Built-in procedural vector animation preset.
   *
   * @default 'confetti-burst'
   */
  preset?: LottiePreset;
  /**
   * Optional raw Lottie JSON animation string.
   */
  animationJson?: string;
  /**
   * Whether the animation loops continuously.
   *
   * @default true
   */
  loop?: boolean;
  /**
   * Initial playback speed multiplier.
   *
   * @default 1.0
   */
  speed?: number;
  /**
   * Whether playback starts automatically.
   *
   * @default true
   */
  autoplay?: boolean;
  /**
   * Logical output width in physical pixels (rounded to even).
   */
  width?: number;
  /**
   * Logical output height in physical pixels (rounded to even).
   */
  height?: number;
  /**
   * Target frames per second (up to 120 on ProMotion displays).
   *
   * @default 60
   */
  fps?: number;
  /**
   * Hardware H.264 target bitrate in bits/sec.
   *
   * @default 12000000
   */
  bitrate?: number;
  /**
   * Enable stacked RGB+Alpha transparency channel (recombined in WebGL2).
   *
   * @default true
   */
  alpha?: boolean;
  /**
   * Prefer running WebSocket + WebCodecs + WebGL2 inside an OffscreenCanvas Web Worker.
   *
   * @default true
   */
  useWorker?: boolean;
  /**
   * Forward pointer taps and horizontal drag scrubs to the native producer.
   *
   * @default true
   */
  forwardInput?: boolean;
  /**
   * Automatically resize the native surface when the `<canvas>` layout changes.
   *
   * @default true
   */
  autoResize?: boolean;
  /**
   * Called ~2x/sec with live streaming/rendering telemetry.
   */
  onTelemetry?: (stats: SurfaceTelemetry) => void;
  /**
   * Called on unrecoverable transport or decoder errors.
   */
  onError?: (error: Error) => void;
}

/**
 * Capacitor plugin interface for `@capgo/capacitor-native-lottie`.
 */
export interface NativeLottiePlugin {
  /**
   * Returns the platform implementation version marker (`"9.0.0"`).
   */
  getPluginVersion(): Promise<PluginVersionResult>;

  /**
   * Loads a built-in procedural preset or custom Lottie JSON onto an active surface.
   */
  loadAnimation(options: LoadAnimationOptions): Promise<void>;

  /**
   * Resumes or starts playback on an active native Lottie surface.
   */
  play(options: SurfacePlaybackOptions): Promise<void>;

  /**
   * Pauses playback on an active native Lottie surface.
   */
  pause(options: SurfacePlaybackOptions): Promise<void>;

  /**
   * Seeks an active native Lottie surface to a normalized progress (`0.0` to `1.0`).
   */
  seek(options: SeekAnimationOptions): Promise<void>;

  /**
   * Sets the playback speed multiplier for an active native Lottie surface.
   */
  setSpeed(options: SetSpeedOptions): Promise<void>;
}
