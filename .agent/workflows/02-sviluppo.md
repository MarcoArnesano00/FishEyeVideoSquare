---
description: "Fase 02 — Sviluppo completo dell'app iOS nativa FishEyeVideo Square (SwiftUI, AVFoundation, Metal 60fps, AVAssetWriter, PhotosUI) in FishEyeVideoSquare/ e audit QA/Sideloading finale."
---

# Workflow Fase 02 — Sviluppo Completo iOS Nativo, Metal Shaders & Audit QA

**Agenti attivi:** `@iOS-Media-Engineer` (lead AVFoundation/SwiftUI/Xcode), `@Metal-Optics-Architect` (lead Metal shaders, ottica fisheye, filtri e particelle) e `@QA-Build-Auditor` (audit finale sicurezza, memoria, sideloading e integrità build).

---

## Step 1 — Lettura Obbligatoria Contesto & Gate Preliminare

1. Leggi integralmente e senza scorciatoie:
   - `.agent/rules/01-project-governance.md`
   - `.agent/rules/02-agent-roles.md`
   - `docs/SPEC.md`
   - `docs/UI_BLUEPRINT.md`
2. **Verifica Gate:** Se `docs/SPEC.md` o `docs/UI_BLUEPRINT.md` non esistono o contengono sezioni incomplete/`TBD`, **fermati subito** e chiedi all'utente di completare prima la Fase `01` (`/01-ricerca`).
3. Verifica eventuali risorse grafiche/sprite pronte in `reference_assets/` e mappate in `docs/UI_BLUEPRINT.md` per l'inclusione in `Assets.xcassets`.

---

## Step 2 — Struttura Progetto Xcode & Configurazione Sideloading (`@iOS-Media-Engineer`)

Crea l'intera app nativa iOS dentro `FishEyeVideoSquare/` (Target **iOS 16.0+**, **Swift 5.9+**, **SwiftUI** + `MTKView` Metal, **zero dipendenze esterne**):

```text
FishEyeVideoSquare/
├── project.yml                              # Spec XcodeGen opzionale coerente al 100% con il .xcodeproj
├── FishEyeVideoSquare.xcodeproj/
│   └── project.pbxproj                      # Progetto Xcode valido e pronto all'apertura su macOS
└── FishEyeVideoSquare/
    ├── App/
    │   └── FishEyeVideoSquareApp.swift      # Entry point, gestione scenePhase, interruzioni e audio session
    ├── Models/
    │   ├── FisheyeLens.swift                # Tutti i preset lenti di docs/SPEC.md con parametri ottici esatti
    │   ├── FilmFilter.swift                 # Tutti i filtri pellicola di docs/SPEC.md con matrici/curve esatte
    │   ├── ParticleEffect.swift             # Tutti gli effetti particellari di docs/SPEC.md + parametri fisica
    │   ├── VideoResolution.swift            # Preset risoluzione/fps 1:1 e bitrate codec
    │   ├── CaptureMode.swift                # Stato app (video, foto, import, recording, post-capture)
    │   └── ShaderUniforms.swift             # Struct SIMD 16-byte aligned condivise Swift <-> Metal
    ├── Camera/
    │   ├── CameraEngine.swift               # AVCaptureSession su coda seriale, 60fps lock + fallback 30fps, switch fronte/retro, torcia
    │   ├── CameraOrientationManager.swift   # AVCaptureDevice.RotationCoordinator (iOS 17+) + fallback iOS 16 -> matrice UV
    │   └── CameraFocusZoomController.swift  # Tap-to-focus/exposure (mapping coordinate 1:1 -> sensore) + pinch-to-zoom fluido
    ├── Metal/
    │   ├── Shaders.metal                    # Vertex UV + Fisheye + Film Filters + Particle Instanced/Overlay (zero stub!)
    │   ├── MetalRenderer.swift              # MTKViewDelegate, CVMetalTextureCache zero-copy, triple buffering semaphore
    │   ├── ParticleSystem.swift             # Simulatore particellare delta-time + slider densità continuo + atlas/SDF
    │   └── OffscreenPixelBufferRenderer.swift # Render offscreen 1:1 su CVPixelBufferPool (Metal + IOSurface) & snapshot foto
    ├── Recording/
    │   ├── VideoRecorder.swift              # AVAssetWriter + PixelBufferAdaptor + audio AAC sync sul primo video PTS
    │   ├── PhotoCaptureService.swift        # Cattura foto 1:1 ad alta risoluzione (anche DURANTE registrazione video attiva)
    │   └── PhotoLibraryService.swift        # PHPhotoLibrary (.addOnly), gestione .authorized/.limited/.denied e salvataggio atomico
    ├── Import/
    │   └── PhotoImportViewModel.swift       # PhotosUI PhotosPicker (Data.self), normalizzazione orientamento UIImage -> MTLTexture
    ├── UI/
    │   ├── CameraView.swift                 # Schermata principale identica a docs/UI_BLUEPRINT.md
    │   ├── MetalPreviewView.swift           # UIViewRepresentable MTKView 1:1 + gesture tap-focus e pinch-zoom
    │   ├── TopToolbarView.swift             # Controlli superiori fedeli 1:1 (flash/torcia, switch camera, impostazioni, ecc.)
    │   ├── BottomControlsView.swift         # Controlli inferiori fedeli 1:1 (shutter/rec, foto in-rec, toggle modali, galleria/import)
    │   ├── LensSelectorView.swift           # Selettore lenti fisheye con anteprima/icona e stato attivo
    │   ├── FilterSelectorView.swift         # Selettore filtri pellicola
    │   ├── ParticleSelectorView.swift       # Selettore particelle + slider densità real-time
    │   ├── SettingsSheetView.swift          # Selezione risoluzioni, framerate e preferenze reali dell'app
    │   ├── PostCapturePreviewView.swift     # Anteprima foto/video post-cattura e foto importata, salvataggio e condivisione
    │   ├── FocusReticleView.swift           # Reticolo animato tap-to-focus
    │   ├── PermissionOverlayView.swift      # Schermata recupero permessi negati con apertura Impostazioni iOS
    │   └── HapticManager.swift              # UIImpactFeedbackGenerator / UISelectionFeedbackGenerator
    └── Resources/
        ├── Info.plist                       # Permessi completi camera, microfono, libreria foto (lettura + scrittura)
        └── Assets.xcassets/                 # Contents.json, AppIcon.appiconset, sprite particelle e icone custom
```

