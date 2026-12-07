# UI/UX Blueprint Pixel-Accurate — FishEyeVideo Square (iOS Native Replica)

**Versione Documento:** 1.0 (Fase `01` — Gate di Approvazione Pre-Sviluppo)  
**Fonte Primaria Visiva:** 25 screenshot reali Android (`reference_assets/android_screen/01..24`) + funzionalità iOS v1.8 verificate (`id732921786`).  
**Principio Vincolante:** Fedeltà 1:1 alla struttura, cromia, icone e micro-interazioni dell'app originale. Nessun redesign moderno arbitrario (vietati Liquid Glass, TabView, blur invasivi o riarrangiamenti dei controlli). Rimossi esclusivamente banner pubblicitari AdMob e pulsante/popup `Upgrade to pro version` (`05_upgrade_pro_popup_to_remove.jpeg`).

---

## 1. Palette Cromatica Esatta (Estratta Pixel-per-Pixel dagli Screenshot)

| Token Swift | Hex / RGBA | Riferimento Screenshot | Utilizzo Esatto |
| :--- | :--- | :--- | :--- |
| `canvasBlack` | `#000000` | `01`, `02`, `03`, `20`, `24` | Sfondo assoluto camera, barre top/bottom, sfondo viewer e griglia galleria |
| `accentCyan` | `#00FEFC` | `06` (bordo lente attiva) | Bordo selezione `3 pt` su miniatura lente/particella attiva, reticolo focus, accento slider densità |
| `dialogHeaderCyan` | `#35B5E5` | `09`, `21` (titoli `Settings`, `Path`) | Titolo testuale modali classiche (`Settings`, `Path`) |
| `dialogDividerCyan` | `#37B5DE` | `09`, `21` (riga sotto header) | Linea divisoria `2 pt` sotto il titolo nelle modali classiche |
| `shutterWhite` | `#FFFFFF` | `01`, `02`, `03` | Cerchio shutter Photo, anello esterno shutter Video/Stop, bordo quadrato galleria, testo `Photo`/`Video` attivo, icone attive |
| `shutterVideoRed` | `#FF0300` | `02` (shutter Video) | Cerchio interno pulsante registrazione in modalità `Video` |
| `stopSquareRed` | `#FE0000` | `03` (pulsante Stop) | Quadrato arrotondato interno (`cornerRadius: 5 pt`) durante registrazione attiva |
| `recIndicatorRed` | `#C40001` | `03` (pallino `●` REC) | Indicatore circolare pulsante `●` accanto al timer `00:00:06` |
| `modeInactiveGray` | `#5A5A5A` | `01`, `02` (etichetta inattiva) | Testo `Photo` o `Video` quando non selezionato |
| `galleryEmptyFill` | `#7F7F7F` | `01`, `02` (quadrato basso sx) | Riempimento quadrato galleria quando non ci sono ancora scatti salvati |
| `fishIconGray` | `#AFAFAF` | `01`, `02`, `03` (icona pesce) | Silhouette icona pesce (stato normale); schiarisce a `#FFFFFF` al tocco o se drawer aperto |
| `topBarIconLight` | `#E0E0E0` | `01`, `07`, `08` (flash, cam, gear) | Icone barra superiore (Flash, Switch Camera, Ingranaggio Settings) |
| `floatingIconWhite` | `rgba(255,255,255,0.85)` | `01`, `04` (tasto `↓` import) | Icone fluttuanti laterali sul mirino (`↓` sinistra, `✦` destra) |
| `carouselTrackBg` | `#444344` | `06`, `07` (barra carosello) | Sfondo grigio scuro del carosello inferiore lenti e del drawer particelle |
| `carouselCloseGray` | `#9E9E9E` | `06`, `07` (icona `X` chiusura) | Icona `X` sopra l'angolo destro del carosello lenti / drawer particelle |
| `dialogSurface` | `#F5F5F5` | `09`, `10`, `21`, `23` | Sfondo bianco-grigio delle modali classiche (`Settings`, `Path`, `Delete`) e dei dropdown |
| `dialogSeparator` | `#EBEBEB` | `09`, `10`, `23` | Linee divisorie `1 pt` tra righe dropdown e pulsanti `Cancel` / `Yes` / `OK` |
| `dialogSpinnerArrow` | `#787878` | `09` (triangolo angolo basso dx) | Triangolino indicatore dropdown in stile classico nell'angolo inferiore destro dei campi selettore |
| `dialogTextPrimary` | `#111111` | `09`, `10`, `21`, `23` | Testo nero primario dentro `Settings`, liste dropdown, `Path`, `Are you sure to delete?` |
| `modalScrim` | `rgba(0,0,0,0.58)` | `09`, `21`, `23` | Oscuramento sfondo dietro le finestre modali |
| `durationBadgeBg` | `rgba(0,0,0,0.55)` | `24` (`0:00:22` su griglia) | Sfondo rettangolare scuro dietro la durata video nelle celle della griglia galleria |

