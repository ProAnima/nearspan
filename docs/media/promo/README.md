# The promo video

A 46-second tour of Nearspan in English, 1920 × 1080 at 30 frames a second, with its own music: the connect button, failover to the next route, the devices of the private network, exceptions, the app on a phone and in the light theme, what stays yours, and the signature. Every screen is the real app rendered by its own test runner with demo data; nothing in it names a real device, person or server.

| File | What it is |
| --- | --- |
| `promo_video_test.dart` | The screens, in English at 2x (desktop) and 3x (phone), dark and light. `build.mjs` puts it into `app/test` for one run. |
| `scene.html` | The video as a page: `seek(t)` draws the moment `t` (seconds), so every frame is the same on every run. Captions, camera moves and timings live here. |
| `music.py` | The sound, synthesised from scratch: a calm 96 BPM piece in C with quiet interface sounds on the moments of the picture. No samples or recordings, so nothing to license. |
| `encode.html` | H.264 and AAC through WebCodecs in Chrome, and an MP4 writer (the index first, sound and picture interleaved, for streaming). |
| `build.mjs` | All of it, from screens to `build/promo-video/nearspan-promo-1080p.mp4` and `-720p.mp4`. |

```powershell
node docs/media/promo/build.mjs                 # screens, frames, both MP4 files
node docs/media/promo/build.mjs --skip-screens  # reuse app/build/promo-video
```

Needs Flutter (the app's version), Node 22 or newer, Chrome or Edge, Python with numpy and scipy, and ProAnima Brand checked out next to this repository (`--brand <path>` elsewhere) for the fonts, the icon and its capture helper.

The README's `docs/images/tour.webp` is the same video, silent, from 5 s to 42 s at 10 frames a second, 960 × 540:

```powershell
python -c "from PIL import Image; f=[Image.open(f'build/promo-video/frames/{i:05d}.jpg').convert('RGB').resize((960,540), Image.LANCZOS) for i in range(150,1260,3)]; f[0].save('docs/images/tour.webp', save_all=True, append_images=f[1:], duration=100, loop=0, quality=62, method=5)"
```

The videos are not kept in git: they go to the release, the site and the store listings.