### Requisiti Tassativi di Configurazione Build & Sideloading
- `IPHONEOS_DEPLOYMENT_TARGET = 16.0`, `SWIFT_VERSION = 5.9`, `CODE_SIGN_STYLE = Automatic`.
- **ZERO file `.entitlements` con capacità a pagamento** (nessun Push, iCloud, App Groups, Associated Domains, IAP, Wallet, Sign in with Apple).
- `Info.plist` deve includere con descrizioni chiare e complete:
  - `NSCameraUsageDescription`
  - `NSMicrophoneUsageDescription`
  - `NSPhotoLibraryAddUsageDescription`
  - `NSPhotoLibraryUsageDescription`
  - `ITSAppUsesNonExemptEncryption = false`
  - Orientamenti supportati coerenti con `docs/SPEC.md`.

---

## Step 3 — Implementazione Shader `.metal` & Motore Ottico/Particellare (`@Metal-Optics-Architect`)

1. **Shader Unificato `Shaders.metal`:**
   - **Vertex Shader:** Gestisce full-screen quad, rotazione sensore, mirroring orizzontale (fotocamera frontale) e center-crop quadrato `1:1` tramite matrice UV senza alcuna copia CPU.
   - **Input Pixel Format:** Supporta fedelmente il formato scelto in `docs/SPEC.md` (se `420YpCbCr8BiPlanarFullRange`: sampling a 2 piani `r8Unorm` Y + `rg8Unorm` UV con matrice YCbCr→RGB full-range BT.709/BT.601; e supporto texture `bgra8Unorm` per le foto importate da `PhotosUI` tramite branch uniform pulito o pipeline dedicata).
   - **Modulo Lenti Fisheye:** Implementa matematicamente **ogni singola lente** di `docs/SPEC.md` (Circular & Diagonal), proteggendo $r \to 0$ da `NaN`, applicando proiezione ottica, distorsione polinomiale $(k_1, k_2)$, maschera circolare `smoothstep`, vignettatura, bordo e eventuale aberrazione cromatica.
   - **Modulo Filtri Pellicola:** Implementa **tutti** i filtri pellicola di `docs/SPEC.md` (matrici colore, curve tonali, saturazione, split-toning, Mono, Negative, Solarize, grana pellicola temporale).
   - **Modulo Particelle GPU:** Renderizza **tutti** gli effetti particellari di `docs/SPEC.md` tramite instanced quads (texture sprite o SDF procedurali ad alta qualità) con blending additivo/alpha pre-moltiplicato e modulazione continua dallo **slider densità (`0.0 ... 1.0`)**.
