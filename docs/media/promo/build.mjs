// Builds the promo video of Nearspan from the app's real screens.
//
//   node docs/media/promo/build.mjs [--flutter <flutter.bat>] [--brand <proanima-brand>] [--skip-screens]
//
// 1. Renders the screens: promo_video_test.dart goes into app/test for one run of the app's own
//    test runner (real widgets, demo data, no core and no network) and is removed again.
// 2. Puts scene.html, encode.html, the brand's fonts and icon and the screens into build/promo-video
//    and serves that folder on 127.0.0.1.
// 3. Captures every frame of scene.html in headless Chrome (the brand's scripts/capture/chromium.mjs),
//    with motion allowed, as JPEG.
// 4. Makes the sound with music.py (numpy and scipy; --python <exe> to choose the interpreter).
// 5. Encodes picture and sound with WebCodecs (H.264, AAC) in Chrome and writes MP4 files with the index first:
//    build/promo-video/nearspan-promo-1080p.mp4 and nearspan-promo-720p.mp4.
// The README's docs/images/tour.webp is made from the same frames (see README.md here).
import { spawnSync } from 'node:child_process';
import { copyFileSync, cpSync, createReadStream, existsSync, mkdirSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { dirname, extname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '../../..');
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const BRAND = resolve(arg('brand', join(REPO, '..', 'proanima-brand')));
const FLUTTER = arg('flutter', process.env.FLUTTER ?? (existsSync('D:/Tools/flutter/bin/flutter.bat') ? 'D:/Tools/flutter/bin/flutter.bat' : 'flutter'));
const WORK = join(REPO, 'build', 'promo-video');
const FPS = 30;
const PYTHON = arg('python', process.platform === 'win32' ? 'python' : 'python3');
const { openChromium } = await import(pathToFileURL(join(BRAND, 'scripts/capture/chromium.mjs')).href);

// 1. Screens.
const shots = join(REPO, 'app/build/promo-video');
if (!process.argv.includes('--skip-screens')) {
  const test = join(REPO, 'app/test/promo_video_test.dart');
  if (existsSync(test)) throw new Error(test + ' already exists: not overwriting it.');
  copyFileSync(join(HERE, 'promo_video_test.dart'), test);
  let run;
  try {
    run = spawnSync(FLUTTER, ['test', '--tags', 'screenshots', 'test/promo_video_test.dart'], { cwd: join(REPO, 'app'), encoding: 'utf8', shell: true });
  } finally {
    rmSync(test, { force: true });
  }
  if (run.status !== 0) { console.error(run.stdout + run.stderr); throw new Error('the screens were not rendered'); }
}

// 2. The work folder.
rmSync(WORK, { recursive: true, force: true });
mkdirSync(join(WORK, 'fonts'), { recursive: true });
copyFileSync(join(HERE, 'scene.html'), join(WORK, 'index.html'));
copyFileSync(join(HERE, 'encode.html'), join(WORK, 'encode.html'));
for (const f of ['Inter-opsz-wght.ttf', 'Sora-wght.ttf', 'JetBrainsMono-wght.ttf']) copyFileSync(join(BRAND, 'fonts', f), join(WORK, 'fonts', f));
copyFileSync(join(BRAND, 'icons/products/nearspan.svg'), join(WORK, 'nearspan.svg'));
cpSync(shots, join(WORK, 'shots'), { recursive: true });
mkdirSync(join(WORK, 'frames'));
const music = spawnSync(PYTHON, ['-I', join(HERE, 'music.py'), join(WORK, 'music.wav')], { encoding: 'utf8' });
if (music.status !== 0) { console.error(music.stdout + music.stderr); throw new Error('the sound was not made'); }
console.log(music.stdout.trim());

const TYPES = { '.wav': 'audio/wav', '.html': 'text/html', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.ttf': 'font/ttf' };
const server = createServer((req, res) => {
  const path = join(WORK, decodeURIComponent(new URL(req.url, 'http://x').pathname));
  if (!path.startsWith(WORK) || !existsSync(path) || !statSync(path).isFile()) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': TYPES[extname(path)] ?? 'application/octet-stream' });
  createReadStream(path).pipe(res);
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}`;

try {
  // 3. Frames.
  const page = await openChromium({ width: 1920, height: 1080 });
  try {
    await page.cdp('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'no-preference' }] });
    await page.cdp('Page.navigate', { url: base + '/index.html' });
    for (let i = 0; i < 100; i++) { try { if (await page.js('window.ready && window.ready.then(() => true)')) break; } catch { /* loading */ } await new Promise((r) => setTimeout(r, 100)); }
    const count = Math.round((await page.js('window.DURATION')) * FPS);
    for (let i = 0; i < count; i++) {
      await page.js(`(seek(${i / FPS}), new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))))`);
      const shot = await page.cdp('Page.captureScreenshot', { format: 'jpeg', quality: 94 });
      writeFileSync(join(WORK, 'frames', String(i).padStart(5, '0') + '.jpg'), Buffer.from(shot.data, 'base64'));
      if (i % 300 === 0) console.log(`frame ${i} of ${count}`);
    }
  } finally {
    await page.close();
  }

  // 5. MP4.
  const count = readdirSync(join(WORK, 'frames')).length;
  for (const [name, width, height, bitrate] of [['1080p', 1920, 1080, 9e6], ['720p', 1280, 720, 4e6]]) {
    const enc = await openChromium({ width: 400, height: 300 });
    try {
      await enc.cdp('Page.navigate', { url: base + '/encode.html' });
      await new Promise((r) => setTimeout(r, 1500));
      const info = JSON.parse(await enc.js(`encode({ count: ${count}, width: ${width}, height: ${height}, bitrate: ${bitrate}, audio: 'music.wav' }).then(JSON.stringify)`));
      const parts = [];
      for (let at = 0; at < info.bytes; at += 4 << 20) parts.push(Buffer.from(await enc.js(`part(${at}, ${4 << 20})`), 'base64'));
      const out = join(WORK, `nearspan-promo-${name}.mp4`);
      writeFileSync(out, Buffer.concat(parts));
      console.log(`${out}: ${(info.bytes / 1048576).toFixed(1)} MB, ` + info.tracks.map((t) => `${t.kind} ${t.samples} samples`).join(', '));
    } finally {
      await enc.close();
    }
  }
} finally {
  server.close();
}