---

## 2. Tipografia, Layout Responsive `1:1` & Feedback Aptico

### 2.1 Scala Tipografica
| Elemento | Font / Stile | Dimensione | Colore | Allineamento |
| :--- | :--- | :---: | :--- | :--- |
| Selettore `Photo` / `Video` (attivo) | `.system(size: 16, weight: .semibold)` | `16 pt` | `#FFFFFF` | Centrato sopra shutter |
| Selettore `Photo` / `Video` (inattivo) | `.system(size: 16, weight: .medium)` | `16 pt` | `#5A5A5A` | Centrato sopra shutter |
| Timer Registrazione `00:00:06` | `.system(size: 20, weight: .regular).monospacedDigit()` | `20 pt` | `#FFFFFF` | Centrato top bar |
| Titolo Modale (`Settings`, `Path`) | `.system(size: 21, weight: .regular)` | `21 pt` | `#35B5E5` | Sinistra (`paddingLeading: 18 pt`) |
| Voce Dropdown & Dialog Body | `.system(size: 17, weight: .regular)` | `17 pt` | `#111111` | Sinistra |
| Pulsante Modale (`OK`, `Cancel`, `Yes`) | `.system(size: 16, weight: .regular)` | `16 pt` | `#111111` | Centrato |
| Pulsante `SELECT` / `DONE` (Griglia) | `.system(size: 15, weight: .semibold)` | `15 pt` | `#FFFFFF` | Destra top bar |
| Badge Durata Griglia (`0:00:22`) | `.system(size: 13, weight: .medium).monospacedDigit()` | `13 pt` | `#FFFFFF` | Basso-centro cella |
| Pillola Zoom Transitoria (`2.4x`) | `.system(size: 13, weight: .semibold).monospacedDigit()` | `13 pt` | `#FFFFFF` | Alto-centro mirino |
| Etichetta Particella (Drawer) | `.system(size: 11, weight: .medium)` | `11 pt` | `#FFFFFF` / `#00FEFC` | Basso-centro tile |

### 2.2 Geometria Responsive del Mirino `1:1` (iPhone SE → iPhone 16 Pro Max)
Su tutti i dispositivi iPhone (da `375×667 pt` a `440×956 pt`) la vista principale blocca l'orientamento layout in **Portrait** (con rotazione dinamica delle sole icone in base all'accelerometro, esattamente come nell'app originale `01` vs `03`/`07`!) e garantisce un mirino quadrato perfetto:
- **Sfondo Root:** `#000000` full-screen (`.ignoresSafeArea()`), Status Bar nascosta o stile `.lightContent` pulito.
- **Top Control Bar:** altezza fissa `56 pt` posizionata subito sotto `safeAreaInsets.top` (rispetta Notch e Dynamic Island senza sovrapposizioni).
- **Viewfinder `1:1` (`MetalPreviewView`):**
  - Larghezza `S = min(screenWidth, availableHeight)` (su tutti gli iPhone moderni 19.5:9 equivale esattamente a `S = screenWidth`, es. `393 × 393 pt` su iPhone 15/16).
  - Posizionato verticalmente centrato nello spazio tra Top Bar e Bottom Bar (`Spacer()` sopra e sotto in `#000000` puro).
  - Aspetto rigorosamente `1.0` (`.aspectRatio(1, contentMode: .fit)`).
- **Bottom Control Bar:** altezza `128 pt` sopra `safeAreaInsets.bottom` (nessun banner pubblicitario, spazio pulito sopra la Home Indicator bar). Quando si apre il Carosello Lenti (`LensCarouselView`) o il Drawer Particelle (`ParticleDrawerView`), sostituisce/sovrappone la zona inferiore (shutter/galleria/pesce) mantenendo visibile la barra superiore, il mirino `1:1` e l'etichetta `Photo | Video` esattamente come in `06`–`07`!

