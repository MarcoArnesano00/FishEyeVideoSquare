---
trigger: always_on
description: Governance tecnica, fedeltà 1:1, pipeline GPU Metal 60fps, AVAssetWriter sync e compatibilità sideloading gratuito per la replica iOS nativa di FishEyeVideo Square.
---

# Project Governance — FishEyeVideo Square (iOS Native Replica)

Queste regole hanno valore vincolante in **tutte le fasi** (`00`, `01`, `02`) e per **tutti gli agenti** che operano su questo workspace.

---

## 1. Identità del Progetto & Gerarchia delle Fonti di Verità

L'obiettivo è costruire una replica iOS nativa e fedele 1:1 dell'app **FishEyeVideo Square** (Apple App Store ID `732921786`, sviluppatore Yubin Chen / 玉彬 陈, v1.8), incrociata con la versione gemella Android **FishEyeVideo** (`com.jeyluta.fisheyevideo`).

### Gerarchia vincolante delle fonti (Source of Truth)
1. **Riferimenti reali forniti dall'utente** (`reference_assets/` e allegati in chat): screenshot dell'app Android funzionante ed eventuali risorse/icone/sprite/stringhe estratte dal `.apk` originale.
2. **Funzionalità documentate della v1.8 iOS** (`732921786`): in particolare l'insieme completo di lenti fisheye (es. 9 lenti iOS vs 8 Android da verificare in Fase `01`), gli effetti particellari live (es. *Star, Snow, Light, Maple Leaf, Heart, Butterfly, Flower, Clover, None*) con **slider densità in tempo reale** (v1.2), lo **scatto foto durante la registrazione video**, l'**importazione foto dalla galleria** (v1.1 / v1.8) e i controlli di **focus, flash/torcia e zoom** (v1.2).
3. **Specifiche approvate**: `docs/SPEC.md` e `docs/UI_BLUEPRINT.md`, una volta revisionati e confermati dall'utente al termine della Fase `01`.

---

## 2. Fedeltà 1:1 e Zero Invenzioni

- **Divieto di redesign:** È vietato modernizzare l'interfaccia, sostituire i selettori originali con controlli generici iOS/Liquid Glass/TabView non presenti nell'app, cambiare il formato quadrato `1:1` del mirino o introdurre feature arbitrarie.
- **Allineamento pixel-per-pixel:** Posizione dei pulsanti, proporzioni del mirino `1:1`, gerarchia cromatica (hex esatti), icone, comportamenti modali e transizioni devono corrispondere esattamente a `docs/UI_BLUEPRINT.md`.
- **Trasparenza sulle discrepanze Android ↔ iOS v1.8:** Ogni differenza tra gli screenshot Android e le funzioni documentate della v1.8 iOS deve essere esplicitata in `docs/SPEC.md` e confermata dall'utente prima della scrittura del codice.
- **Divieto di assunzioni non verificate:** Non inventare mai nomi di lenti, filtri o particelle; ricavarli esclusivamente dagli screenshot reali, dall'eventuale `.apk` o da fonti ufficiali verificate.

---

## 3. Standard Tecnici iOS, GPU Metal (60 fps) e Pipeline Media

### 3.1 Stack Target
- **Deployment Target:** iOS `16.0+`
- **Linguaggio & UI:** Swift `5.9+`, SwiftUI (interfaccia e stato) + `UIViewRepresentable` su `MTKView` (preview Metal).
- **Framework nativi:** `AVFoundation`, `Metal`, `MetalKit`, `CoreVideo`, `CoreMedia`, `PhotosUI`, `Photos` (`PHPhotoLibrary`), `UIKit` (haptics, orientation, share sheet).
- **Zero dipendenze esterne inutili:** Evitare pod/package di terze parti o framework dinamici non indispensabili (riduce complessità build e non consuma App ID su account gratuiti).

