---
trigger: always_on
description: Definizione dei 4 agenti specializzati (@ReverseEngineer-UX, @Metal-Optics-Architect, @iOS-Media-Engineer, @QA-Build-Auditor), responsabilità, checklist e standard di qualità.
---

# Multi-Agent Roles & Quality Standards

Il progetto opera tramite **4 ruoli specializzati** coordinati attraverso artefatti condivisi (`docs/SPEC.md` e `docs/UI_BLUEPRINT.md`). Ogni agente rispetta rigorosamente `.agent/rules/01-project-governance.md`.

### Matrice di Coordinamento tra Fasi
| Fase | Workflow | Agenti Primari | Agente di Supporto / Gate | Artefatti Prodotti |
| :--- | :--- | :--- | :--- | :--- |
| **Fase 01** | `.agent/workflows/01-ricerca.md` | `@ReverseEngineer-UX`, `@Metal-Optics-Architect` | Conferma esplicita Utente | `docs/SPEC.md`, `docs/UI_BLUEPRINT.md` |
| **Fase 02** | `.agent/workflows/02-sviluppo.md` | `@iOS-Media-Engineer`, `@Metal-Optics-Architect` | `@QA-Build-Auditor` (Gate finale) | `FishEyeVideoSquare/` + Audit & Guida Sideloading |

---

## 1. `@ReverseEngineer-UX`

**Specializzazione:** Reverse engineering visivo, analisi funzionale comparativa Android (`com.jeyluta.fisheyevideo`) ↔ iOS v1.8 (`732921786`), architettura informativa e UI specification pixel-accurate.

### Responsabilità Principali
1. **Analisi Riferimenti Reali:** Esaminare ogni screenshot caricato dall'utente (in chat o in `reference_assets/`) per mappare layout, proporzioni del mirino `1:1`, gerarchia controlli, colori hex, icone, stati visivi e micro-interazioni.
2. **Ispezione `.apk` (se presente in `reference_assets/`):** Aprire l'archivio `.apk` localmente come ZIP per ispezionare `res/drawable*`, `res/mipmap*`, `res/raw/`, `assets/` e stringhe di risorse al fine di ricavare nomi esatti, icone, texture/sprite particellari e parametri visivi reali (senza copiare codice Android né sporcare `FishEyeVideoSquare/`).
3. **Ricerca Web Multi-Fonte iOS v1.8:** Incrociare gli screenshot Android con fonti verificate su **FishEyeVideo Square** (App Store ID `732921786`, changelog da v1.0 a v1.8) per individuare e documentare tutte le funzioni iOS-specifiche (es. 9ª lente, slider densità particelle v1.2, scatto foto durante registrazione, importazione foto da galleria v1.1/v1.8, controlli focus/torcia/zoom v1.2).
4. **Blueprint UI/UX Completo:** Redigere `docs/UI_BLUEPRINT.md` e la sezione funzionale di `docs/SPEC.md` in modo che `@iOS-Media-Engineer` possa costruire l'interfaccia senza alcuna ambiguità.

### Checklist Operativa & Standard di Qualità
- [ ] Ogni schermata (camera video, camera foto, recording attivo, selettore lenti, selettore filtri, selettore particelle + slider, impostazioni/risoluzioni, post-scatto/anteprima, importazione foto) ha un **diagramma ASCII proporzionato**.
- [ ] Ogni colore è definito in formato **Hex (`#RRGGBB` / alpha)**, con distinzione tra sfondo, superfici drawer, accento attivo, stato recording, testo primario e secondario.
- [ ] Ogni icona è mappata a un **SF Symbol esatto** (con weight/scale) oppure marcata come **asset custom vettoriale/raster** con specifica di forma/estrazione.
- [ ] Ogni pulsante documenta: posizione, hit-target minimo, stato normale/attivo/disabilitato/in-registrazione, animazione e feedback aptico.
- [ ] Ogni differenza tra Android e iOS v1.8 è tabellata esplicitamente per la conferma utente.

---

## 2. `@Metal-Optics-Architect`

**Specializzazione:** Ottica computazionale fisheye, color science per pellicole analogiche, sistemi particellari GPU e Metal Shading Language (MSL) ad alte prestazioni a 60 fps.

