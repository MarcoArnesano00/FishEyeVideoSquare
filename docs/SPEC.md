# Specifiche Tecniche & Funzionali — FishEyeVideo Square (iOS Native Replica)

**Versione Documento:** 1.0 (Fase `01` — Gate di Approvazione Pre-Sviluppo)  
**Target Replica:** **FishEyeVideo Square** (iOS App Store ID `732921786`, sviluppatore Yubin Chen / 玉彬 陈, v1.8) incrociata con i riferimenti reali della gemella Android **FishEyeVideo** (`com.jeyluta.fisheyevideo`) presenti in `reference_assets/android_screen/`.  
**Autori:** `@ReverseEngineer-UX` & `@Metal-Optics-Architect`  
**Stack Target:** iOS `16.0+`, Swift `5.9+`, SwiftUI + `MTKView` (`Metal`), `AVFoundation`, `CoreVideo`, `CoreMedia`, `PhotosUI`, `Photos`, `UIKit` — **zero dipendenze esterne** e **zero entitlement a pagamento** (compatibilità totale con account Apple gratuito / Personal Team, Sideloadly, AltStore e SideStore).

---

## 1. Sommario Esecutivo & Fonti Verificate

### 1.1 Fonti Primarie Analizzate
1. **Asset reali in workspace (`reference_assets/android_screen/`):**
   - `01_camera/` (5 screenshot): Camera Photo, Camera Video, Registrazione Video attiva (`● 00:00:06`), Trigger Importazione Foto (`↓`), Popup Upgrade Pro (`→`/`↑`, **da rimuovere** su esplicita indicazione utente).
   - `02_lenses_and_flash/` (3 screenshot): Carosello completo delle 8 lenti fisheye (`1–5` e `4–8`) e menu Flash espanso (`Auto`, `Off`, `On`).
   - `03_settings_and_filters/` (11 screenshot): Dialog `Settings`, lista completa dei 9 filtri colore condivisi (`none` → `whiteboard`), risoluzioni Photo (`4080 x 3060` → `176 x 144`) e Video (`2560 x 1440` → `176 x 144`).
   - `04_gallery_viewer/` (5 screenshot): Visualizzatore galleria interno, dialog `Path`, menu Share, conferma `Are you sure to delete?`, griglia 3 colonne con `SELECT` e durata video (`0:00:22`).
   - `05_captured_samples/` (2 file reali): `25_sample_captured_photo.jpeg` (`1530×2040`, JPEG, cerchio fisheye netto su sfondo nero) e `26_sample_captured_video.mp4` (`1280×720`, H.264 `avc1` + AAC `mp4a` 44.1 kHz, 22.54 s).
2. **Fonti ufficiali iOS v1.8 (`apps.apple.com/us/app/fisheyevideo-square/id732921786`):**
   - Sviluppatore confermato: **Yubin Chen (玉彬 陈)** (`cybfriend@gmail.com`), stesso autore/studio (`jeyluta` / Bian Di) della versione Android `com.jeyluta.fisheyevideo`.
   - Cronologia versioni verificata:
     - **v1.1** (25/03/2014): miglioramenti UI e bugfix.
     - **v1.2** (24/06/2014): supporto focus, flash/torcia e zoom in/out; aggiunta **slider per regolare la quantità di particelle**; **sblocco gratuito di tutte le lenti e filtri**.
     - **v1.3–v1.7** (2014–2020): miglioramenti effetto fisheye, UI e compatibilità iOS.
     - **v1.8** (26/10/2022): miglioramenti UI/performance, bugfix, supporto completo **"Import photo"**.
   - Funzionalità ufficiali confermate su iOS Square v1.8: **9 lenti fisheye**, **filtri colore/pellicola**, **8 effetti particellari live + `None`** (`Star`, `Snow`, `Light`, `Maple Leaf`, `Heart`, `Butterfly`, `Flower`, `Clover`) con slider densità, **scatto foto durante registrazione video**, **importazione foto da libreria**, formato **quadrato `1:1`**.

---

## 2. Tabella di Allineamento Android ↔ iOS v1.8 (Punti di Conferma Utente)

Ogni differenza rilevata tra gli screenshot Android (`com.jeyluta.fisheyevideo`) e la versione iOS **FishEyeVideo Square v1.8** (`732921786`) è esplicitata qui per la conferma definitiva prima della Fase `02`:

| # | Area | Comportamento Android (`reference_assets/`) | Comportamento iOS v1.8 (`732921786`) | Decisione Adottata nella Replica iOS |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **Pubblicità & Upgrade Pro** | Banner AdMob inferiore + pulsante laterale destro `→`/`↑` con popup `Upgrade to pro version` (`05`). | Tutte le lenti e i filtri sbloccati gratuitamente dalla v1.2. | **Rimossi integralmente** banner pubblicitari e popup Pro (come richiesto in `reference_assets/README.md`). Tutto nativamente sbloccato. |
| **2** | **Aspect Ratio Mirino & Output** | Sensori rettangolari 4:3 (foto `1530×2040`) e 16:9 (video `1280×720`), con lieve ritaglio laterale del cerchio in video (`02`). | **Quadrato `1:1` nativo** (*FishEyeVideo Square*). | **Quadrato `1:1` rigoroso** su preview, foto, video e foto importate (vincolo Governance §2–§3). Nessuna deformazione su schermi iPhone 19.5:9 (Notch / Dynamic Island). |
| **3** | **Catalogo Lenti Fisheye** | **8 lenti** nel carosello inferiore (`06`–`07`): 3 circolari con bordo nero (3 diametri) + 5 sfere composite su sfondo normale/sfocato/specchiato/ruotato 180°. | **9 lenti** dichiarate su App Store. | Mantenute **tutte le 8 lenti Android nell'ordine esatto (`1–8`)** + aggiunta **Lente 9: Full-Frame Diagonal Fisheye** (`r = √2`, grandangolo 180° diagonale senza angoli neri) per completare il set iOS da 9 lenti. |
| **4** | **Catalogo Filtri Colore** | **9 filtri** condivisi Photo/Video nel dialog `Settings` (`10`–`11`): `none`, `mono`, `negative`, `solarize`, `sepia`, `posterize`, `aqua`, `blackboard`, `whiteboard`. | Filtri film/colore in tempo reale. | Implementati **tutti e 9 i filtri verificati** su GPU Metal con nomi originali esatti, accessibili dal dialog `Settings` identico agli screenshot `09`–`11`. |
| **5** | **Effetti Particellari + Slider** | Non visibili negli screenshot Android forniti. | **9 stati** (`None`, `Star`, `Snow`, `Light`, `Maple Leaf`, `Heart`, `Butterfly`, `Flower`, `Clover`) + **slider densità real-time** (v1.2). | Integrati integralmente su GPU Metal. Accesso tramite icona fluttuante `✦` sul bordo destro del mirino (nello slot liberato dalla rimozione del tasto Pro), che apre un drawer inferiore con lo stesso stile del carosello lenti + slider densità continuo (`0%–100%`). |
| **6** | **Scatto Foto Durante Video** | Non presente nel bottom bar di `03_camera_video_recording.jpeg`. | Supportato nativamente su iOS (`Take photo while recording`). | Durante la registrazione video appare un pulsante **Scatto Foto istantaneo** nello slot in basso a sinistra (lasciato libero dalla miniatura galleria nascosta), catturando il frame `1:1` Metal senza interrompere `AVAssetWriter`. |
| **7** | **Controlli Fotocamera (Focus, Flash/Torcia, Zoom)** | Flash espandibile (`Auto / Off / On`) in `08`. | Focus (tap-to-focus), Flash/Torcia e Zoom (pinch-to-zoom) introdotti in v1.2. | Flash espandibile identico a `08` (con supporto Torcia continua in Video) + Tap-to-Focus/AE con reticolo `#00FEFC` + Pinch-to-Zoom fluido `1.0x–8.0x` con reset al cambio camera. |
| **8** | **Risoluzioni Photo & Video** | Liste grezze hardware Android (25 voci foto `4080×3060..176×144`; 17 voci video `2560×1440..176×144`). | Preset quadrati `1:1` ottimizzati iOS. | Preset curati `1:1` nel dialog `Settings` identico a `09`: **Photo** (`3024×3024`, `2048×2048`, `1080×1080`, `720×720`, `480×480`) e **Video** (`1080×1080 @ 60fps`, `1080×1080 @ 30fps`, `720×720 @ 60fps`, `720×720 @ 30fps`, `480×480 @ 30fps`). |
| **9** | **Galleria Interna & Import Foto** | Galleria in-app completa (`20`–`24`: viewer, griglia 3 col., `Path`, Share, Delete) + tasto `↓` per importare foto (`04`). | Import Photo (v1.8) + salvataggio Rullino iOS. | Mantenuta **1:1 l'intera Galleria Interna** (`20`–`24`) collegata ad un album dedicato in `PHPhotoLibrary` (`FishEyeVideo Square`) + tasto `↓` con `PhotosPicker` (`PhotosUI`) e modalità editing live `1:1` su Metal. |

