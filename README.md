# @capgo/capacitor-native-lottie

<!-- native-surface-hero -->
<p align="center"><b>Lottie, confetti, and vector animations rendered natively, off the WebView main thread, inside a transparent HTML <code>&lt;canvas&gt;</code>.</b></p>

<p align="center"><img src="https://raw.githubusercontent.com/Cap-go/capacitor-native-lottie/main/assets/hero.png" alt="Native confetti burst with a star over a striped background" width="720" /></p>
<p align="center"><sub>Browser preview over a striped page, to show the transparency. iOS and Android render it natively.</sub></p>

SVG and JavaScript animations make a WebView drop frames and stutter while scrolling. **Native Lottie renders the animation in native code**, away from the WebView's main thread, and streams it into a canvas, so your page stays smooth while the animation plays.

## Why it's special

- **It is just a `<canvas>`.** Rounded corners, `z-index`, CSS transforms, scrolling, and HTML modals on top all work, because the native frames land in a normal DOM element. No native view floating over your WebView, no transparent-WebView hacks.
- **Real transparency.** Frames carry an alpha channel, so content floats over your own HTML, gradients, and photos.
- **Touch goes back to native.** Drag, tap, and pinch on the canvas are sent to the native renderer in real time.
- **Runs in the browser too.** The same API has a WebGL / Canvas2D preview, so you can build and test the UI on desktop before opening Xcode or Android Studio.
- **Five ready presets:** `confetti-burst`, `pulse-loader`, `success-check`, `orbital-rings`, `waveform-eq`.
- **Your own Lottie JSON.** Shape and transform keyframe layers are supported.
- **Interactive.** Tap to burst particles, drag to scrub the timeline.

## Try it in 30 seconds

```bash
bun add @capgo/capacitor-native-lottie
bunx cap sync
```

```ts
import { defineNativeLottieElement } from '@capgo/capacitor-native-lottie';
defineNativeLottieElement();
```

```html
<native-lottie-canvas preset="confetti-burst" alpha></native-lottie-canvas>
```

