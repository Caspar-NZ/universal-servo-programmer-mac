'use strict';
// Developer ID signing with the hardened runtime (required for notarisation).
const { signAsync } = require('@electron/osx-sign');

signAsync({ app: process.argv[2], identity: process.argv[3], platform: 'darwin' })
  .catch((e) => { console.error(e); process.exit(1); });