### 3.2 Rendering GPU Real-Time a 60 fps (Zero-Copy)
- **Tutto su GPU:** Distorsione fisheye (circolare e diagonale), vignettatura, color grading dei filtri pellicola e sistema particellare animato devono girare interamente su **Metal** (`.metal`), mai tramite filtri CPU o `UIImage` per frame.
- **Zero-Copy Texture Binding:** Mappare ogni `CVPixelBuffer` proveniente da `AVCaptureVideoDataOutput` direttamente in `MTLTexture` tramite `CVMetalTextureCacheCreateTextureFromImage` senza copie CPU.
- **Concorrenza & Triple Buffering:** Usare un `DispatchSemaphore(value: 3)` per sincronizzare i frame in-flight sulla `MTLCommandQueue` ed evitare stalli o picchi VRAM. Eseguire `CVMetalTextureCacheFlush(cache, 0)` con regolarità.
- **Scelta Pixel Format (Apple TN3121):**
  - **Preferito per recording 60fps e termica ottimale:** `kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` (nativo del sensore e di VideoToolbox), con binding a 2 piani in Metal (`r8Unorm` Y + `rg8Unorm` UV) e conversione YCbCr→RGB (matrice BT.709 / BT.601 full-range) integrata nel fragment shader.
  - **Alternativa documentata:** `kCVPixelFormatType_32BGRA` (`bgra8Unorm` diretto), accettabile per `1080x1080@60fps` su SoC A12+ solo se motivata in `docs/SPEC.md` e testata per assenza di drop frame.
- **Lock 60 fps su `AVCaptureDevice`:** Selezionare esplicitamente un `activeFormat` con supporto `60 fps` (`videoSupportedFrameRateRanges`) e impostare `activeVideoMinFrameDuration` e `activeVideoMaxFrameDuration` a `CMTime(value: 1, timescale: 60)`, con fallback automatico e sicuro a `30 fps` su sensori (es. camera frontale o risoluzioni elevate) che non supportano 60 fps.
- **Orientamento Sensore & Mirroring su GPU:**
  - Su **iOS 17+** usare `AVCaptureDevice.RotationCoordinator` (`#available(iOS 17.0, *)`); su **iOS 16** usare fallback controllato basato su orientamento sensore/interfaccia.
  - Evitare rotazioni pixel costose su CPU: applicare rotazione, **center-crop quadrato `1:1`** e **mirroring orizzontale (camera frontale)** direttamente tramite matrice UV nel vertex shader Metal.

### 3.3 Registrazione Video `1:1` e Sincronizzazione Audio/Video (`AVAssetWriter`)
- **Code Seriali Disaccoppiate:** Separare rigorosamente:
  1. `cameraQueue` (session config e `AVCaptureVideoDataOutput`),
  2. `audioQueue` (`AVCaptureAudioDataOutput`),
  3. `writerQueue` (stato e append su `AVAssetWriter`).
  Mai bloccare il main thread o la `cameraQueue` in attesa dell'encoder.
- **Offscreen Render Zero-Copy su `CVPixelBufferPool`:**
  - Allocare i buffer di destinazione tramite `AVAssetWriterInputPixelBufferAdaptor.pixelBufferPool` configurato con `kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA`, dimensioni quadrate `1:1` identiche alle `AVVideoSettings`, `kCVPixelBufferMetalCompatibilityKey: true`, `kCVPixelBufferIOSurfacePropertiesKey: [:]` e `kCVPixelBufferPoolMinimumBufferCountKey >= 6`.
  - Renderizzare il frame filtrato (lente + filtro + particelle) su una `MTLTexture` wrappata sul `CVPixelBuffer` del pool.
