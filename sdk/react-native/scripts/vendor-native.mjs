import { copyFile, cp, mkdir, rm } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const from = (path) => fileURLToPath(new URL(path, import.meta.url));

await Promise.all([
  rm(from('../vendor/android'), { recursive: true, force: true }),
  rm(from('../vendor/ios'), { recursive: true, force: true }),
]);
await Promise.all([
  mkdir(from('../vendor/android'), { recursive: true }),
  mkdir(from('../vendor/ios'), { recursive: true }),
]);
await Promise.all([
  cp(from('../../android/src/main'), from('../vendor/android/main'), { recursive: true, force: true }),
  copyFile(from('../../android/consumer-rules.pro'), from('../vendor/android/consumer-rules.pro')),
  cp(from('../../ios/Sources/TopicsChat'), from('../vendor/ios/TopicsChat'), { recursive: true, force: true }),
]);
