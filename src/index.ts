import { registerPlugin } from '@capacitor/core';

import type { NativeLottiePlugin } from './definitions';

const NativeLottie = registerPlugin<NativeLottiePlugin>('NativeLottie', {
  web: () => import('./web').then((m) => new m.NativeLottieWeb()),
});

export * from './definitions';
export { NativeLottie };
export { NativeLottieSurface } from './lottie-surface';
export { NativeLottieElement, defineNativeLottieElement } from './lottie-element';