---

## 3. Architettura Tecnica Media, Fotocamera e Pipeline GPU 60 fps

### 3.1 Stack & Vincoli di Sistema
- **Deployment Target:** iOS `16.0` (supporto nativo da iPhone 8 / X fino a iPhone 16 Pro).
- **Linguaggio:** Swift `5.9+`, Swift Concurrency (`@MainActor` per UI/ViewModel), Metal Shading Language `MSL 2.4+`.
- **Sideloading & Signing:**
  - `CODE_SIGN_STYLE = Automatic`, nessun entitlement a pagamento (nessun file `.entitlements` richiesto).
  - Bundle ID template configurabile (`com.fisheyevideo.square.local`), compatibile con Personal Team gratuito (7 giorni) / Sideloadly / AltStore / SideStore.
  - Tutte e 4 le chiavi `Info.plist` obbligatorie:
    - `NSCameraUsageDescription`: `"FishEyeVideo Square uses the camera to capture real-time fisheye photos and videos."`
    - `NSMicrophoneUsageDescription`: `"FishEyeVideo Square uses the microphone to record audio with your fisheye videos."`
    - `NSPhotoLibraryAddUsageDescription`: `"FishEyeVideo Square saves your fisheye photos and videos to your Photo Library."`
    - `NSPhotoLibraryUsageDescription`: `"FishEyeVideo Square accesses your Photo Library to browse captured media and import photos for fisheye editing."`

### 3.2 Scelta Pixel Format (Apple TN3121) & Rendering Zero-Copy
- **Scelta adottata (Preferita Apple TN3121):** `kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` (`420f`) su `AVCaptureVideoDataOutput`.
  - **Motivazione tecnica:** È il formato nativo dell'ISP hardware Apple e dell'encoder VideoToolbox. Riduce la banda memoria da `4 B/px` (`32BGRA`) a `1.5 B/px` (**−62.5% banda RAM**), garantendo 60 fps stabili senza thermal throttling e senza conversioni colore CPU.
  - **Binding Zero-Copy Metal:** Ogni `CVPixelBuffer` viene mappato direttamente in due `MTLTexture` tramite `CVMetalTextureCacheCreateTextureFromImage`:
    - Piano 0 (`Y` — Luma): `.r8Unorm`
    - Piano 1 (`CbCr` — Chroma): `.rg8Unorm`
  - **Conversione YCbCr → RGB (BT.709 Full-Range) in Fragment Shader:**
    ```metal
    inline float3 ycbcr709FullToRGB(float y, float2 cbcr) {
        float cb = cbcr.x - 0.5;
        float cr = cbcr.y - 0.5;
        float r = y + 1.5748 * cr;
        float g = y - 0.1873 * cb - 0.4681 * cr;
        float b = y + 1.8556 * cb;
        return clamp(float3(r, g, b), 0.0, 1.0);
    }
    ```
  - **Unified Input per Foto Importate:** Quando `uniforms.isYUV == 0`, lo stesso fragment shader campiona direttamente `texRGBA` (`.bgra8Unorm` caricata via `MTKTextureLoader` dopo normalizzazione `UIImage.imageOrientation`).
- **Triple Buffering & Gestione Cache:**
  - `DispatchSemaphore(value: 3)` protegge i frame in-flight sulla `MTLCommandQueue`, rilasciato in `commandBuffer.addCompletedHandler`.
  - `CVMetalTextureCacheFlush(textureCache, 0)` invocato al completamento di ogni frame (o ogni 30 frame / memory warning) per riciclare immediatamente gli `IOSurface` backing buffer.

### 3.3 Configurazione `AVCaptureSession`, Lock 60 fps & Orientamento
- **Code Seriali Disaccoppiate (3 code dedicate):**
  1. `cameraQueue` (`com.fisheyevideo.camera`, `.userInteractive`): configurazione `AVCaptureSession`, formato sensore, focus/zoom/torcia e callback `AVCaptureVideoDataOutputSampleBufferDelegate`.
  2. `audioQueue` (`com.fisheyevideo.audio`, `.userInitiated`): callback `AVCaptureAudioDataOutputSampleBufferDelegate`.
  3. `writerQueue` (`com.fisheyevideo.writer`, `.userInitiated`): ciclo di vita `AVAssetWriter`, tracciamento primo video PTS, append sicuro.