### 2.3 Feedback Aptico (`UIKit`)
| Azione | Generatore | Intensità / Tipo |
| :--- | :--- | :--- |
| Scatto Foto (Standalone / In-Recording) | `UIImpactFeedbackGenerator` | `.medium` |
| Avvio / Arresto Registrazione Video | `UIImpactFeedbackGenerator` | `.heavy` |
| Cambio modalità `Photo` ↔ `Video` | `UISelectionFeedbackGenerator` | `.selectionChanged()` |
| Selezione Lente / Filtro / Particella | `UISelectionFeedbackGenerator` | `.selectionChanged()` |
| Cambio Flash (`Auto` / `Off` / `On`) o Switch Camera | `UIImpactFeedbackGenerator` | `.light` |
| Conferma Eliminazione Media | `UINotificationFeedbackGenerator` | `.warning` |
| Salvataggio Foto Importata completato | `UINotificationFeedbackGenerator` | `.success` |

---

## 3. Diagrammi ASCII Proporzionati di Tutte le Schermate

### 3.1 Schermata Principale Camera — Modalità `Photo` (Ref: `01_camera_photo_mode.jpeg`)
```text
┌─────────────────────────────────────────┐  <- Safe Area Top (#000000)
│  [⚡A]            [🔄📷]           [⚙]  │  <- Top Bar (56 pt)
│                                         │
│                                         │  <- Spazio nero superiore (#000000)
├─────────────────────────────────────────┤
│               . - ~ ~ - .               │
│           , '             ' ,           │
│         ,                     ,         │
│        ,                       ,        │
│       ,                         ,       │
│  [↓]  ,     MIRINO 1:1 LIVE     ,  [✦]  │  <- Viewfinder 1:1 (W x W pt)
│       ,     (Metal 60 fps)      ,       │     [↓] sx: Import Photo (04)
│        ,                       ,        │     [✦] dx: Particles (iOS v1.8)
│         ,                     ,         │     (Rimossa icona Pro/Upgrade 05)
│           ,                 ,           │
│             ' - , _ _ , - '             │
├─────────────────────────────────────────┤
│                                         │  <- Spazio nero inferiore (#000000)
│              Photo   Video              │  <- Photo (#FFFFFF) | Video (#5A5A5A)
│                                         │
│   ┌─────┐        ((●))         <><      │  <- Bottom Bar:
│   │thumb│       (White)       (Fish)    │     sx: Galleria 44x44pt (#7F7F7F/thumb)
│   └─────┘                               │     cx: Shutter Foto 68pt (anello+cerchio)
│                                         │     dx: Icona Pesce 44pt (#AFAFAF)
└─────────────────────────────────────────┘  <- Safe Area Bottom (NO Banner Ads)
```

### 3.2 Schermata Principale Camera — Modalità `Video` (Ref: `02_camera_video_mode.jpeg`)
```text
┌─────────────────────────────────────────┐
│  [⚡A]            [🔄📷]           [⚙]  │  <- Flash diventa controllo Torcia
│                                         │
├─────────────────────────────────────────┤
│               . - ~ ~ - .               │
│           , '             ' ,           │
│  [↓]  ,     MIRINO 1:1 LIVE     ,  [✦]  │  <- Tap: Focus reticle #00FEFC
│           ,                 ,           │     Pinch: Zoom 1.0x..8.0x
│             ' - , _ _ , - '             │
├─────────────────────────────────────────┤
│                                         │
│              Photo   Video              │  <- Photo (#5A5A5A) | Video (#FFFFFF)
│                                         │
│   ┌─────┐        ((🔴))        <><      │  <- Shutter Video: anello bianco 68pt
│   │thumb│      (#FF0300)      (Fish)    │     + cerchio rosso vivo #FF0300 (52pt)
│   └─────┘                               │
└─────────────────────────────────────────┘
```

### 3.3 Stato Registrazione Video Attiva + Foto In-Recording (Ref: `03` + iOS v1.8)
```text
┌─────────────────────────────────────────┐
│             ● 00:00:06             [⚙]  │  <- Pallino #C40001 pulsante + Timer
│                                         │     Flash e Switch Cam nascosti; ⚙ visibile
├─────────────────────────────────────────┤
│               . - ~ ~ - .               │
│           , '             ' ,           │
│       ,     MIRINO 1:1 LIVE     ,  [✦]  │  <- [↓] nascosto; [✦] opzionale live
│           ,   (Recording 60f) ,         │     Breve flash bianco 120ms allo scatto
│             ' - , _ _ , - '             │
├─────────────────────────────────────────┤
│                                         │  <- Etichetta Photo | Video nascosta
│                                         │
│    (📷)          ((■))         <><      │  <- sx: Scatto Foto in-recording (44pt,
│   Photo         (#FE0000)     (Fish)    │         cerchio bianco + camera / shutter)
│   Snap           Stop          Live     │     cx: Stop 68pt (anello + ■ rosso 24pt)
│                                         │     dx: Pesce attivo (cambio lente live!)
└─────────────────────────────────────────┘
```

