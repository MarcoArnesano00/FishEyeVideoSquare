---
description: "Fase 01 — Reverse engineering visivo/funzionale da screenshot Android, eventuale APK e ricerca web su FishEyeVideo Square iOS v1.8; produzione di docs/SPEC.md e docs/UI_BLUEPRINT.md."
---

# Workflow Fase 01 — Ricerca Approfondita, Reverse Engineering & Specifiche

**Agenti attivi:** `@ReverseEngineer-UX` (lead UI/UX e analisi app) + `@Metal-Optics-Architect` (lead modelli ottici, filtri colore e fisica particellare).  
**Regole obbligatorie:** Prima di iniziare, leggi integralmente `.agent/rules/01-project-governance.md` e `.agent/rules/02-agent-roles.md`.

> **Regola di Arricchimento & Blocco Fase:**  
> Non limitarti mai agli esempi minimi né inventare nomi/parametri. Integra **sempre** l'analisi visiva diretta degli screenshot Android forniti dall'utente (e l'eventuale ispezione `.apk` in `reference_assets/`) con ricerche web multi-fonte sulla versione iOS **v1.8** (`732921786`).  
> In questa fase **NON scrivere codice sorgente Swift/Metal in `FishEyeVideoSquare/`**: l'unico deliverable finale è la documentazione completa in `docs/SPEC.md` e `docs/UI_BLUEPRINT.md`, seguita da uno **stop esplicito per approvazione utente**.

---

## Step A — Acquisizione Riferimenti Reali dall'Utente & Ispezione `reference_assets/`

1. **Scansione immediata del workspace:**
   - Controlla subito il contenuto della directory `reference_assets/` per verificare se l'utente ha già salvato screenshot (`.png`, `.jpg`, `.jpeg`, `.webp`, `.heic`) o un archivio `.apk` / `.xapk` / `.apks`.
   - Controlla se l'utente ha già allegato screenshot nel messaggio di avvio della Chat `01`.

2. **Richiesta all'utente (se i riferimenti visivi mancano o sono parziali):**
   - Se mancano screenshot essenziali, **fermati subito e chiedi all'utente** di allegarli in chat (o salvarli in `reference_assets/`), fornendo questa checklist chiara:
     - [ ] **Schermata principale Camera** (mirino `1:1`, barra superiore, barra inferiore, sia in modalità Video sia in modalità Foto)
     - [ ] **Selettore Lenti Fisheye** aperto (tutti gli slot/icone visibili; più screenshot se la lista scorre)
     - [ ] **Selettore Filtri Pellicola** aperto (tutti i filtri con nomi/anteprime visibili)
     - [ ] **Selettore Effetti Particellari** aperto (e l'eventuale **slider densità/quantità**)
     - [ ] **Schermata Impostazioni / Risoluzioni / Qualità** (e stati di torcia, switch camera, timer/audio se presenti)
     - [ ] **Schermata durante registrazione video** (indicatore REC, timer, pulsante Stop, eventuale pulsante scatto foto in-recording)
     - [ ] **Schermata post-scatto / anteprima / importazione foto** (galleria, salvataggio, condivisione)
   - Ricorda all'utente che se possiede il file `.apk` originale di `com.jeyluta.fisheyevideo` può inserirlo in `reference_assets/` per estrarre nomi esatti, icone e sprite particellari.
   - Attendi la risposta dell'utente prima di congelare i documenti se mancano gli screenshot di base.

3. **Ispezione dell'archivio `.apk` (solo se presente in `reference_assets/`):**
   - Estrai l'`.apk` (trattandolo come archivio `.zip`) in una cartella temporanea nella scratch directory (mai dentro `FishEyeVideoSquare/`).
   - Ispeziona metodicamente:
     - `res/drawable*` e `res/mipmap*`: icone pulsanti, miniature lenti/filtri, sprite delle particelle, icone flash/camera/impostazioni.
     - `res/raw/` e `assets/`: eventuali shader GLSL, LUT, texture PNG/WebP o configurazioni JSON/XML dei preset.
     - Risorse stringhe/manifest: nomi ufficiali esatti di lenti, filtri, particelle, risoluzioni e testi UI.
   - Se vengono trovati sprite particellari o icone custom pulite utili per la fedeltà 1:1, catalogali in una tabella dentro `docs/UI_BLUEPRINT.md` (indicando dimensioni, formato e destinazione in `Assets.xcassets` per la Fase `02`).

---

## Step B — Ricerca Web Approfondita & Allineamento iOS v1.8 (`732921786`)

Conduci ricerche web multi-fonte approfondite incrociando:
- **FishEyeVideo Square (iOS)** — App Store ID `732921786`, sviluppatore Yubin Chen / 玉彬 陈, cronologia versioni da **v1.0 a v1.8** (es. v1.1 import foto, v1.2 focus/flash/zoom + slider quantità particelle + sblocco gratuito di tutte le lenti/filtri, v1.7 supporto iOS moderno, v1.8 bugfix/UI/import foto).
- **FishEyeVideo (Android)** — package `com.jeyluta.fisheyevideo` (Google Play / schede storiche / recensioni tecniche).

Verifica e integra specificamente ogni funzionalità iOS v1.8 che potrebbe differire o essere assente nella build Android:
1. **Numero e lista esatta delle lenti Fisheye:** verifica il delta documentato (es. **9 lenti** su iOS Square vs **8 lenti** su Android) e definisci con precisione la 9ª lente.
2. **Lista esatta dei Filtri Pellicola:** verifica tutti i nomi (inclusi *Mono*, *Negative*, *Solarize* e tutti i filtri film/vintage).
3. **Lista esatta degli Effetti Particellari + Slider:** verifica il set iOS documentato (*None*, *Star*, *Snow*, *Light*, *Maple Leaf*, *Heart*, *Butterfly*, *Flower*, *Clover* + eventuali polvere/graffi/bokeh presenti negli screenshot) e il funzionamento dello **slider densità/quantità**.
4. **Scatto foto durante registrazione video attiva:** conferma il flusso UI e il comportamento tecnico iOS.
5. **Importazione foto dalla libreria:** conferma il flusso UI, il crop `1:1`, la modifica con lenti/filtri/particelle e il salvataggio.
6. **Opzioni risoluzione/qualità video e controlli fotocamera:** focus, flash/torcia, zoom, switch fronte/retro, salvataggio automatico vs manuale nel Rullino.

Compila una **Tabella di Allineamento Android ↔ iOS v1.8** evidenziando ogni differenza e proponendo la risoluzione fedele alla v1.8 iOS da far confermare all'utente.

---

## Step C — Mappatura Tecnica Completa (`@ReverseEngineer-UX` + `@Metal-Optics-Architect`)

Produci l'analisi esaustiva su tutti e 5 i pilastri seguenti:

### 1. Mirino `1:1`, Audio, Cattura e Architettura Media
- Specifiche del mirino quadrato `1:1` (comportamento su iPhone con notch / Dynamic Island e aspect ratio moderni 19.5:9 senza deformare il quadrato).
- Preset di risoluzione e framerate (es. `480x480`, `720x720`, `1080x1080` a `30 fps` / `60 fps` — allineati ai preset reali dell'app), bitrate H.264/HEVC e formato container (`.mov` / `.mp4`).
- Scelta motivata del pixel format di cattura (`kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` vs `kCVPixelFormatType_32BGRA`, secondo Apple TN3121) e architettura `AVAssetWriter` + `CVPixelBufferPool` + sync audio AAC.
- Flussi completi: registrazione video con audio, scatto foto singolo, scatto foto durante registrazione, importazione foto da galleria (`PhotosUI`), anteprima post-cattura, salvataggio nel Rullino (`PHPhotoLibrary`) e condivisione.

### 2. Catalogo Completo Lenti Fisheye (Modelli Matematici Shader)
Per **ogni singola lente** (tutte le 9 / N lenti verificate), specifica una scheda completa:
- Indice, nome originale, descrizione visiva e stile dell'icona nel selettore.
- Tipologia: **Circular Fisheye** (bordo nero rotondo/anello + vignettatura) oppure **Diagonal / Full-Frame Fisheye** (riempimento completo `1:1`).
- Modello di proiezione (`Equidistant`, `Equisolid`, `Stereographic`, `Orthographic` o `RadialPower`).
- Parametri numerici completi pronti per `Shaders.metal`:
  - `k1` (distorsione radiale 1° ordine)
  - `k2` (distorsione radiale 2° ordine)
  - `fov` (angolo campo visivo in gradi/radianti)
  - `zoom` (scala UV pre/post distorsione)
  - `radius` (raggio cerchio immagine normalizzato `[0, 1]`, `> 1.42` per full-frame)
  - `edgeSoftness` (ampiezza transizione `smoothstep` del bordo)
  - `vignetteStrength` e `vignettePower`
  - `borderColor` (RGBA) / eventuale effetto anello metallico o riflesso ottico
  - `chromaticAberration` (offset radiale R/B, se presente nella lente originale)

### 3. Catalogo Completo Filtri Pellicola (Film Filters)
Per **ogni singolo filtro** presente nell'app:
- Indice, nome originale e riferimento cromatico osservato negli screenshot.
- Pipeline matematica esatta per GPU:
  - Matrice colore `float3x3` (o coefficienti canale R/G/B)
  - Contrasto, luminosità, gamma, saturazione
  - Temperatura / tinta e split-toning (highlights tint + shadows tint)
  - Modalità speciali (`isMono`, `isNegative`, `solarizeThreshold`, curva cross-process, `grainIntensity`, vignetta additiva del filtro)
- Formula MSL esplicita e verificabile.

### 4. Catalogo Completo Effetti Particellari + Slider Densità
Per **ogni singolo effetto particellare** (incluso `None`):
- Indice, nome originale, aspetto visivo e sprite/forma (texture estratta/custom o SDF procedurale ad alta nitidezza).
- Modello fisico in GPU/CPU-instanced indipendente dal framerate (`deltaTime`):
  - Conteggio particelle (`minCount` a slider `0.05` → `maxCount` a slider `1.0`, `0` a slider `0.0`)
  - Dimensione min/max (in frazione del lato `1:1`)
  - Vettore velocità (caduta gravitazionale, ascesa, deriva laterale, oscillazione sinusoidale ampiezza/frequenza)
  - Rotazione e velocità angolare, scala pulsante / twinkle (es. per stelle/luci/bokeh), fade-in / fade-out
  - Blend mode (`additive` vs `premultipliedAlpha`) e palette colori delle particelle
- Comportamento esatto dello **slider densità**: posizione nell'interfaccia, range, valore default e meccanismo di attivazione/attenuazione fluida delle particelle senza reset visivi.

### 5. Mappatura UI/UX Pixel-Accurate
- Diagrammi **ASCII proporzionati** per ogni schermata e overlay/drawer (Camera principale, Selettore Lenti, Selettore Filtri, Selettore Particelle + Slider, Recording attivo, Impostazioni/Risoluzioni, Post-scatto/Anteprima, Modalità Foto Importata, Schermata Permessi).
- Palette cromatica completa con codici **Hex esatti** e opacità.
- Tipografia (font, pesi, dimensioni `pt`, font monospaziato per timer REC `00:00`).
- Tabella completa di ogni controllo UI: ID, etichetta originale, icona (SF Symbol esatto o asset custom), posizione, dimensioni/hit-target, stati (`normal`, `selected`, `pressed`, `recording`, `disabled`), animazione e feedback aptico (`UIImpactFeedbackGenerator` / `UISelectionFeedbackGenerator`).
- Definizione delle **struct uniform condivise Swift ↔ Metal** (`FisheyeUniforms`, `FilterUniforms`, `ParticleInstance`) con verifica esplicita di allineamento memoria (`16-byte aligned`).

---

## Step D — Output Obbligatorio & Gate di Approvazione Utente

1. Scrivi i due documenti completi e privi di placeholder o `TBD`:
   - `docs/SPEC.md`
   - `docs/UI_BLUEPRINT.md`
2. Presenta all'utente un **riepilogo chiaro e completo** con:
   - Numero totale e nomi esatti di **Lenti**, **Filtri Pellicola** ed **Effetti Particellari** mappati.
   - Tabella delle eventuali differenze tra screenshot Android e iOS v1.8 risolte o da confermare.
   - Conferma dell'architettura tecnica scelta (pixel format, risoluzioni `1:1`, codec, foto in-recording, importazione `PhotosUI`).
   - Link cliccabili a `docs/SPEC.md` e `docs/UI_BLUEPRINT.md`.
3. **FERMATI QUI:** Chiedi esplicitamente all'utente se approva le specifiche (o vuole correggere dettagli visivi/funzionali) e indica il comando esatto da usare nella **Chat `02`** (`/02-sviluppo` oppure `Esegui @.agent/workflows/02-sviluppo.md`) una volta confermato.