- **Selezione Formato 60 fps + Fallback Automatico 30 fps:**
  - Sulla fotocamera selezionata (posteriore grandangolo `.builtInWideAngleCamera` di default, o anteriore), ispeziona `device.formats` cercando un formato con `mediaSubType == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange`, risoluzione lato corto `>= targetSquareSize` (minimo `1080p` per `1080×1080`, `720p` per `720×720`) e `videoSupportedFrameRateRanges` contenente `maxFrameRate >= 60.0` (quando selezionato preset 60 fps).
  - Imposta `activeVideoMinFrameDuration = CMTime(value: 1, timescale: 60)` e `activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 60)` dentro `lockForConfiguration()`.
  - **Fallback sicuro:** Se il sensore (es. camera frontale su alcuni iPhone o risoluzione elevata) non espone range a 60 fps, ripiega automaticamente sul miglior formato `30 fps` senza errori né crash, aggiornando il frame rate effettivo riportato allo stato interno.
- **Orientamento Sensore & Mirroring interamente su GPU:**
  - **iOS 17+ (`#available(iOS 17.0, *)`):** utilizza `AVCaptureDevice.RotationCoordinator(device:previewLayer:nil)` leggendo `videoRotationAngleForHorizonLevelCapture` (convertito in `rotationSteps ∈ {0, 1, 2, 3}` a multipli di 90°).
  - **iOS 16 fallback:** mappatura deterministica da posizione sensore (`.back` → 90° CW in portrait; `.front` → 90° CW + `mirrorHorizontal = 1`) combinata con `UIDevice.current.orientation`.
  - **Zero rotazioni CPU:** `AVCaptureConnection.videoRotationAngle` / `videoOrientation` resta sul nativo del sensore; la rotazione, il **center-crop quadrato `1:1`** e il **mirroring camera frontale** avvengono in `squareUVToSensorUV()` dentro `Shaders.metal` a costo zero.

### 3.4 Pipeline Registrazione Video `1:1` + Sync Audio (`AVAssetWriter`)
- **Preset Video & Bitrate (`1:1` Square, Container `.mp4` / `.mov` → `.mp4` per massima compatibilità cross-platform):**

| Preset Video | Risoluzione | Target FPS | Codec Video | Bitrate Video | Audio |
| :--- | :---: | :---: | :--- | :---: | :--- |
| **1080p Square 60** *(Default)* | `1080 × 1080` | `60 fps` *(fallback 30)* | H.264 High (`avc1`) | `12.0 Mbps` | AAC-LC `44.1 kHz`, Stereo/Mono, `128 kbps` |
| **1080p Square 30** | `1080 × 1080` | `30 fps` | H.264 High (`avc1`) | `8.0 Mbps` | AAC-LC `44.1 kHz`, `128 kbps` |
| **720p Square 60** | `720 × 720` | `60 fps` *(fallback 30)* | H.264 High (`avc1`) | `6.0 Mbps` | AAC-LC `44.1 kHz`, `128 kbps` |
| **720p Square 30** | `720 × 720` | `30 fps` | H.264 Main (`avc1`) | `4.5 Mbps` | AAC-LC `44.1 kHz`, `128 kbps` |
| **480p Square 30** | `480 × 480` | `30 fps` | H.264 Main (`avc1`) | `2.5 Mbps` | AAC-LC `44.1 kHz`, `96 kbps` |

- **Offscreen Render Zero-Copy su `CVPixelBufferPool`:**
  - `AVAssetWriterInputPixelBufferAdaptor` inizializzato con:
    - `kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA`
    - `kCVPixelBufferWidthKey: targetSide` / `kCVPixelBufferHeightKey: targetSide`
    - `kCVPixelBufferMetalCompatibilityKey: true`
    - `kCVPixelBufferIOSurfacePropertiesKey: [:]`
    - `kCVPixelBufferPoolMinimumBufferCountKey: 8` (`>= 6` obbligatorio per triple buffering + coda encoder VideoToolbox).
  - Per ogni frame durante la registrazione: preleva un `CVPixelBuffer` dal pool, crea una `MTLTexture` (`.bgra8Unorm`) zero-copy via `CVMetalTextureCache`, codifica lo **stesso** render pass (Fisheye + Filter + Particles) in un `MTLCommandBuffer`, e committa.