2. **Garanzia WYSIWYG:** Il medesimo `MTLRenderPipelineState` e gli stessi `ShaderUniforms` devono alimentare:
   - preview live `MTKView` a 60 fps,
   - registrazione video offscreen `AVAssetWriter`,
   - scatto foto (standalone e durante registrazione),
   - anteprima ed export delle foto importate da `PhotosUI`.
3. **Sicurezza Layout Memoria:** Verifica che `ShaderUniforms.swift` usi esclusivamente tipi SIMD allineati (`SIMD2<Float>`, `SIMD4<Float>`, `simd_float3x3` / `simd_float4x4`, `Int32`/`UInt32`) con padding esplicito coincidente al byte con le struct in `Shaders.metal`.

---

## Step 4 — Pipeline `AVCaptureSession`, `AVAssetWriter` & `PhotosUI` (`@iOS-Media-Engineer`)

1. **`CameraEngine` + `CameraOrientationManager` + `CameraFocusZoomController`:**
   - Esegui tutta la configurazione `AVCaptureSession` su una coda seriale dedicata (`cameraQueue`).
   - Seleziona esplicitamente un `activeFormat` a `60 fps` e blocca `activeVideoMinFrameDuration` / `activeVideoMaxFrameDuration` a `1/60`, con fallback automatico a `30 fps` se non supportato (es. camera frontale).
   - Implementa switch fluido camera posteriore ↔ anteriore (disattivando la torcia, resettando zoom a `1.0x`, aggiornando il flag mirroring per Metal).
   - Implementa controllo torcia (`off` / `on` / `auto` secondo `docs/SPEC.md`), tap-to-focus & exposure (convertendo esattamente il punto toccato nel mirino `1:1` nelle coordinate normalizzate del sensore considerando crop e mirroring) e pinch-to-zoom clampato in modo sicuro ai limiti hardware.
   - Implementa rotazione con `#available(iOS 17.0, *)` (`AVCaptureDevice.RotationCoordinator`) e fallback pulito su iOS 16.
2. **`MetalRenderer` + `OffscreenPixelBufferRenderer`:**
   - Mappa ogni `CMSampleBuffer` su Metal tramite `CVMetalTextureCacheCreateTextureFromImage` (zero-copy) e proteggi l'accesso con `DispatchSemaphore(value: 3)` + `CVMetalTextureCacheFlush`.
   - Quando la registrazione è attiva, renderizza lo stesso frame (stessa lente, filtro e stato particellare) anche sul `CVPixelBuffer` prelevato dal `CVPixelBufferPool` (`kCVPixelBufferMetalCompatibilityKey: true`, `kCVPixelBufferIOSurfacePropertiesKey: [:]`) della risoluzione `1:1` scelta.
3. **`VideoRecorder` (`AVAssetWriter` + Audio Sync):**
   - Gestisci `AVAssetWriter`, `AVAssetWriterInput` (video H.264/HEVC + audio AAC 44.1/48 kHz) e `AVAssetWriterInputPixelBufferAdaptor` su una coda seriale dedicata (`writerQueue`).
   - Avvia `startSession(atSourceTime:)` sul **PTS esatto del primo frame video** (scartando audio precedente al primo video frame).
   - Inoltra **sempre il PTS originale** del `CMSampleBuffer` e appendi il pixel buffer **esclusivamente in `commandBuffer.addCompletedHandler`** verificando `isReadyForMoreMediaData`.
   - Gestisci `AVAudioSession`, interruzioni (`wasInterruptedNotification`), passaggio in background (`scenePhase`) e stop rapidi (< 0.3s) senza mai produrre file corrotti o crash.
4. **`PhotoCaptureService` + `PhotoImportViewModel` + `PhotoLibraryService`:**
   - Consenti lo scatto foto `1:1` ad alta risoluzione sia in modalità foto sia **durante la registrazione video attiva** senza interrompere `AVAssetWriter`.
   - Implementa l'importazione foto da libreria tramite `PhotosPicker` (`PhotosUI`, `.loadTransferable(type: Data.self)`), normalizza obbligatoriamente `UIImage.imageOrientation` prima di creare la `MTLTexture`, consenti di cambiare lente/filtro/particelle/slider in tempo reale sulla foto importata ed esporta il risultato renderizzato da Metal.
   - Salva foto e video su `PHPhotoLibrary.shared().performChanges` gestendo autorizzazioni `.addOnly` (`.authorized`, `.limited`, `.denied`).