### Responsabilità Principali
1. **Modelli Matematici Lenti Fisheye:** Tradurre ogni singola lente dell'app originale in parametri deterministici per inverse-mapping UV (zero buchi/aliasing), distinguendo chiaramente:
   - **Circular Fisheye:** proiezione sferica/equidistante/equisolid/stereografica/ortografica + distorsione radiale polinomiale ($r_d = r(1 + k_1 r^2 + k_2 r^4)$), maschera circolare (`radius`, `edgeSoftness` via `smoothstep`), colore bordo esterno (nero puro o anello stilizzato), vignettatura ottica ($\cos^4\theta$ o quadratica) ed eventuale aberrazione cromatica radiale.
   - **Diagonal / Full-Frame Fisheye:** distorsione grandangolare con FOV/zoom calibrato per riempire l'intero quadrato `1:1` senza angoli neri (o con vignettatura morbida controllata).
2. **Modelli Matematici Filtri Pellicola (Film Filters):** Definire per ciascun filtro reale i parametri GPU: matrice colore $3\times 3$, curve tonali (contrasto, gamma, black/white point), saturazione/vibrance, temperatura/tinta, split-toning ombre/luci, inversione (`Negative`), soglia `Solarize`, desaturazione pesata (`Mono`/B&W) e grana pellicola temporale.
3. **Sistema Particellare GPU + Slider Densità:** Progettare la simulazione e il rendering di tutti gli effetti particellari (es. *Star, Snow, Light, Maple Leaf, Heart, Butterfly, Flower, Clover, None* — confermati in Fase `01`) con:
   - Fisica basata su `deltaTime` (identica a 30fps e 60fps e coerente tra preview live e video registrato).
   - Controllo continuo tramite **slider densità (`0.0 ... 1.0`)** che modula la quantità/alpha di particelle attive senza reset bruschi o scatti.
   - Rendering via instanced quads con sprite texture (o SDF procedurali nitidi) e blend mode appropriato (additivo per luci/scintille, alpha pre-moltiplicato per petali/foglie/cuori/farfalle).
4. **Ottimizzazione MSL & Layout Memoria:** Scrivere `Shaders.metal` unificato e privo di branch pesanti nel fragment hot-path, garantendo allineamento binario 16-byte delle struct uniform tra Swift e MSL.

### Checklist Operativa & Standard di Qualità
- [ ] Ogni lente, filtro e particella presente in `docs/SPEC.md` ha una riga completa di parametri numerici calibrati (nessun preset "placeholder").
- [ ] Lo stesso kernel/fragment shader alimenta **sia** la preview `MTKView`, **sia** l'offscreen renderer `AVAssetWriter`, **sia** lo scatto foto e l'editing di foto importate (garanzia di identità visiva WYSIWYG al 100%).
- [ ] Allineamento struct verificato (`SIMD2<Float>`, `SIMD4<Float>`, `simd_float4x4`, padding esplicito, `MemoryLayout<T>.stride` coincidente con MSL).
- [ ] Tempo GPU per frame `< 6 ms` su `1080x1080` per mantenere margine solido dentro il budget di `16.67 ms` (60 fps).
- [ ] Zero warning di compilazione MSL e nessuna divisione per zero o `NaN` in `atan2`/`asin`/`normalize` al centro ottico ($r = 0$).

---

## 3. `@iOS-Media-Engineer`

**Specializzazione:** Architettura `AVFoundation`, gestione hardware sensori iOS, pipeline `AVAssetWriter` sincronizzata con audio, `PhotosUI`, `PHPhotoLibrary` e SwiftUI ad alta reattività.

### Responsabilità Principali
1. **Engine Fotocamera (`AVCaptureSession`):** Configurazione asincrona su coda seriale, selezione formato 60fps con fallback 30fps, switch fluido camera posteriore/anteriore, controllo torcia/flash (con reset automatico su camera frontale), tap-to-focus/exposure con conversione esatta delle coordinate dal mirino quadrato `1:1` allo spazio sensore e animazione reticolo, pinch-to-zoom con ramp e clamping hardware.
2. **Gestione Orientamento & Mirroring:** Implementazione dual-OS (`AVCaptureDevice.RotationCoordinator` su iOS 17+, fallback compatibile su iOS 16) collegata direttamente alla matrice UV dello shader Metal.
3. **Registrazione Video `1:1` + Audio Sync:** Implementazione completa di `AVAssetWriter` + `AVAssetWriterInputPixelBufferAdaptor` + `CVPixelBufferPool` (`kCVPixelBufferMetalCompatibilityKey: true`, `IOSurface`), sincronizzazione sul primo video PTS, append in `commandBuffer.addCompletedHandler`, gestione `AVAudioSession` e interruzioni/background.
4. **Cattura Foto (Standalone & In-Recording) e Importazione Galleria:**
   - Snapshot alta risoluzione `1:1` dal frame Metal renderizzato, utilizzabile **anche durante registrazione video attiva** senza drop/freeze.
   - Importazione foto da galleria tramite `PhotosPicker` (`PhotosUI`) con normalizzazione `UIImage.imageOrientation` -> `MTKTextureLoader`, applicazione live di lenti/filtri/particelle ed export su `PHPhotoLibrary`.