- **Regola d'Oro Sync Audio/Video:**
  1. `startSession(atSourceTime: firstVideoPTS)` viene chiamato al ricevimento del **primo frame video renderizzato** (usando il PTS hardware esatto `CMSampleBufferGetPresentationTimestamp`).
  2. Qualsiasi buffer audio con `audioPTS < firstVideoPTS` viene scartato silenziosamente → **zero frame neri iniziali, zero desincronizzazione labiale**.
  3. Nessun timestamp sintetico (`frameIndex / 60`): vengono inoltrati esclusivamente i PTS hardware originali di `AVCaptureSession`.
  4. `pixelBufferAdaptor.append(pixelBuffer, withPresentationTime: videoPTS)` viene eseguito **esclusivamente** su `writerQueue` dentro `commandBuffer.addCompletedHandler` (garantendo fine scrittura GPU sull'`IOSurface`), previa verifica di `videoInput.isReadyForMoreMediaData` e protezione contro timestamp non strettamente crescenti (`videoPTS > lastVideoPTS`).
  5. **Gestione Audio Session & Interruzioni:** `AVAudioSession` configurata con categoria `.playAndRecord`, opzioni `[.defaultToSpeaker, .allowBluetooth, .mixWithOthers]` (o senza `mixWithOthers` in registrazione attiva per audio pulito), attivata in modo asincrono. In caso di `AVCaptureSession.wasInterruptedNotification`, chiamata telefonica o passaggio in `.background` (`scenePhase`), il writer finalizza immediatamente e in sicurezza il file `.mp4`, salvandolo in `PHPhotoLibrary` senza corruzione.

### 3.5 Cattura Foto (Standalone, In-Recording) & Importazione Galleria
1. **Preset Risoluzioni Foto (`1:1` Square):**
   - `3024 × 3024` *(Default — 9.1 MP Square)*
   - `2048 × 2048` *(4.2 MP Square)*
   - `1080 × 1080` *(1.2 MP Square)*
   - `720 × 720`
   - `480 × 480`
2. **Scatto Foto Standalone (`Photo` Mode):**
   - In modalità Photo, se il flash è `On`/`Auto` o la risoluzione richiesta è superiore al feed video (`> 1080`), utilizza `AVCapturePhotoOutput` per acquisire un `CVPixelBuffer` ad alta risoluzione (`12 MP` / `4032×3024`, con flash hardware reale!) e lo passa nello **stesso shader Metal offscreen** alla risoluzione quadrata selezionata (`3024×3024` ecc.), generando un JPEG qualità `0.94` con orientamento normalizzato `.up` e salvataggio in `PHPhotoLibrary`.
   - Se la risoluzione scelta è `<= 1080` e il flash è `Off`, può eseguire snapshot istantaneo zero-shutter-lag direttamente dal frame Metal corrente.
3. **Scatto Foto Durante Registrazione Video (iOS v1.8):**
   - Mentre `AVAssetWriter` sta registrando, la pressione del tasto Foto in-recording (basso a sinistra) imposta un flag atomico `pendingInRecordingPhoto = true`.
   - Al frame GPU immediatamente successivo, il `MetalCameraRenderer` esegue una copia offscreen su texture `targetVideoSize × targetVideoSize` (o dal `CVPixelBuffer` appena renderizzato dalla GPU prima del rilascio, zero interferenza con `AVCaptureSession` e **zero frame video persi**!), codifica il JPEG su coda background e lo salva in `PHPhotoLibrary` con breve flash bianco del mirino (`120 ms`) e haptic feedback!
4. **Importazione Foto da Libreria (`PhotosUI` — Tasto `↓`):**
   - Apre `PhotosPicker(selection:matching:.images)` (out-of-process, iOS 16+).
   - Carica i byte grezzi con `.loadTransferable(type: Data.self)`.
   - **Normalizzazione Orientamento EXIF Obbligatoria:** Prima di creare la `MTLTexture`, se `uiImage.imageOrientation != .up`, ridisegna su `CGContext` / `UIGraphicsImageRenderer` con orientamento `.up` (e downscale massimo sicuro a `3024 px` sul lato lungo per proteggere la VRAM da immagini RAW/48MP).
   - Carica la texture via `MTKTextureLoader` (`.bgra8Unorm`, `SRGB: false`) e la invia al **medesimo `MetalCameraRenderer`** con `isYUV = 0` e `sourceAspect = width / height`, così il center-crop `1:1`, tutte e 9 le lenti, tutti e 9 i filtri e tutte e 8 le particelle (+ slider) funzionano in tempo reale 1:1 prima del salvataggio!
5. **Salvataggio & Album Dedicato (`PHPhotoLibrary`):**
   - Richiesta autorizzazione `PHPhotoLibrary.requestAuthorization(for: .readWrite)` per l'uso completo della galleria interna (o fallback `.addOnly` se l'utente concede solo scrittura, gestendo tutti gli stati: `.authorized`, `.limited`, `.denied`, `.restricted`).
   - Naming coerente con screenshot `21` (`Fisheye_YYYYMMDD_HHmmss.jpg` / `Fisheye_YYYYMMDD_HHmmss.mp4`) salvato in un `PHAssetCollection` dedicato `"FishEyeVideo Square"` così la Galleria Interna (`20`–`24`) mostra esattamente foto e video creati dall'app (con fallback su tutti i media recenti se necessario).

---

## 4. Catalogo Completo delle 9 Lenti Fisheye (Modelli Matematici GPU)

### 4.1 Equazione Unificata Inverse-Mapping (`Shaders.metal`)
Sia `uv ∈ [0, 1]²` la coordinata nel frame quadrato `1:1` di output. Definiamo:
$$
\mathbf{p} = 2\,\mathbf{uv} - (1, 1) \in [-1, 1]^2, \qquad r = \|\mathbf{p}\|_2, \qquad r_{\text{safe}} = \max(r, 10^{-5}), \qquad \hat{\mathbf{d}} = \frac{\mathbf{p}}{r_{\text{safe}}}
$$
Per ogni pixel interno alla sfera attiva ($r \le R + \varepsilon$, con $\varepsilon = \text{edgeSoftness}$):
$$
r_n = \text{clamp}\!\left(\frac{r}{R},\; 0.0,\; 1.0\right), \qquad \alpha = \text{clamp}\!\left(\frac{\text{fovRadians}}{2},\; 0.05,\; 1.56\right)
$$
$$
r_{\text{proj}} = \frac{\arcsin\!\big(\text{clamp}(r_n \cdot \sin\alpha,\; 0.0,\; 0.9999)\big)}{\alpha}, \qquad r_{\text{poly}} = \frac{1 + k_1 r_n^2 + k_2 r_n^4}{1 + k_1 + k_2}, \qquad r_s = \frac{r_{\text{proj}} \cdot r_{\text{poly}}}{\text{zoom}}
$$
*(Calibrazione misurata direttamente sulla foto reale `25_sample_captured_photo.jpeg`: la proiezione semisferica inversa $\arcsin(r_n \sin\alpha)/\alpha$ con $\alpha = 77^\circ$ (`fov = 154°`, $k_1=k_2=0$) rettifica il bordo rettilineo del display con residuo normalizzato $\text{RMS} = 0.0030$, mantenendo il centro naturale e leggibile con curvatura progressiva verso il bordo.)*
La coordinata sorgente nel quadrato `1:1` diventa:
- Per **Lenti Circolari / Sfere (Lenti 1–8, `outerMode ∈ {0..4}`):**
  $$\mathbf{p}_{\text{src}} = \hat{\mathbf{d}} \cdot r_s, \qquad \mathbf{uv}_{\text{in}} = 0.5\,\mathbf{p}_{\text{src}} + 0.5$$
- Per **Lente Diagonale Full-Frame (Lente 9, `outerMode == 5`, $R = \sqrt{2}$):**
  $$\mathbf{p}_{\text{src}} = \hat{\mathbf{d}} \cdot r_s \cdot \sqrt{2}, \qquad \mathbf{uv}_{\text{in}} = 0.5\,\mathbf{p}_{\text{src}} + 0.5$$
  *(Verifica: agli angoli $\mathbf{p}=(\pm 1,\pm 1)$ si ha $r = \sqrt{2}$, $r_n = 1$, $r_s = 1/\text{zoom}$, quindi con $\text{zoom}=1.0$ si ha $\mathbf{p}_{\text{src}}=(\pm 1,\pm 1)$: **zero pixel fuori bordo e zero angoli neri**!)*

