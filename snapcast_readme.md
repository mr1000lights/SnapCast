# SnapCast 📸

> Turn your photo library into stunning social content — entirely on-device, with your approval before anything is posted.

![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![iOS](https://img.shields.io/badge/iOS-17+-blue) ![License](https://img.shields.io/badge/license-MIT-green)

---

## What it does

1. **Scans** your photo library and groups shots into events using GPS + timestamp clustering
2. **Scores** each photo using Apple's Vision framework (sharpness, composition, aesthetics) — on-device
3. **Generates** a Feed post, Reel, and Story for each event automatically
4. **Shows you everything** in an approval queue — edit captions, swap photos, discard formats
5. **Posts** only after you tap Approve — nothing leaves your phone without your permission

## Privacy by design

- All AI runs on Apple's Neural Engine (ANE) inside your iPhone — no cloud processing
- Photos never leave your device during scanning, scoring, or content creation
- Network access only happens when you approve a post, to the social platform you chose
- No analytics, no tracking, no third-party SDKs

## Tech stack

| Layer | Tech |
|---|---|
| UI | SwiftUI + Combine |
| Photo access | PhotoKit |
| On-device AI | Vision.framework + CoreML |
| Video creation | AVFoundation |
| Location | CoreLocation + CLGeocoder |
| Editing | Snapseed deep-link integration |
| Social export | Instagram Graph API · Threads API · X API v2 |

## Roadmap

- [x] Phase 1 — Foundation: PhotoKit, event clustering, permission flow
- [ ] Phase 2 — Vision scoring: aesthetic ML, DBSCAN clustering, reverse geocoding
- [ ] Phase 3 — Content engine: AVFoundation Reels, Story cropper, caption generator
- [ ] Phase 4 — Approval UI: preview carousel, inline editing
- [ ] Phase 5 — Social export: API integrations
- [ ] Phase 6 — App Store: privacy manifest, review checklist, TestFlight

## Getting started

```bash
git clone https://github.com/YOUR_USERNAME/SnapCast.git
cd SnapCast
open SnapCast.xcodeproj
```

- Requires Xcode 15+, iOS 17 target
- Run on a real device (photo library access is restricted in Simulator)
- No API keys needed for Phase 1–4

## Contributing

PRs welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

MIT — see [LICENSE](LICENSE)