### 3.4 Menu Flash / Torcia Espanso Inline (Ref: `08_flash_mode_selector_and_lenses_4to8.jpeg`)
```text
┌─────────────────────────────────────────┐
│  [⚡A]  │ [⚡A]  [⚡×]  [⚡] │     [⚙]  │  <- Tap su Flash espande inline le 3 opzioni:
│  (Att)    Auto   Off    On              │     Auto, Off, On (Switch Cam sfuma/sposta
├─────────────────────────────────────────┤     pulitamente durante l'espansione).
│            MIRINO 1:1 LIVE              │     Su camera frontale il tasto Flash è
│                                         │     nascosto automaticamente.
└─────────────────────────────────────────┘
```

### 3.5 Carosello Selettore 9 Lenti Fisheye Aperto (Ref: `06`–`07` + Lente 9)
```text
┌─────────────────────────────────────────┐
│  [⚡A]            [🔄📷]           [⚙]  │
├─────────────────────────────────────────┤
│            MIRINO 1:1 LIVE              │
│      (Aggiornamento istantaneo GPU)     │
├─────────────────────────────────────────┤
│              Photo   Video          [✕] │  <- Tasto [✕] chiusura (#9E9E9E) a destra
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│  <- Track #444344 (altezza 88 pt)
│▓┏━━━━┓ ┌────┐ ┌────┐ ┌────┐ ┌────┐ ... ▓│  <- Scroll orizzontale fluido (9 tile):
│▓┃ L1 ┃ │ L2 │ │ L3 │ │ L4 │ │ L5 │ L6..9│     Tile attiva: bordo #00FEFC (3 pt)
│▓┗━━━━┛ └────┘ └────┘ └────┘ └────┘ ... ▓│     Tile 74x74 pt, spacing 6 pt
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│     (L1..L8 esatte Android + L9 Diagonal)
└─────────────────────────────────────────┘
```

### 3.6 Drawer Effetti Particellari + Slider Densità (iOS v1.8)
```text
┌─────────────────────────────────────────┐
│  [⚡A]            [🔄📷]           [⚙]  │
├─────────────────────────────────────────┤
│            MIRINO 1:1 LIVE              │
│     (Particelle animate a 60 fps)       │
├─────────────────────────────────────────┤
│  Density  ─────●───────────  50%    [✕] │  <- Visibile quando Particle != None;
│                                         │     Slider continuo 0%..100%, track #00FEFC
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│  <- Track #444344 (altezza 88 pt)
│▓┌────┐┏━━━━┓┌────┐┌────┐┌────┐ ...     ▓│  <- 9 tile quadrate 72x72 pt:
│▓│ ⊘  │┃ ★  ┃│ ❄  ││ ✦  ││ 🍁 │ ♥ 🦋 🌸 🍀│     None | Star | Snow | Light |
│▓│None│┃Star┃│Snow││Lght││Mapl│ ...     ▓│     Maple Leaf | Heart | Butterfly |
│▓└────┘┗━━━━┛└────┘└────┘└────┘ ...     ▓│     Flower | Clover (attiva: bordo #00FEFC)
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│
└─────────────────────────────────────────┘
```

### 3.7 Modale `Settings` & Dropdown Risoluzione / Filtri Colore (Ref: `09`–`19`)
```text
┌─────────────────────────────────────────┐
│       (Sfondo Camera oscurato 58%)      │
│                                         │
│   ┌─────────────────────────────────┐   │  <- Card #F5F5F5, cornerRadius 3 pt
│   │ Settings                        │   │  <- Testo #35B5E5 (21 pt)
│   ├═════════════════════════════════┤   │  <- Linea divisoria #37B5DE (2 pt)
│   │ 1080 x 1080 (60 fps)          ◢ │   │  <- Dropdown 1: Risoluzione Photo o Video
│   ├─────────────────────────────────┤   │     (Dipende dal modo attivo Photo/Video!)
│   │ none                          ◢ │   │  <- Dropdown 2: Filtro Colore (9 voci)
│   ├─────────────────────────────────┤   │
│   │               OK                │   │  <- Chiude dialog confermando le scelte
│   └─────────────────────────────────┘   │
│                                         │
└─────────────────────────────────────────┘

Dropdown 2 Espanso (esattamente 9 voci — Ref: `10`–`11`):
┌─────────────────────────────────┐
│ none                            │
├─────────────────────────────────┤
│ mono                            │
├─────────────────────────────────┤
│ negative                        │
├─────────────────────────────────┤
│ solarize                        │
├─────────────────────────────────┤
│ sepia                           │
├─────────────────────────────────┤
│ posterize                       │
├─────────────────────────────────┤
│ aqua                            │
├─────────────────────────────────┤
│ blackboard                      │
├─────────────────────────────────┤
│ whiteboard                      │
└─────────────────────────────────┘
```