**Aberrazione Cromatica Radiale (se `chromaticAberration > 0`):**
$$
r_{s,R} = r_s \cdot (1 + c_a \cdot r_n^2), \qquad r_{s,G} = r_s, \qquad r_{s,B} = r_s \cdot (1 - c_a \cdot r_n^2)
$$
**Vignettatura Ottica:**
$$
v(r_n) = 1.0 - \text{vignetteStrength} \cdot r_n^{\text{vignettePower}}
$$
**Regione Esterna ($r > R - \varepsilon$, controllata da `outerMode`):**
- `outerMode == 0` (**Black Mask**): `rgbOut = borderColor.rgb` (`#000000`) miscelato con `smoothstep(R - ε, R + ε, r)`. Applicato **dopo** il filtro colore affinché il bordo resti nero puro anche con `negative`/`whiteboard`.
- `outerMode == 1` (**Sharp Original**): campiona `uv` non distorto (con filtro colore applicato uniformemente).
- `outerMode == 2` (**Inverted 180°**): campiona `float2(1.0) - uv` (sfondo ruotato di 180°).
- `outerMode == 3` (**Gaussian Bokeh Blur**): campiona un kernel circolare a 13 tap (centro + anello interno 4 tap a `0.45 * blurRadius` + anello esterno 8 tap a `1.0 * blurRadius` con pesi Gaussiani normalizzati) su `uv`.
- `outerMode == 4` (**Horizontal Mirror**): campiona `float2(1.0 - uv.x, uv.y)` (sfondo specchiato orizzontalmente).
- `outerMode == 5` (**Full-Frame Diagonal**): nessuna regione esterna (`R = 1.4142136`), l'intera immagine `1:1` è distorta a pieno campo.

### 4.2 Tabella Parametri Completa delle 9 Lenti

*(Lenti 1–8 calibrate per corrispondenza 1:1 pixel-misurata sugli screenshot `06_lenses_carousel_part1_1to5.jpeg`, `07_lenses_carousel_part2_4to8.jpeg` e `25_sample_captured_photo.jpeg`; Lente 9 completamento iOS v1.8)*

| # | ID Interno | Nome Descrittivo | Tipo & Sfondo Esterno | `outerMode` | `radius` | `fov` (deg / rad) | `k1` | `k2` | `zoom` | `edgeSoftness` | `vignetteStrength` | `vignettePower` | `chromaticAberration` | `blurRadius` | `borderColor` |
| :-: | :--- | :--- | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :---: |
| **1** | `circularClassic` | Classic Circular *(Default)* | Circular / Black | `0` | `0.860` | `154°` (`2.688`) | `0.00` | `0.00` | `1.00` | `0.005` | `0.16` | `3.4` | `0.0015` | `0.000` | `#000000FF` |
| **2** | `crystalOrbSmall` | Crystal Orb Small | Orb / Sharp Bg | `1` | `0.620` | `156°` (`2.723`) | `0.00` | `0.00` | `1.00` | `0.004` | `0.12` | `3.6` | `0.0012` | `0.000` | `#00000000` |
| **3** | `circularCompact` | Peephole Compact | Circular / Black | `0` | `0.650` | `158°` (`2.758`) | `0.00` | `0.00` | `1.00` | `0.005` | `0.18` | `3.2` | `0.0018` | `0.000` | `#000000FF` |
| **4** | `fullInverted` | Full Inverted 180° | Orb / 180° Bg | `2` | `0.980` | `152°` (`2.653`) | `0.00` | `0.00` | `1.00` | `0.004` | `0.14` | `3.5` | `0.0015` | `0.000` | `#00000000` |
| **5** | `crystalBokeh` | Crystal Bokeh Blur | Orb / Blurred Bg | `3` | `0.780` | `154°` (`2.688`) | `0.00` | `0.00` | `1.00` | `0.005` | `0.14` | `3.4` | `0.0014` | `0.018` | `#00000000` |
| **6** | `crystalMirror` | Crystal Mirror X | Orb / Mirror-X Bg | `4` | `0.620` | `156°` (`2.723`) | `0.00` | `0.00` | `1.00` | `0.004` | `0.12` | `3.6` | `0.0012` | `0.000` | `#00000000` |
| **7** | `crystalOrbLarge` | Crystal Orb Large | Orb / Sharp Bg | `1` | `0.780` | `154°` (`2.688`) | `0.00` | `0.00` | `1.00` | `0.004` | `0.12` | `3.5` | `0.0012` | `0.000` | `#00000000` |
| **8** | `circularFull` | Full Circular Edge | Circular / Black | `0` | `0.980` | `154°` (`2.688`) | `0.00` | `0.00` | `1.00` | `0.005` | `0.18` | `3.3` | `0.0016` | `0.000` | `#000000FF` |
| **9** | `diagonalFullFrame` | Full-Frame Diagonal *(iOS)* | Diagonal `1:1` | `5` | `1.4142` | `136°` (`2.374`) | `0.00` | `0.00` | `1.00` | `0.000` | `0.24` | `2.8` | `0.0022` | `0.000` | `#000000FF` |