- **Regola d'Oro Sync Audio/Video:**
  1. Inizializzare `startSession(atSourceTime:)` usando il **PTS esatto del primo frame video** (`CMSampleBufferGetPresentationTimestamp`), scartando eventuali buffer audio precedenti al primo video frame per prevenire frame neri iniziali.
  2. Non generare mai timestamp sintetici (`frameIndex / 60`): inoltrare sempre il **PTS hardware originale** di `AVCaptureSession`, che sincronizza nativamente clock audio e video.
  3. Chiamare `pixelBufferAdaptor.append(pixelBuffer, withPresentationTime: pts)` **esclusivamente dentro `commandBuffer.addCompletedHandler`** (dopo che la GPU ha terminato la scrittura sull'`IOSurface`), verificando `assetWriterInput.isReadyForMoreMediaData` e scartando il frame in modo pulito in caso di backpressure.
  4. Gestire in modo robusto `AVAudioSession` (`.playAndRecord`, `.defaultToSpeaker`, `.allowBluetooth`), interruzioni di sistema (`AVCaptureSession.wasInterruptedNotification`) e passaggio in background (`scenePhase`) finalizzando il file video senza corruzione.

### 3.4 Foto Live, Foto Durante Registrazione & Importazione Galleria
- **Foto durante Registrazione Video:** Supportare lo scatto istantaneo di un fermo immagine `1:1` con lente/filtro/particelle applicati **anche mentre `AVAssetWriter` sta registrando**, senza interrompere la sessione né perdere frame video.
- **Importazione Foto (`PhotosUI`):** Usare `PhotosPicker` (iOS 16+, out-of-process) caricando via `.loadTransferable(type: Data.self)`. Normalizzare obbligatoriamente `UIImage.imageOrientation` prima di creare la `MTLTexture` (`MTKTextureLoader`), così da prevenire rotazioni errate di foto verticali/EXIF, e far passare l'immagine nello **stesso shader Metal** del live camera.
- **Salvataggio (`PHPhotoLibrary`):** Usare `PHPhotoLibrary.requestAuthorization(for: .addOnly)` (gestendo `.authorized`, `.limited`, `.denied`) e scrivere atomically tramite `PHPhotoLibrary.shared().performChanges`.

---

## 4. Compatibilità Sideloading & Account Apple Gratuito (Personal Team)

Il progetto deve poter essere compilato e installato su iPhone fisico tramite **account Apple gratuito** (Xcode Personal Team, **Sideloadly**, **AltStore**, **SideStore**) senza alcun errore di firma o provisioning:

- **ZERO Entitlement a Pagamento:** È severamente vietato aggiungere capacità o chiavi `.entitlements` riservate all'Apple Developer Program a pagamento, tra cui:
  - Push Notifications (`aps-environment`)
  - iCloud / CloudKit / Key-Value Storage
  - App Groups (`com.apple.security.application-groups`)
  - Associated Domains / Universal Links
  - In-App Purchases, Apple Pay / Wallet, Sign in with Apple, HomeKit, CarPlay, Network Extensions.
- **Signing Pulito:** `CODE_SIGN_STYLE = Automatic`, nessun file `.entitlements` obbligatorio (o file vuoto), Bundle Identifier chiaro e facilmente personalizzabile per evitare collisioni sui 10 App ID settimanali degli account gratuiti.
- **Permessi `Info.plist` Completi:** Dichiarare sempre tutte le chiavi privacy richieste con motivazioni chiare:
  - `NSCameraUsageDescription`
  - `NSMicrophoneUsageDescription`
  - `NSPhotoLibraryAddUsageDescription`
  - `NSPhotoLibraryUsageDescription`

---

## 5. Completezza del Codice & Standard di Qualità

- **Zero codice incompleto:** Vietato consegnare `TODO`, `FIXME`, `fatalError("not implemented")`, funzioni stub, array parziali di lenti/filtri o valori segnaposto. Ogni preset documentato in `docs/SPEC.md` deve essere pienamente implementato nello shader Metal e collegato alla UI.
- **Sicurezza Memoria & Concorrenza:** Usare `[weak self]` nei callback asincroni e negli handler Metal; proteggere lo stato condiviso tra coda camera, coda writer e MainActor (Swift Concurrency / `os_unfair_lock` o serial queues); verificare l'allineamento binario `MemoryLayout` delle struct condivise Swift ↔ Metal.
- **Nessuna regressione compilativa:** Ogni file `.swift`, `.metal`, `.plist` e asset aggiunto in `FishEyeVideoSquare/` deve essere correttamente registrato nel progetto Xcode (`.xcodeproj` e/o `project.yml`).

---

## 6. Convenzioni Linguistiche

- **Italiano:** Documentazione (`docs/*.md`), regole, report di audit, spiegazioni all'utente e commenti nel codice sorgente.
- **Originale dell'App:** Etichette UI, nomi di lenti fisheye, nomi di filtri pellicola, nomi di effetti particellari e stringhe visibili all'utente devono restare fedeli alla lingua e nomenclatura esatta dell'app originale.