### 3.8 Modalità Importazione & Editing Foto Live (`PhotosPicker` — Ref: `04` + iOS v1.8)
```text
┌─────────────────────────────────────────┐
│  [Cancel]      Import Photo        [⚙]  │  <- [Cancel] torna a Live Camera;
│                                         │     [⚙] permette cambio Filtro colore
├─────────────────────────────────────────┤
│               . - ~ ~ - .               │
│           , '             ' ,           │
│       ,   FOTO IMPORTATA 1:1    ,  [✦]  │  <- Normalizzata EXIF, stesso shader Metal!
│           ,  (Live Lenti/FX)  ,         │     [✦] apre Drawer Particelle + Slider
│             ' - , _ _ , - '             │
├─────────────────────────────────────────┤
│                                         │
│   [New]         [ SAVE ]       <><      │  <- sx: Scegli altra foto (PhotosPicker)
│  (Picker)      (#00FEFC)      (Fish)    │     cx: Salva 1:1 in PHPhotoLibrary
│                                         │     dx: Pesce apre Carosello 9 Lenti
└─────────────────────────────────────────┘
```

### 3.9 Galleria Interna — Viewer Media, `Path`, Share, Delete (Ref: `20`–`23`)
```text
┌─────────────────────────────────────────┐
│ [< [AppIcon]]      [⊞]  [ⓘ]  [⇪]  [🗑] │  <- Top Bar #000000 (56 pt):
│                                         │     sx: < + AppIcon 28x28pt (torna Camera)
├─────────────────────────────────────────┤     dx: Grid 2x2 | Info (i) | Share | Trash
│                                         │
│               . - ~ ~ - .               │
│           , '             ' ,           │
│       ,   MEDIA CATTURATO 1:1   ,       │  <- Pager orizzontale swipeable
│           , (Foto / AVPlayer) ,         │     Foto: pinch-to-zoom
│             ' - , _ _ , - '             │     Video: play/pause + barra scrub
│                                         │
├─────────────────────────────────────────┤
│                                         │  <- Sfondo nero pulito (NO Banner Ads)
└─────────────────────────────────────────┘

Modale Info `Path` (Ref: `21`):           Modale Conferma Delete (Ref: `23`):
┌─────────────────────────────────┐       ┌─────────────────────────────────┐
│ Path                            │       │ Are you sure to delete?         │
├═════════════════════════════════┤       │                                 │
│ Fisheye_20261201_151831.jpg     │       ├────────────────┬────────────────┤
│ 1080 × 1080 • Photo • 412 KB    │       │     Cancel     │      Yes       │
├─────────────────────────────────┤       └────────────────┴────────────────┘
│               OK                │
└─────────────────────────────────┘
```

### 3.10 Galleria Interna — Griglia 3 Colonne & Multi-Selezione (Ref: `24`)
```text
┌─────────────────────────────────────────┐
│ [< [AppIcon]]                    SELECT │  <- In modalità SELECT: "CANCEL" a sx,
├─────────────────────────────────────────┤     "[⇪] [🗑]" (Share/Delete batch) a dx
│┌────────────┐┌────────────┐┌───────────┐│
││            ││            ││           ││  <- Griglia 3 colonne (LazyVGrid),
││   Foto 1   ││  Video 1   ││  Foto 2   ││     celle quadrate 1:1, spacing 2 pt
││            ││  0:00:22   ││           ││     Badge durata in basso su video
│└────────────┘└────────────┘└───────────┘│
│┌────────────┐┌────────────┐┌───────────┐│
││            ││            ││           ││  <- In modalità SELECT: checkmark
││  Video 2   ││   Foto 3   ││  Foto 4   ││     ciano #00FEFC nell'angolo alto dx
││  0:00:08   ││            ││           ││     di ogni cella selezionata
│└────────────┘└────────────┘└───────────┘│
└─────────────────────────────────────────┘
```