[Documentation](https://capgo.app/docs/plugins/native-lottie/) · [All Native Surface libraries](https://capgo.app/libraries/) · [Demo app with every library](https://github.com/Cap-go/capacitor-native-surface/tree/main/example-app)

<p align="center"><sub>Part of the <b>Native Surface</b> family: <a href="https://github.com/Cap-go/capacitor-native-surface">surface</a> · <a href="https://github.com/Cap-go/capacitor-native-shader">shader</a> · <a href="https://github.com/Cap-go/capacitor-native-3d">3d</a> · <a href="https://github.com/Cap-go/capacitor-native-charts">charts</a> · <a href="https://github.com/Cap-go/capacitor-native-popup">popup</a> · <a href="https://github.com/Cap-go/capacitor-native-lottie">lottie</a> · <a href="https://capgo.app/libraries/">all libraries</a></sub></p>
<!-- /native-surface-hero -->

<a href="https://capgo.app/?ref=plugin_native_lottie"><img src="https://capgo.app/readme-banner.svg?repo=Cap-go/capacitor-native-lottie" alt="Capgo - Build Capacitor apps with AI, ship updates instantly" /></a>

<div align="center">
  <p><b>Capgo</b>: push fixes to your Capacitor users in minutes, build signed iOS and Android apps without a Mac, and roll back in one click.</p>
  <h2><a href="https://capgo.app/register/?ref=plugin_native_lottie">➡️ Get started for free</a></h2>
  <p>14-day free trial</p>
</div>

> 🤖 **Building with an AI coding agent?** Install [Capgo skills](https://capgo.app/skills/?ref=plugin_native_lottie) so Claude Code, Codex, Cursor, Copilot, or Gemini CLI know how to install and use `@capgo/capacitor-native-lottie` in your Capacitor app: `npx skills add Cap-go/capgo-skills`. Then ask your agent: *"Add @capgo/capacitor-native-lottie to my Capacitor app and wire it up."* [Agent setup guides](https://capgo.app/agents/?ref=plugin_native_lottie) · [Hosted MCP](https://capgo.app/docs/ai/mcp/?ref=plugin_native_lottie)

## Built and maintained with AI

We build, improve and fix our plugins with heavy use of AI, so issues usually get fixed in under a day and pull requests get feedback the same day. A human still reviews, tests and merges 50+ pull requests daily.

- Most plugin issues get a fix pull request the same day, often within a couple of hours, and are usually resolved in one to two days.
- Every pull request goes through our AI review system, usually within minutes.
- Our AI pre-checks tests, code review, conventions and security, then a human reviews, tests and merges.
- A human, Martin, reviews, tests and merges 50+ pull requests every day.
- In the last 90 days, 95% of plugin issues were resolved.

[Learn more about how we build with AI](https://capgo.app/docs/plugins/ai-engineering/)

## Snapshot

- **Plugin name:** `@capgo/capacitor-native-lottie`
- **One-line value:** Native 60–120 FPS vector, Lottie JSON keyframe, and particle GPU animations in DOM `<canvas>` with stacked RGB+Alpha transparency.
- **Maintainer:** Capgo
- **Status:** `beta`

## Why this plugin exists

Running complex vector animations, confetti particles, or Lottie JSON scenes inside a mobile WebView via SVG/DOM or main-thread JavaScript causes frame drops, layout thrashing, and scroll jank. `@capgo/capacitor-native-lottie` renders vector presets, Lottie JSON keyframe shape layers, and interactive particle bursts natively off the WebView main thread via `@capgo/capacitor-native-surface`, streaming hardware-encoded frames directly into a standard DOM `<canvas>` with true stacked RGB+Alpha transparency.

## Capgo Links

- **Plugin docs URL:** `https://capgo.app/docs/plugins/native-lottie/`
- **Website/docs repo:** `https://github.com/Cap-go/website`

### What it does

- Renders 5 built-in 60–120 FPS procedural vector & particle presets (`confetti-burst`, `pulse-loader`, `success-check`, `orbital-rings`, `waveform-eq`).
- Parses and renders lightweight Lottie JSON keyframe shape & transform documents (`ip`, `op`, `fr`, `w`, `h`, `layers` shape layers, `ks` keyframed transforms, ellipses, rounded rects, polystars, bezier paths, fills, and strokes).
- Streams frames with full stacked RGB+Alpha transparency (`alpha: true` by default) so animations composite seamlessly over any HTML/CSS background, modal, or scroll view.
- Forwards taps and horizontal drags from the `<canvas>` to trigger interactive particle bursts and timeline scrubbing natively.
- Ships a `<native-lottie-canvas>` custom element, a `NativeLottieSurface` controller class, and an interactive Canvas2D web fallback for desktop browsers.

### What it does not do

- Does not bundle the full Adobe After Effects expression engine, raster image assets, or 3D camera layers from arbitrary Lottie files; custom JSON support targets vector shape/transform keyframe layers.
- Does not modify WebView z-order or require transparent WebView hacks (renders directly into normal DOM `<canvas>` elements).

## Compatibility

| Plugin version | Capacitor compatibility | Maintained |
| -------------- | ----------------------- | ---------- |
| v9.\*.\*       | v9.\*.\*                | ✅         |

## Install

```bash
bun add @capgo/capacitor-native-lottie
bunx cap sync
```

Native Surface comes with it: with Swift Package Manager (the Capacitor 9 default) and on Android, `cap sync` adds its native code. Nothing else to install or configure.

- **CocoaPods apps** also run `bun add @capgo/capacitor-native-surface`, because Native Surface is not on the CocoaPods trunk and Capacitor only writes Podfile entries for packages the app lists.
- If your app lists `@capgo/capacitor-native-surface` itself, keep it at 9.1.0 or later (`cap sync` stops with a message otherwise).

## Usage

### Custom Element (`<native-lottie-canvas>`)

```html
<native-lottie-canvas preset="success-check" alpha style="width: 320px; height: 240px"></native-lottie-canvas>
```

```typescript
import { defineNativeLottieElement } from '@capgo/capacitor-native-lottie';

defineNativeLottieElement();
```

### Programmatic Surface (`NativeLottieSurface`) & Plugin Controls

```typescript
import { NativeLottie, NativeLottieSurface } from '@capgo/capacitor-native-lottie';

const canvas = document.querySelector<HTMLCanvasElement>('#lottie-canvas')!;
const surface = new NativeLottieSurface(canvas, {
  preset: 'confetti-burst',
  alpha: true,
  loop: true,
  speed: 1,
});

await surface.start();

// Control via the high-level wrapper or directly via the Capacitor plugin API:
await NativeLottie.loadAnimation({
  surfaceId: surface.surfaceId,
  preset: 'orbital-rings',
  speed: 1.25,
  loop: true,
  autoplay: true,
});
await NativeLottie.seek({ surfaceId: surface.surfaceId, progress: 0.5 });
await NativeLottie.play({ surfaceId: surface.surfaceId });
```

## Integration Notes

- **iOS:** Registers the `native-lottie` `NativeSurfaceProducer` automatically in `NativeLottiePlugin.load()`. Renders with CoreGraphics on a dedicated `.userInteractive` queue into a `CVPixelBufferPool` with stacked RGB+Alpha packing for VideoToolbox hardware H.264 streaming. Requires iOS 16+.
- **Android:** Registers the `native-lottie` `NativeSurfaceProducer` automatically in `NativeLottiePlugin.load()`. Renders hardware-accelerated vector paths onto the `MediaCodec` input `Surface` with stacked RGB+Alpha packing. Requires Android API 26+.
- **Web:** Automatically runs an interactive Canvas2D renderer with all 5 presets, the same Lottie JSON keyframe parser, alpha transparency, tap bursts, and drag scrubbing so apps work out-of-the-box in desktop browsers.

## Example App

The `example-app/` folder showcases all 5 presets, custom Lottie JSON loading, play/pause/seek/speed controls, and stacked RGB+Alpha transparency over patterned HTML.

## API

<docgen-index>

* [`getPluginVersion()`](#getpluginversion)
* [`loadAnimation(...)`](#loadanimation)
* [`play(...)`](#play)
* [`pause(...)`](#pause)
* [`seek(...)`](#seek)
* [`setSpeed(...)`](#setspeed)
* [Interfaces](#interfaces)
* [Type Aliases](#type-aliases)

</docgen-index>

<docgen-api>
<!--Update the source file JSDoc comments and rerun docgen to update the docs below-->

Capacitor plugin interface for `@capgo/capacitor-native-lottie`.

### getPluginVersion()

```typescript
getPluginVersion() => Promise<PluginVersionResult>
```

Returns the platform implementation version marker (`"9.0.0"`).

**Returns:** <code>Promise&lt;<a href="#pluginversionresult">PluginVersionResult</a>&gt;</code>

--------------------


### loadAnimation(...)

```typescript
loadAnimation(options: LoadAnimationOptions) => Promise<void>
```

Loads a built-in procedural preset or custom Lottie JSON onto an active surface.

| Param         | Type                                                                  |
| ------------- | --------------------------------------------------------------------- |
| **`options`** | <code><a href="#loadanimationoptions">LoadAnimationOptions</a></code> |

--------------------


### play(...)

```typescript
play(options: SurfacePlaybackOptions) => Promise<void>
```

Resumes or starts playback on an active native Lottie surface.

| Param         | Type                                                                      |
| ------------- | ------------------------------------------------------------------------- |
| **`options`** | <code><a href="#surfaceplaybackoptions">SurfacePlaybackOptions</a></code> |

--------------------


### pause(...)

```typescript
pause(options: SurfacePlaybackOptions) => Promise<void>
```

Pauses playback on an active native Lottie surface.

| Param         | Type                                                                      |
| ------------- | ------------------------------------------------------------------------- |
| **`options`** | <code><a href="#surfaceplaybackoptions">SurfacePlaybackOptions</a></code> |

--------------------


### seek(...)

```typescript
seek(options: SeekAnimationOptions) => Promise<void>
```

Seeks an active native Lottie surface to a normalized progress (`0.0` to `1.0`).

| Param         | Type                                                                  |
| ------------- | --------------------------------------------------------------------- |
| **`options`** | <code><a href="#seekanimationoptions">SeekAnimationOptions</a></code> |

--------------------


### setSpeed(...)

```typescript
setSpeed(options: SetSpeedOptions) => Promise<void>
```

Sets the playback speed multiplier for an active native Lottie surface.

| Param         | Type                                                        |
| ------------- | ----------------------------------------------------------- |
| **`options`** | <code><a href="#setspeedoptions">SetSpeedOptions</a></code> |

--------------------


### Interfaces


#### PluginVersionResult

Plugin version response payload.

| Prop          | Type                | Description                               |
| ------------- | ------------------- | ----------------------------------------- |
| **`version`** | <code>string</code> | Native/web implementation version string. |


#### LoadAnimationOptions

Options for loading a built-in vector preset or custom Lottie JSON animation onto a surface.

| Prop                | Type                                                  | Description                                                                                                                                                                        | Default                       |
| ------------------- | ----------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------- |
| **`surfaceId`**     | <code>string</code>                                   | Target active surface identifier.                                                                                                                                                  |                               |
| **`preset`**        | <code><a href="#lottiepreset">LottiePreset</a></code> | Built-in procedural vector animation preset.                                                                                                                                       | <code>'confetti-burst'</code> |
| **`animationJson`** | <code>string</code>                                   | Optional raw Lottie JSON string (`ip`, `op`, `fr`, `w`, `h`, `layers` shape/transform keyframes). When provided and valid, renders the parsed Lottie document instead of `preset`. |                               |
| **`loop`**          | <code>boolean</code>                                  | Whether the animation should loop continuously.                                                                                                                                    | <code>true</code>             |
| **`speed`**         | <code>number</code>                                   | Playback speed multiplier (negative values play in reverse).                                                                                                                       | <code>1.0</code>              |
| **`autoplay`**      | <code>boolean</code>                                  | Whether playback starts immediately after loading.                                                                                                                                 | <code>true</code>             |


#### SurfacePlaybackOptions

Options targeting an active native Lottie surface for playback control.

| Prop            | Type                | Description                       |
| --------------- | ------------------- | --------------------------------- |
| **`surfaceId`** | <code>string</code> | Target active surface identifier. |


#### SeekAnimationOptions

Options for seeking an active animation to a normalized progress position.

| Prop            | Type                | Description                                                         |
| --------------- | ------------------- | ------------------------------------------------------------------- |
| **`surfaceId`** | <code>string</code> | Target active surface identifier.                                   |
| **`progress`**  | <code>number</code> | Normalized timeline progress between `0.0` (start) and `1.0` (end). |


#### SetSpeedOptions

Options for updating playback speed on an active animation surface.

| Prop            | Type                | Description                                         |
| --------------- | ------------------- | --------------------------------------------------- |
| **`surfaceId`** | <code>string</code> | Target active surface identifier.                   |
| **`speed`**     | <code>number</code> | Playback speed multiplier (clamped to `-8.0..8.0`). |


### Type Aliases


#### LottiePreset

Built-in procedural vector & particle animation presets rendered natively at 60–120 FPS.

<code>'confetti-burst' | 'pulse-loader' | 'success-check' | 'orbital-rings' | 'waveform-eq'</code>

</docgen-api>