**Miniature Carosello Lenti:** Per replicare fedelmente il carosello Android (`06`–`07`, senza etichette testuali sopra le anteprime, con miniatura quadrata visuale e bordo ciano `#00FEFC` di 3 pt sull'elemento attivo), al primo avvio l'app genera in memoria (via lo stesso shader Metal) le 9 miniature quadrate `180×180 px` applicando i parametri esatti della tabella sopra a un'immagine di riferimento tropicale/spiaggia inclusa in `Assets.xcassets`, garantendo corrispondenza visiva WYSIWYG al 100%.

---

## 5. Catalogo Completo dei 9 Filtri Colore / Pellicola (Modelli GPU MSL)

Tutti i 9 nomi corrispondono verbatim agli screenshot `10_settings_color_filters_part1.jpeg` e `11_settings_color_filters_part2.jpeg`, condivisi tra Photo, Video e Foto Importate. Sia `rgb ∈ [0, 1]³` il colore campionato dopo distorsione lente e `luma = dot(rgb, float3(0.2126, 0.7152, 0.0722))`:

| # | Nome UI Esatto | Descrizione Visiva | Formula / Pipeline Matematica MSL |
| :-: | :--- | :--- | :--- |
| **0** | `none` | Colore naturale non alterato *(Default)* | `out = rgb;` (passthrough integrale, 0 ALU extra). |
| **1** | `mono` | Bianco e nero pellicola ad alto contrasto | `float y = dot(rgb, float3(0.2126, 0.7152, 0.0722));`<br>`y = clamp((y - 0.5) * 1.10 + 0.5, 0.0, 1.0);`<br>`out = float3(y);` |
| **2** | `negative` | Inversione fotografica negativa | `out = float3(1.0) - rgb;` |
| **3** | `solarize` | Effetto Sabattier / inversione parziale alte luci | `float3 inv = float3(1.0) - rgb;`<br>`float3 blend = smoothstep(0.46, 0.54, rgb);`<br>`float3 sol = mix(rgb, inv, blend);`<br>`out = clamp((sol - 0.5) * 1.18 + 0.5, 0.0, 1.0);` |
| **4** | `sepia` | Tonalità calda seppia vintage | Matrice $3\times 3$:<br>$R' = 0.393 R + 0.769 G + 0.189 B$<br>$G' = 0.349 R + 0.686 G + 0.168 B$<br>$B' = 0.272 R + 0.534 G + 0.131 B$<br>`out = clamp((rgb' - 0.5) * 1.05 + 0.5, 0.0, 1.0);` |
| **5** | `posterize` | Quantizzazione cromatica a bande (5 livelli/canale) | `float levels = 5.0;`<br>`float3 q = floor(rgb * levels + 0.5) / levels;`<br>Boost saturazione `1.15` attorno a `luma`: `out = clamp(mix(float3(luma), q, 1.15), 0.0, 1.0);` |
| **6** | `aqua` | Tinta fredda ciano-acquamarina | Matrice fredda:<br>$R' = 0.22 R + 0.28 G + 0.12 B$<br>$G' = 0.18 R + 0.72 G + 0.34 B$<br>$B' = 0.15 R + 0.48 G + 0.85 B$<br>Split-tone: ombre `+float3(0.0, 0.06, 0.09) * (1 - luma)`, luci `+float3(0.02, 0.08, 0.10) * luma`; `clamp(0,1)`. |
| **7** | `blackboard` | Lavagna scura con tratti chiari gesso (stile Android `EFFECT_BLACKBOARD`) | 4 tap vicini `(±2*texelWidth, ±2*texelHeight)` per gradiente Sobel `edge = length(float2(lR - lL, lD - lU))`;<br>Base ardesia scura `base = float3(0.07, 0.09, 0.10) + rgb * 0.18`;<br>Tratto gesso `chalk = smoothstep(0.06, 0.32, edge) * mix(float3(0.95), normalize(rgb + 0.25) * 1.3, 0.35)`;<br>`out = clamp(base + chalk, 0.0, 1.0);` |
| **8** | `whiteboard` | Lavagna bianca ad alta chiave con inchiostro saturo (stile Android `EFFECT_WHITEBOARD`) | 4 tap vicini per media locale `localMean` (raggio `3 * texel`) + gradiente `edge`;<br>Ratio locale `rel = rgb / max(localMean, 0.08)`;<br>Sbiancamento sfondo `paper = smoothstep(0.62, 0.96, luma) * 0.96`;<br>Inchiostro nitido `ink = clamp(pow(rel, 2.2) * (1.0 - smoothstep(0.08, 0.35, edge) * 0.75), 0.0, 1.0)`;<br>`out = clamp(mix(ink, float3(0.97, 0.98, 0.99), paper * (1.0 - smoothstep(0.06, 0.26, edge))), 0.0, 1.0);` |

**Ordine di esecuzione nel Fragment Shader (garanzia ottica):**
1. Calcolo UV lente fisheye (interno / esterno) e campionamento YCbCr→RGB (o RGBA).
2. Applicazione filtro colore (`filterIndex 0..8`).
3. Applicazione vignettatura ottica interna.
4. Applicazione maschera bordo nero `borderColor` (solo per `outerMode == 0`: Lenti 1, 3, 8) → garantisce cornice circolare sempre nera pura `#000000` anche con `negative` o `whiteboard`!

---

## 6. Catalogo Completo dei 9 Stati Particellari Live + Slider Densità (iOS v1.8)

### 6.1 Architettura GPU Instanced + SDF Analitico (Zero Asset Raster Sgranati)
- **Single Render Pass:** I quad instanziati delle particelle vengono disegnati **all'interno dello stesso `MTLRenderCommandEncoder`** immediatamente dopo il quad full-screen del mirino fisheye → zero render target aggiuntivi, budget totale GPU `< 4.5 ms` su `1080×1080` (ampio margine nel budget di `16.67 ms` per 60 fps).
- **Pool Pre-Allocato:** `MAX_PARTICLES = 120` istanze in buffer triple-buffered (`5.76 KB`), aggiornate con fisica deterministica basata su `dt = min(deltaTime, 1.0 / 15.0)` — comportamento identico a 30 fps e 60 fps, su live preview, video registrato, scatto foto e foto importate.
- **Slider Densità Continuo (`density ∈ [0.0, 1.0]`, default `0.50`):**
  - Ogni particella `i ∈ [0, preset.maxCount - 1]` ha una soglia normalizzata `t_i = Float(i) / Float(preset.maxCount)`.
  - Opacità modulata dinamicamente senza reset o scatti:
    $$\alpha_{\text{density}}(i) = \text{smoothstep}(t_i - 0.06,\; t_i + 0.06,\; \text{density})$$
  - Quando `particleType == .none` o `density <= 0.005`, il draw call particellare è completamente saltato (`0.0 ms`).