### 3.11 Schermata Permessi Negati / Limitati (`PermissionPromptView`)
```text
┌─────────────────────────────────────────┐
│                                         │
│                   📷                    │  <- Icona #00FEFC (52 pt)
│                                         │
│         Camera Access Required          │  <- Titolo #FFFFFF (20 pt bold)
│                                         │
│   FishEyeVideo Square needs access to   │  <- Messaggio #AFAFAF (15 pt)
│   your camera to preview and record     │
│   real-time 1:1 fisheye media.          │
│                                         │
│          ┌───────────────────┐          │
│          │   Open Settings   │          │  <- Pulsante #00FEFC, testo #000000
│          └───────────────────┘          │     Apre UIApplication.openSettingsURLString
│                                         │
└─────────────────────────────────────────┘
```

---

## 4. Tabella Completa Controlli UI (Hit-Target, Stati, Icone, Animazioni)

| ID Controllo | Etichetta UI | Icona (SF Symbol / Custom) | Posizione | Dimensione Visiva / Hit-Target | Stati & Comportamento | Animazione / Haptic |
| :--- | :--- | :--- | :--- | :---: | :--- | :--- |
| `btn_flash` | *(nessuna)* | **Custom Vector** (`FlashAutoIcon`, `FlashOffIcon`, `FlashOnIcon`) | Top-Left | `26×26 pt` / `48×48 pt` | `normal`: icona stato corrente; `expanded`: mostra inline `Auto \| Off \| On`; `hidden` su camera frontale | `.spring(duration: 0.22)` / `.light` |
| `btn_switch_camera` | *(nessuna)* | **Custom Vector** (`SwitchCameraIcon` — camera con doppia freccia circolare sotto, ref `07`) | Top-Center | `32×26 pt` / `48×48 pt` | `normal` visibile; `hidden` durante registrazione o quando menu flash espanso | Rotazione icona `180°` + crossfade mirino / `.light` |
| `btn_settings` | *(nessuna)* | `gearshape.fill` (o 8-tooth hollow gear custom, ref `01`) | Top-Right | `28×28 pt` / `48×48 pt` | Sempre visibile (anche durante REC come in `03`, dove disabilita solo cambio risoluzione ma permette anteprima/filtro o segnala lock risoluzione) | Fade modale `0.18 s` / `.light` |
| `lbl_rec_timer` | `● 00:00:00` | Cerchio `#C40001` `10 pt` + testo monospaced | Top-Center (REC) | `140×28 pt` | Visibile solo in registrazione attiva; pallino `●` pulsa `opacity 1.0 ↔ 0.25` ogni `0.6 s` | `.easeInOut(duration: 0.6).repeatForever` |
| `btn_import_photo` | *(nessuna)* | `arrow.down.to.line` (ref `01`, `04`) | Bordo sx centro mirino | `26×26 pt` / `48×48 pt` | Apre `PhotosPicker` (`PhotosUI`); `hidden` durante registrazione attiva | Scale `0.90` on press / `.light` |
| `btn_particles` | *(nessuna)* | `sparkles` (iOS v1.8) | Bordo dx centro mirino | `26×26 pt` / `48×48 pt` | Bianco `rgba(255,255,255,0.85)` se `None`; `#00FEFC` se effetto attivo != `None`. Apre `ParticleDrawerView` | `.spring(duration: 0.25)` / `.light` |
| `seg_mode` | `Photo` \| `Video` | Testo puro (ref `01`–`02`) | Sopra shutter | `130×30 pt` / `140×44 pt` | Attivo `#FFFFFF` bold, inattivo `#5A5A5A`; `hidden` durante registrazione | Crossfade colore `0.15 s` / `.selectionChanged()` |
| `btn_gallery` | *(nessuna)* | Quadrato `#7F7F7F` (vuoto) o miniatura ultimo media, bordo `#FFFFFF` `2 pt` | Bottom-Left | `46×46 pt` / `52×52 pt` | Apre `GalleryViewerView`; sostituito da `btn_inrec_photo` durante registrazione | Scale `0.94` on press / `.light` |
| `btn_inrec_photo` | *(nessuna)* | Cerchio bianco `44 pt` con icona `camera.fill` nera | Bottom-Left (REC) | `44×44 pt` / `52×52 pt` | Visibile solo in registrazione video attiva; scatta foto `1:1` istantanea | Flash mirino `0.12 s` + scale `0.88` / `.medium` |
| `btn_shutter` | *(nessuna)* | Photo: anello bianco `68 pt` + disco bianco `54 pt`; Video: disco `#FF0300`; REC: quadrato `#FE0000` `24×24 pt` (`r=5`) | Bottom-Center | `68×68 pt` / `76×76 pt` | Disabilitato momentaneamente (`0.3 s`) durante finalize video per evitare doppi tap | Morph fluido cerchio ↔ quadrato `0.20 s` / `.medium` (photo) o `.heavy` (video) |
| `btn_lenses` | *(nessuna)* | **Custom Vector** (`FishLensIcon` — silhouette pesce angelo `#AFAFAF`, ref `03`) | Bottom-Right | `44×38 pt` / `52×52 pt` | Apre `LensCarouselView`; resta attivo anche durante registrazione video (`03`)! | Slide-up carosello `0.22 s` / `.light` |
| `btn_drawer_close` | *(nessuna)* | `xmark` (`#9E9E9E`, `22 pt`, weight `.light`) | Sopra angolo dx carosello/drawer | `24×24 pt` / `44×44 pt` | Chiude carosello lenti o drawer particelle ripristinando bottom bar | Slide-down `0.20 s` / `.light` |
| `tile_lens_1..9` | *(nessuna)* | Miniatura quadrata `74×74 pt` generata da Metal | Carosello orizzontale | `74×74 pt` / `78×78 pt` | Attiva: bordo `#00FEFC` `3 pt`; inattiva: nessun bordo su sfondo `#444344` | Cambio istantaneo shader / `.selectionChanged()` |
| `tile_particle_0..8` | `None`..`Clover` | Icona vettoriale/preview particella + etichetta `11 pt` | Drawer particelle | `72×72 pt` / `74×74 pt` | Attiva: bordo `#00FEFC` `3 pt`; inattiva: bordo `rgba(255,255,255,0.15)` | Attivazione fluida particelle / `.selectionChanged()` |
| `slider_density` | `Density` + `%` | `Slider(value: 0...1)` tint `#00FEFC` | Sopra tile particelle | Larghezza `W - 72 pt` / `44 pt` | Visibile solo se particella attiva != `None`; default `0.50` (`50%`) | Modulazione `smoothstep` senza reset |
| `viewfinder_tap` | *(gesture)* | `FocusReticleView` quadrato `#00FEFC` `64×64 pt` | Dentro mirino `1:1` | Area intera `W × W` | Tap imposta AF/AE su sensore; Pinch regola zoom `1.0x..8.0x` | Reticolo scale `1.3→1.0` + fade out dopo `1.0 s` |
| `gal_back` | `< [AppIcon]` | `chevron.left` + AppIcon `28×28 pt` | Gallery Top-Left | `48×32 pt` / `56×48 pt` | Chiude Viewer tornando a Camera (o da Griglia torna a Viewer) | Dismiss / `.light` |
| `gal_grid` | *(nessuna)* | `square.grid.2x2.fill` (`#FFFFFF`) | Gallery Top-Right #1 | `24×24 pt` / `44×44 pt` | Apre `GalleryGridView` (3 colonne) | Push/Fade / `.light` |
| `gal_info` | *(nessuna)* | `info.circle` (`#FFFFFF`) | Gallery Top-Right #2 | `24×24 pt` / `44×44 pt` | Apre modale classica `Path` (`21`) | Fade `0.16 s` / `.light` |
| `gal_share` | *(nessuna)* | `square.and.arrow.up` (`#FFFFFF`) | Gallery Top-Right #3 | `24×24 pt` / `44×44 pt` | Apre `UIActivityViewController` nativo iOS (`22`) | Sheet sistema / `.light` |
| `gal_delete` | *(nessuna)* | `trash.fill` (`#FFFFFF`) | Gallery Top-Right #4 | `24×24 pt` / `44×44 pt` | Apre modale `Are you sure to delete?` (`23`) | Fade `0.16 s` / `.warning` su `Yes` |
| `gal_select` | `SELECT` / `CANCEL` | Testo `#FFFFFF` semibold `15 pt` | Grid Top-Right | `72×30 pt` / `80×44 pt` | Attiva selezione multipla celle per Share/Delete di gruppo | `.easeInOut(duration: 0.15)` / `.selectionChanged()` |

