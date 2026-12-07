# FishEyeVideo Square (iOS Native Replica + WebGL2 Preview)

Replica iOS nativa (`iOS 16.0+`, Swift `5.9+`, SwiftUI, Metal 60 fps, `AVFoundation`, `PhotosUI`, zero dipendenze esterne, zero entitlement a pagamento) di **FishEyeVideo Square** (9 lenti fisheye, 9 filtri colore, 8 effetti particellari live + slider densità, scatto foto in-recording, importazione foto, galleria interna).

## Contenuto del Repository
- `FishEyeVideoSquare/` — Progetto Xcode nativo iOS completo (`FishEyeVideoSquare.xcodeproj` + `project.yml`).
- `preview_web/` — Anteprima live WebGL2 `1:1` (stessi shader e parametri ottici) pubblicata automaticamente su GitHub Pages per test rapido da browser mobile.
- `docs/` — Specifiche tecniche (`SPEC.md`) e UI/UX Blueprint (`UI_BLUEPRINT.md`).
- `.github/workflows/build-ios-ipa.yml` — Compilazione automatica su `macos-15` ed export dell'artefatto `FishEyeVideoSquare.ipa` pronto per Sideloadly / SideStore.
- `.github/workflows/deploy-android-preview.yml` — Deploy automatico di `preview_web/` su GitHub Pages HTTPS.