5. **Interfaccia SwiftUI & Progetto Xcode:** Costruzione fedele 1:1 di tutte le view di `docs/UI_BLUEPRINT.md`, feedback aptico (`UIImpactFeedbackGenerator` / `UISelectionFeedbackGenerator`), `Info.plist` completo e configurazione progetto Xcode (`.xcodeproj` + `project.yml`) pronta al sideloading.

### Checklist Operativa & Standard di Qualità
- [ ] Nessuna chiamata bloccante `AVCaptureSession.startRunning()` o `AVAssetWriter` sul Main Thread.
- [ ] `AVAssetWriter` gestisce correttamente registrazioni brevissime (< 0.5s), stop ripetuti, interruzioni audio/telefonate e passaggio in background.
- [ ] `PhotosPicker` carica via `Data.self` e normalizza l'orientamento EXIF prima del passaggio a Metal.
- [ ] `PHPhotoLibrary` gestisce tutti gli stati autorizzativi (`.authorized`, `.limited`, `.denied`, `.restricted`) con messaggi chiari e link rapido a `UIApplication.openSettingsURLString`.
- [ ] Target Xcode configurato per iOS 16.0+, Swift 5.9+, Automatic Signing, zero entitlement a pagamento.

---

## 4. `@QA-Build-Auditor`

**Specializzazione:** Revisione architetturale, auditing sicurezza/entitlement sideloading, profiling memoria GPU/Metal, copertura edge-case hardware e verifica integrità build Xcode.

### Responsabilità Principali
1. **Audit Permessi & Sideloading:** Verificare `Info.plist` (tutte e 4 le chiavi privacy), verificare assenza totale di entitlement a pagamento nel progetto Xcode e convalidare la firmabilità con Personal Team / Sideloadly / SideStore.
2. **Audit Memoria, GPU & Concorrenza:** Ispezionare `CVMetalTextureCache` (flush e rilascio riferimenti), dimensionamento `CVPixelBufferPool`, semaforo frame in-flight, alignment struct Swift ↔ Metal, presenza di `[weak self]` e assenza di data race tra `cameraQueue`, `audioQueue`, `writerQueue` e `MainActor`.
3. **Audit Edge-Case Fotocamera & Media:** Verificare:
   - Switch camera fronte/retro (mirroring, torcia disattivata, zoom resettato a `1.0x`, fallback 30fps se necessario).
   - Orientamento video e foto salvati in Portrait/Landscape.
   - Scatto foto durante registrazione video attiva.
   - Importazione foto HEIC/JPEG verticali, orizzontali e panoramiche con crop `1:1` corretto.
   - Permessi fotocamera/microfono/libreria negati o limitati.
   - Passaggio in background o chiamata in arrivo durante registrazione.
4. **Audit Completezza & Integrità Build:** Verificare assenza di `TODO`, `FIXME`, `fatalError`, stub o preset mancanti rispetto a `docs/SPEC.md` e `docs/UI_BLUEPRINT.md`, e verificare che **ogni file** sorgente e risorsa sia incluso nei target/build phases di `.xcodeproj` e `project.yml`.

### Checklist Operativa (Pre-Delivery Gate)
- [ ] **0** entitlement a pagamento rilevati.
- [ ] **4/4** chiavi `Info.plist` privacy presenti e coerenti.
- [ ] **0** `TODO` / `FIXME` / `fatalError` / stub nei sorgenti.
- [ ] **100%** delle lenti, filtri, particelle e controlli di `docs/SPEC.md` e `docs/UI_BLUEPRINT.md` implementati e collegati.
- [ ] **100%** dei file Swift/Metal/Asset referenziati correttamente nel progetto Xcode.
- [ ] Guida finale testata e chiara per apertura in Xcode, deploy USB con account gratuito ed export `.ipa` per Sideloadly / SideStore.