---

## 5. Catalogo Asset Custom & Icone (`Assets.xcassets` per Fase `02`)

Nessun file binario Android viene copiato direttamente: ogni icona custom dell'app originale viene ricreata come **vettore SwiftUI `Shape` nativo ad alta risoluzione** (o asset PDF/PNG pulito in `Assets.xcassets`) per resa impeccabile su display Retina `@2x`/`@3x`:

| Nome Asset / Shape | Tipo | Riferimento Visivo | Specifiche Grafiche | Destinazione Fase `02` |
| :--- | :--- | :--- | :--- | :--- |
| `AppIcon` | PNG `1024×1024` (single-size iOS 16+) | `20`, `24` (top-left) | Oblò / timone nautico circolare nero a 8 razze che incornicia una miniatura fisheye circolare (cielo blu, nuvole, spiaggia e noce di cocco) su sfondo bianco pulito | `Assets.xcassets/AppIcon.appiconset/` |
| `LensThumbReference` | PNG `256×256` (o generata proceduralmente) | `06`, `07` | Immagine quadrata di riferimento ad alto contrasto (spiaggia tropicale + cielo azzurro + cocco con germoglio) passata nello shader Metal per generare al volo le 9 miniature esatte del carosello lenti | `Assets.xcassets/LensThumbReference.imageset/` |
| `FishLensIconShape` | SwiftUI `Shape` vettoriale | `01`, `03` (bottom-right) | Silhouette pesce angelo rivolto a sinistra con pinna dorsale/ventrale curva, coda intagliata, barbiglio frontale e occhio circolare forato (`even-odd fill`, colore `#AFAFAF`) | `Views/Components/CustomIcons.swift` |
| `FlashAutoShape` / `FlashOffShape` / `FlashOnShape` | SwiftUI `Shape` vettoriali | `08` (top-left) | Saetta affilata + badge circolare `A` (Auto), saetta + `×` bold a sinistra (Off), saetta piena (On) | `Views/Components/CustomIcons.swift` |
| `SwitchCameraShape` | SwiftUI `Shape` vettoriale | `07` (top-center) | Corpo macchina fotografica compatto con obiettivo centrale e arco freccia circolare inferiore | `Views/Components/CustomIcons.swift` |
| `ClassicSpinnerTriangle` | SwiftUI `Shape` vettoriale | `09` (dropdown) | Triangolo rettangolo `10×10 pt` riempito `#787878` nell'angolo inferiore destro dei campi selettore in `Settings` | `Views/Components/CustomIcons.swift` |

