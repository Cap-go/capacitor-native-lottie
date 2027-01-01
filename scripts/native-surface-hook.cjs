#!/usr/bin/env node
// NativeLottie is built on Native Surface, so the sync hook always adds it to the app build.
require('@capgo/capacitor-native-surface/scripts/capacitor-hook.cjs').runCli({
  pluginRoot: require('node:path').resolve(__dirname, '..'),
  pluginName: 'NativeLottie',
  always: true,
});