---

## Step 5 — Interfaccia SwiftUI Fedele 1:1 & Feedback Aptico (`@iOS-Media-Engineer`)

- Implementa ogni view seguendo **alla lettera** `docs/UI_BLUEPRINT.md` (layout, proporzioni del mirino `1:1`, colori Hex esatti, icone/SF Symbols, stati dei pulsanti, drawer/selettori, slider densità particelle, timer REC, reticolo tap-to-focus animato, impostazioni e anteprima post-cattura).
- Integra `HapticManager` (`UIImpactFeedbackGenerator` su shutter/REC start-stop/foto in-rec; `UISelectionFeedbackGenerator` su cambio lente, filtro, particella).
- Gestisci gracefully la richiesta permessi iniziale e la schermata di recupero se fotocamera/microfono/foto sono negati.

---

## Step 6 — Audit Finale QA & Guida Build / Sideloading (`@QA-Build-Auditor`)

Prima di rispondere all'utente, esegui obbligatoriamente questo audit completo su tutto il codice in `FishEyeVideoSquare/` e correggi immediatamente qualsiasi difetto rilevato:

1. **Audit Completezza Codice:** Cerca in tutti i file `.swift` e `.metal` eventuali `TODO`, `FIXME`, `fatalError`, `preconditionFailure`, `placeholder` o funzioni vuote → devono essere **0**.
2. **Audit Permessi & Sideloading:**
   - Verifica tutte e 4 le chiavi privacy in `Info.plist`.
   - Verifica `project.pbxproj` e `project.yml`: **zero** entitlement a pagamento (`aps-environment`, `icloud`, `application-groups`, `associated-domains`, ecc.).
3. **Audit Memoria, GPU & Concorrenza:**
   - Verifica `CVMetalTextureCacheFlush`, `DispatchSemaphore`, `[weak self]` nei completion handler Metal e AVFoundation, `commandBuffer.addCompletedHandler` prima di `pixelBufferAdaptor.append`, allineamento struct `ShaderUniforms` Swift ↔ MSL.
4. **Audit Edge-Case:**
   - Switch camera fronte/retro (mirroring, torcia off, zoom reset, fps fallback).
   - Orientamento video/foto e foto importate EXIF verticali/orizzontali.
   - Scatto foto durante registrazione video attiva.
   - Background/interruzione durante registrazione video.
   - Permessi negati o accesso limitato foto.
5. **Audit Integrità Progetto Xcode:**
   - Verifica che **ogni singolo file** `.swift`, `.metal`, `.plist` e `Assets.xcassets` creato sia presente e correttamente collegato nei `PBXFileReference`, `PBXBuildFile`, `PBXSourcesBuildPhase` e `PBXResourcesBuildPhase` di `FishEyeVideoSquare.xcodeproj/project.pbxproj` (e in `project.yml`).
6. **Audit Fedeltà 1:1:** Confronta voce per voce l'implementazione con `docs/SPEC.md` e `docs/UI_BLUEPRINT.md` (conteggio lenti, filtri, particelle, slider, schermate).

---

## Output Finale Richiesto nella Chat `02`

Concludi presentando all'utente:
1. **Report di Audit `@QA-Build-Auditor`** (tabella esito di ciascun controllo: Pass/Fix applicati).
2. **Riepilogo dei moduli realizzati** con link cliccabili ai file principali in `FishEyeVideoSquare/`.
3. **Guida Passo-Passo Build & Sideloading su iPhone:**
   - **Metodo 1 — Deploy diretto via Xcode gratuito (macOS + cavo USB):** aprire `FishEyeVideoSquare.xcodeproj`, selezionare il proprio Apple ID gratuito (*Personal Team*) in *Signing & Capabilities*, impostare un Bundle Identifier univoco (es. `com.<tuonome>.fisheyevideo.square`), selezionare l'iPhone fisico, compilare (`Cmd+R`) e autorizzare il profilo sviluppatore in *Impostazioni → Generali → VPN e gestione dispositivo*.
   - **Metodo 2 — Esportazione `.ipa` e Sideloading (Sideloadly / SideStore):** build *Archive* o *Build for Generic iOS Device* (`xcodebuild -scheme FishEyeVideoSquare -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO`), impacchettamento `Payload/FishEyeVideoSquare.app` → `FishEyeVideoSquare.ipa` e installazione via **Sideloadly** (Windows/macOS) o **SideStore** (refresh on-device ogni 7 giorni, rispettando il limite di 3 app attive degli account gratuiti).