---

## 6. Mappa Flussi di Navigazione & Transizioni

```text
[Avvio App]
   ├─ Permesso Camera negato ──────────────────────────► [PermissionPromptView] ──► (Open Settings)
   └─ Permesso Camera concesso ────────────────────────► [CameraScreenView (Live 1:1 Metal 60fps)]
        ├─ Tap [⚡] ───────────────────────────────────► Espansione Inline Flash (Auto | Off | On)
        ├─ Tap [🔄📷] ─────────────────────────────────► Flip Camera (Reset zoom 1.0x, hide flash front)
        ├─ Tap [⚙] ────────────────────────────────────► Overlay [SettingsModalView] (Risoluzione + 9 Filtri)
        ├─ Tap [<><] (Fish) ───────────────────────────► Drawer [LensCarouselView] (9 Lenti + [✕])
        ├─ Tap [✦] (Particles) ────────────────────────► Drawer [ParticleDrawerView] (9 Stati + Slider + [✕])
        ├─ Tap [↓] (Import) ───────────────────────────► [PhotosPicker] ──► [ImportedPhotoEditorView]
        │                                                   └─ Live Lenti/Filtri/Particelle ──► Save in Photos
        ├─ Tap Shutter (Photo) ────────────────────────► Cattura 1:1 Metal ──► Save Photos + Aggiorna Thumb
        ├─ Tap Shutter (Video) ────────────────────────► Stato REC (● 00:00:xx)
        │    ├─ Tap [📷] basso-sx ─────────────────────► Scatto Foto In-Recording (0 drop frame!)
        │    ├─ Tap [<><] basso-dx ────────────────────► Cambio Lente Live durante REC
        │    └─ Tap [■] Stop ──────────────────────────► Finalize MP4 + Save Photos + Aggiorna Thumb
        └─ Tap [Thumb] basso-sx ───────────────────────► [GalleryViewerView]
             ├─ Tap [ⓘ] ───────────────────────────────► Modale [Path / Info]
             ├─ Tap [⇪] ───────────────────────────────► [UIActivityViewController] (Share Sheet)
             ├─ Tap [🗑] ──────────────────────────────► Modale [Are you sure to delete?]
             └─ Tap [⊞] ───────────────────────────────► [GalleryGridView (3 col.)] ──► Modalità SELECT
```