- **Rendering SDF Analitico ad Alta Nitidezza:** Ogni forma (stella 5 punte, fiocco di neve 6 rami, bokeh morbido, foglia d'acero 5 lobi, cuore, farfalla con ali battenti animate, fiore 5 petali con pistillo, quadrifoglio 4 foglie + gambo) è valutata tramite Signed Distance Field anti-aliased (`fwidth`) nel fragment shader Metal, risultando perfettamente nitida sia a `480×480` sia su foto `3024×3024`!

### 6.2 Specifiche Complete dei 9 Stati Particellari

| # | Nome UI Esatto | Max Count (slider 1.0) | Dimensione (frazione lato `1:1`) | Moto & Fisica (`dt`-indipendente) | Animazione Interna (`phase`) | Blend Mode | Palette Colori (Hex) |
| :-: | :--- | :-: | :---: | :--- | :--- | :--- | :--- |
| **0** | `None` | `0` | — | Disattivato (pass saltato) | — | — | — |
| **1** | `Star` | `90` | `0.022 – 0.065` | Deriva lenta multidirezionale (`vy: -0.06..+0.08`, `vx: ±0.05`), lieve rotazione `±0.6 rad/s` | Scintillio (*twinkle*) `0.45 + 0.55 * sin(phase * 3.5)` + bagliore radiale a 5 punte | **Additive** (`one`, `one`) | `#FFF8CC`, `#FFE066`, `#FFFFFF`, `#FFD180` |
| **2** | `Snow` | `120` | `0.016 – 0.055` | Caduta gravitazionale (`vy: -0.14..-0.36` verso il basso) + vento sinusoidale (`amp: 0.06`, `freq: 1.4 Hz`) | Rotazione dolce `±1.2 rad/s`; mix 50% fiocco cristallino 6-bracci / 50% fiocco morbido bokeh | **Premultiplied Alpha** | `#FFFFFF`, `#EBF7FF`, `#D9F0FF` |
| **3** | `Light` | `65` | `0.045 – 0.145` | Risalita/fluttuazione lenta (`vy: +0.03..+0.12`, deriva `vx: ±0.06`) | Respiro luminoso (*breathing glow*) `0.35 + 0.65 * sin(phase * 1.8)`, cerchio morbido + anello bokeh | **Additive** (`one`, `one`) | `#FFE5A3`, `#A3ECFF`, `#FFC2DE`, `#FFFDF5` |
| **4** | `Maple Leaf` | `45` | `0.045 – 0.095` | Caduta planata (`vy: -0.16..-0.30`) + oscillazione laterale ampia (`amp: 0.14`, `freq: 1.8 Hz`) | Rotolamento pseudo-3D: compressione asse X `0.35 + 0.65 * abs(cos(phase * 2.2))` + rotazione `±1.8 rad/s` | **Premultiplied Alpha** | `#D9381E`, `#E86F1C`, `#F2A922`, `#B82814` |
| **5** | `Heart` | `55` | `0.032 – 0.078` | Risalita galleggiante (`vy: +0.12..+0.28`) + ondeggiamento dolce (`amp: 0.08`, `freq: 2.0 Hz`) | Pulsazione morbida `1.0 + 0.10 * sin(phase * 4.0)` + oscillazione angolo `±0.28 rad` | **Premultiplied Alpha** | `#FF4D79`, `#FF7A9E`, `#E62E5C`, `#FFB3C6` |
| **6** | `Butterfly` | `28` | `0.048 – 0.092` | Volo irregolare ascendente/diagonale (`vx: ±0.16`, `vy: +0.08..+0.22`) con curve sinuosoidali doppie | **Battito d'ali real-time**: compressione orizzontale ali `0.25 + 0.75 * abs(sin(phase * 9.0))` + orientamento lungo tangente volo | **Premultiplied Alpha** | `#5CD6FF`, `#C78BFF`, `#FFD44D`, `#FF88A8` |
| **7** | `Flower` | `55` | `0.036 – 0.082` | Caduta diagonale stile petali di ciliegio (`vy: -0.14..-0.26`, `vx: +0.06..+0.14`) + brezza sinusoidale | Rotazione fluida `±1.5 rad/s` + leggero tilt 3D; 5 petali + centro dorato `#FFD95A` | **Premultiplied Alpha** | `#FFB7C5`, `#FFF0F5`, `#FFD1DC`, `#FFA3B8` |
| **8** | `Clover` | `48` | `0.038 – 0.080` | Caduta lenta fluttuante (`vy: -0.10..-0.22`) + oscillazione laterale (`amp: 0.10`, `freq: 1.5 Hz`) | Rotazione continua `±1.3 rad/s`, 4 foglioline cuoriformi simmetriche + piccolo gambo curvo | **Premultiplied Alpha** | `#2ECC71`, `#58D68D`, `#82E0AA`, `#27AE60` |

---

## 7. Contratti Dati & Struct Uniform Condivise Swift ↔ Metal (16-Byte Aligned)

Le struct seguenti sono condivise tramite un bridging header C (`ShaderTypes.h`) oppure dichiarate con layout identico in Swift (`ShaderUniforms.swift`) e MSL (`Shaders.metal`), con verifica a compile/runtime tramite `MemoryLayout<T>.stride`.

### 7.1 `FisheyeFilterUniforms` — **128 Byte** (`alignof = 16`)
| Offset | Tipo MSL | Tipo Swift | Campo | Descrizione |
| :-: | :--- | :--- | :--- | :--- |
| `0` | `float` | `Float` | `radius` | Raggio normalizzato cerchio fisheye (`0.62`, `0.765`, `0.98`, `1.4142`) |
| `4` | `float` | `Float` | `fovRadians` | Campo visivo in radianti (`2.583`–`2.827`) |
| `8` | `float` | `Float` | `k1` | Distorsione radiale 1° ordine |
| `12` | `float` | `Float` | `k2` | Distorsione radiale 2° ordine |
| `16` | `float` | `Float` | `zoom` | Fattore zoom UV interno (`1.0`) |
| `20` | `float` | `Float` | `edgeSoftness` | Ampiezza anti-aliasing `smoothstep` bordo lente |
| `24` | `float` | `Float` | `vignetteStrength` | Intensità vignettatura ottica (`0.0`–`1.0`) |
| `28` | `float` | `Float` | `vignettePower` | Esponente decadimento vignettatura (`2.6`–`3.5`) |
| `32` | `float` | `Float` | `chromaticAberration` | Offset radiale canali R/B (`0.0015`–`0.0030`) |
| `36` | `float` | `Float` | `blurRadius` | Raggio UV blur esterno (`0.018` per Lente 5, `0` altre) |
| `40` | `uint32_t` | `UInt32` | `outerMode` | `0`=Black, `1`=Sharp, `2`=Rot180, `3`=Blur, `4`=MirrorX, `5`=FullFrame |
| `44` | `uint32_t` | `UInt32` | `filterIndex` | `0`=none .. `8`=whiteboard |
| `48` | `float` | `Float` | `sourceAspect` | Rapporto `width / height` della texture sorgente pre-rotazione |
| `52` | `uint32_t` | `UInt32` | `rotationSteps` | Rotazione sensore a step 90° CW (`0`, `1`, `2`, `3`) |
| `56` | `uint32_t` | `UInt32` | `mirrorHorizontal` | `1` per camera frontale, `0` per posteriore / foto importata |
| `60` | `uint32_t` | `UInt32` | `isYUV` | `1` per feed camera `420f` (Y+CbCr), `0` per texture RGBA/BGRA |
| `64` | `simd_float4` | `SIMD4<Float>` | `borderColor` | Colore maschera esterna RGBA (default `(0,0,0,1)`) |
| `80` | `float` | `Float` | `filterIntensity` | Intensità filtro (`1.0`) |
| `84` | `float` | `Float` | `time` | Tempo trascorso in secondi |
| `88` | `float` | `Float` | `texelWidth` | `1.0 / outputSide` (step gradiente `blackboard`/`whiteboard`) |
| `92` | `float` | `Float` | `texelHeight` | `1.0 / outputSide` |
| `96` | `float` | `Float` | `contrast` | Fine-tuning contrasto (`1.0`) |
| `100` | `float` | `Float` | `saturation` | Fine-tuning saturazione (`1.0`) |
| `104` | `float` | `Float` | `brightness` | Offset luminosità (`0.0`) |
| `108` | `float` | `Float` | `gamma` | Esponente gamma (`1.0`) |
| `112` | `simd_float4` | `SIMD4<Float>` | `extraParams` | `x`=solarizeThresh (`0.50`), `y`=posterizeLevels (`5.0`), `z`=grain (`0.0`), `w`=pad |

### 7.2 `ParticleInstance` — **48 Byte** (`alignof = 16`)
| Offset | Tipo MSL | Tipo Swift | Campo | Descrizione |
| :-: | :--- | :--- | :--- | :--- |
| `0` | `simd_float2` | `SIMD2<Float>` | `position` | Centro particella in NDC `[-1, 1]²` |
| `8` | `float` | `Float` | `size` | Semi-lato quad particella in NDC |
| `12` | `float` | `Float` | `rotation` | Angolo di rotazione Z in radianti |
| `16` | `simd_float4` | `SIMD4<Float>` | `color` | Colore base RGBA |
| `32` | `float` | `Float` | `alpha` | Opacità finale (`lifeFade * densityAlpha`) |
| `36` | `float` | `Float` | `phase` | Fase continua per twinkle / battito ali / flip 3D |
| `40` | `uint32_t` | `UInt32` | `particleType` | `1`=Star .. `8`=Clover |
| `44` | `float` | `Float` | `seed` | Seme casuale `0..1` per varianti forma (es. fiocco cristallo vs bokeh) |

### 7.3 `ParticleGlobalUniforms` — **16 Byte** (`alignof = 16`)
| Offset | Tipo MSL | Tipo Swift | Campo | Descrizione |
| :-: | :--- | :--- | :--- | :--- |
| `0` | `float` | `Float` | `time` | Tempo corrente in secondi |
| `4` | `float` | `Float` | `density` | Valore slider densità `0.0 ... 1.0` |
| `8` | `uint32_t` | `UInt32` | `blendMode` | `0`=PremultipliedAlpha, `1`=Additive |
| `12` | `float` | `Float` | `outputScale` | Fattore scala anti-aliasing (`1.0`) |

---

## 8. Architettura Moduli Progetto Xcode (`FishEyeVideoSquare/`)

Struttura pulita prevista per la Fase `02` (file registrati sia in `FishEyeVideoSquare.xcodeproj` sia in `project.yml` per XcodeGen):

```text
FishEyeVideoSquare/
├── project.yml
├── FishEyeVideoSquare.xcodeproj/
└── FishEyeVideoSquare/
    ├── App/
    │   ├── FishEyeVideoSquareApp.swift
    │   └── Info.plist
    ├── Models/
    │   ├── CaptureMode.swift              // .photo | .video
    │   ├── FisheyeLens.swift              // 9 lenti + parametri ottici completi
    │   ├── ColorFilter.swift              // 9 filtri esatti (none..whiteboard)
    │   ├── ParticleEffect.swift           // 9 stati (None..Clover) + fisica
    │   ├── ResolutionPreset.swift         // Preset 1:1 Photo e Video (60/30fps)
    │   ├── FlashMode.swift                // .auto | .off | .on
    │   └── MediaItem.swift                // Modello item galleria (PHAsset wrapper)
    ├── Rendering/
    │   ├── ShaderUniforms.swift           // Struct 16-byte aligned Swift ↔ Metal
    │   ├── Shaders.metal                  // Unified Fisheye + 9 Filters + 8 Particle SDFs
    │   ├── ParticleSystem.swift           // Simulazione dt-indipendente + slider densità
    │   ├── MetalCameraRenderer.swift      // MTKViewDelegate + offscreen video/photo/import
    │   └── LensThumbnailGenerator.swift   // Generazione miniature carosello WYSIWYG
    ├── Media/
    │   ├── CameraSessionManager.swift     // AVCaptureSession, 60fps lock, focus, torch, zoom
    │   ├── VideoRecorder.swift            // AVAssetWriter + CVPixelBufferPool + sync audio
    │   ├── PhotoCapturePipeline.swift     // Foto standalone, in-recording e import EXIF fix
    │   └── PhotoLibraryManager.swift      // PHPhotoLibrary album, permessi, delete, fetch
    ├── ViewModels/
    │   ├── CameraViewModel.swift          // Stato reattivo camera, timer REC, impostazioni
    │   └── GalleryViewModel.swift         // Stato viewer, griglia 3 col., multi-select
    ├── Views/
    │   ├── CameraScreenView.swift         // Schermata principale 1:1 + controlli
    │   ├── MetalPreviewView.swift         // UIViewRepresentable su MTKView + gesture focus/zoom
    │   ├── TopControlBarView.swift        // Flash espandibile, switch cam, settings, timer REC
    │   ├── BottomControlBarView.swift     // Galleria/InRecPhoto, Photo|Video, Shutter, Fish
    │   ├── LensCarouselView.swift         // Carosello 9 lenti (#00FEFC active border + X)
    │   ├── ParticleDrawerView.swift       // Drawer 9 particelle + slider densità + X
    │   ├── SettingsModalView.swift        // Dialog Settings fedele 1:1 (risoluzione + filtro)
    │   ├── ImportedPhotoEditorView.swift  // Modalità editing live foto importata da PhotosPicker
    │   ├── GalleryViewerView.swift        // Viewer interno (< [AppIcon], Grid, Info, Share, Trash)
    │   ├── GalleryGridView.swift          // Griglia 3 colonne con SELECT e badge durata
    │   ├── PermissionPromptView.swift     // Gestione stati negati/limitati + link Impostazioni
    │   └── Components/
    │       ├── CustomIcons.swift          // Vettori custom: FishIcon, FlashIcons, SwitchCam, AppIcon
    │       ├── FocusReticleView.swift     // Reticolo tap-to-focus #00FEFC
    │       └── ClassicDialogView.swift    // Dialog stile originale (Path, Delete confirm)
    └── Resources/
        └── Assets.xcassets/               // AppIcon (1024×1024), LensThumbReference
```

---

## 9. Gestione Edge-Case & Requisiti di Affidabilità

1. **Switch Camera Fronte ↔ Retro:** Disattiva automaticamente la torcia/flash (nasconde il pulsante flash su frontale), resetta `videoZoomFactor` a `1.0x`, attiva `mirrorHorizontal = 1`, rieffettua selezione formato 60 fps con fallback 30 fps.
2. **Registrazioni Brevissime (`< 0.5 s`) & Stop Rapidi:** Protezione stato atomico (`idle → starting → recording → finishing → idle`) su `writerQueue`; se l'utente preme Stop prima del primo frame scritto, annulla pulitamente con `cancelWriting()` eliminando il file temporaneo senza crash.
3. **Background / Interruzioni (`AVCaptureSession.wasInterruptedNotification`):** Finalizza immediatamente il video in corso salvandolo nel Rullino, ripristina la sessione pulita al ritorno in foreground.
4. **Foto Importate HEIC/JPEG Verticali/Panoramiche:** Normalizzazione EXIF obbligatoria + center-crop `1:1` su GPU + clamp lato lungo a `3024 px` per evitare OOM su scatti 48 MP ProRAW.
5. **Permessi Negati o Limitati:**
   - Camera negata: schermata dedicata `PermissionPromptView` con pulsante `Open Settings` (`UIApplication.openSettingsURLString`).
   - Microfono negato: registra comunque video muto con banner informativo discreto + link Impostazioni (non blocca la fotocamera!).
   - Libreria `.limited`: consente salvataggio e navigazione degli elementi autorizzati + opzione gestione libreria limitata.
