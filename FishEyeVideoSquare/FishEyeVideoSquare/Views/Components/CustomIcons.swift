import SwiftUI

// ============================================================================
// MARK: - Vettori Custom Pixel-Accurate (docs/UI_BLUEPRINT.md §5)
// ============================================================================

/// Silhouette originale del pesce angelo (ref screenshot `01` e `03`, bottom-right).
/// Disegnata rivolta a sinistra con pinna dorsale/ventrale, coda intagliata, barbiglio frontale e occhio forato.
struct FishLensIconShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        // Corpo del pesce angelo (rivolto a sinistra)
        path.move(to: CGPoint(x: w * 0.04, y: h * 0.48)) // Punta muso
        // Profilo dorsale arcuato fino alla pinna alta posteriore
        path.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.06),
            control1: CGPoint(x: w * 0.22, y: h * 0.14),
            control2: CGPoint(x: w * 0.50, y: h * 0.04)
        )
        // Pinna dorsale posteriore verso radice coda
        path.addQuadCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.36),
            control: CGPoint(x: w * 0.66, y: h * 0.22)
        )
        // Coda superiore
        path.addLine(to: CGPoint(x: w * 0.94, y: h * 0.26))
        // Incavo coda
        path.addQuadCurve(
            to: CGPoint(x: w * 0.86, y: h * 0.50),
            control: CGPoint(x: w * 0.85, y: h * 0.42)
        )
        // Coda inferiore
        path.addLine(to: CGPoint(x: w * 0.94, y: h * 0.74))
        // Radice coda inferiore
        path.addLine(to: CGPoint(x: w * 0.72, y: h * 0.64))
        // Pinna ventrale curva
        path.addQuadCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.94),
            control: CGPoint(x: w * 0.70, y: h * 0.80)
        )
        // Ventre curvo fino al barbiglio frontale
        path.addCurve(
            to: CGPoint(x: w * 0.30, y: h * 0.78),
            control1: CGPoint(x: w * 0.56, y: h * 0.92),
            control2: CGPoint(x: w * 0.40, y: h * 0.84)
        )
        // Barbiglio appuntito verso basso-sinistra (tratto distintivo screenshot 03)
        path.addLine(to: CGPoint(x: w * 0.24, y: h * 0.96))
        path.addLine(to: CGPoint(x: w * 0.21, y: h * 0.72))
        // Mascella inferiore verso il muso
        path.addQuadCurve(
            to: CGPoint(x: w * 0.04, y: h * 0.48),
            control: CGPoint(x: w * 0.10, y: h * 0.64)
        )
        path.closeSubpath()

        // Occhio circolare forato (riempito con eoFill: true)
        let eyeRadius = min(w, h) * 0.095
        let eyeRect = CGRect(
            x: w * 0.27 - eyeRadius,
            y: h * 0.44 - eyeRadius,
            width: eyeRadius * 2,
            height: eyeRadius * 2
        )
        path.addEllipse(in: eyeRect)

        return path
    }
}

/// Saetta flash base (ref screenshot `08`).
struct LightningBoltShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.52, y: h * 0.04))
        p.addLine(to: CGPoint(x: w * 0.16, y: h * 0.54))
        p.addLine(to: CGPoint(x: w * 0.48, y: h * 0.54))
        p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.96))
        p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.52, y: h * 0.42))
        p.closeSubpath()
        return p
    }
}

/// Icona Flash fedele 1:1 a screenshot `08` (Auto con badge circolare A, Off con × bold, On saetta piena).
struct FlashModeIconView: View {
    let mode: FlashMode
    var color: Color = ThemeColors.topBarIconLight

    var body: some View {
        ZStack {
            switch mode {
            case .on:
                LightningBoltShape()
                    .fill(color)
                    .frame(width: 18, height: 24)
            case .auto:
                HStack(spacing: -2) {
                    ZStack {
                        Circle()
                            .fill(color)
                            .frame(width: 12, height: 12)
                        Text("A")
                            .font(.system(size: 8.5, weight: .heavy))
                            .foregroundColor(.black)
                    }
                    .offset(y: 4)
                    LightningBoltShape()
                        .fill(color)
                        .frame(width: 16, height: 22)
                }
            case .off:
                HStack(spacing: -1) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(color)
                        .offset(y: 4)
                    LightningBoltShape()
                        .fill(color)
                        .frame(width: 16, height: 22)
                }
            }
        }
        .frame(width: 30, height: 26)
    }
}

/// Icona Switch Camera fedele a screenshot `01` e `07` (camera compatta con doppio arco freccia circolare).
struct SwitchCameraIconView: View {
    var color: Color = ThemeColors.topBarIconLight

    var body: some View {
        ZStack {
            // Arco freccia circolare inferiore/laterale
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 23, weight: .semibold))
                .foregroundColor(color)
            // Corpo fotocamera al centro
            Image(systemName: "camera.fill")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(color)
        }
        .frame(width: 32, height: 26)
    }
}

/// Ingranaggio Settings cavo a 8 denti fedele a screenshot `01` e `03`.
struct SettingsGearIconView: View {
    var color: Color = ThemeColors.topBarIconLight

    var body: some View {
        Image(systemName: "gearshape")
            .font(.system(size: 24, weight: .semibold))
            .foregroundColor(color)
            .frame(width: 28, height: 28)
    }
}

/// Icona Importazione Foto `↓` su linea orizzontale (ref screenshot `01` e `04`, bordo sinistro mirino).
struct ImportPhotoArrowIconView: View {
    var color: Color = ThemeColors.floatingIconWhite

    var body: some View {
        Image(systemName: "arrow.down.to.line")
            .font(.system(size: 21, weight: .bold))
            .foregroundColor(color)
            .shadow(color: .black.opacity(0.65), radius: 2, x: 0, y: 1)
            .frame(width: 28, height: 28)
    }
}

/// Triangolino rettangolo `#787878` nell'angolo inferiore destro dei campi dropdown di `Settings` (ref `09`).
struct ClassicSpinnerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Silhouette farfalla vettoriale nitida per la tile `Butterfly` del drawer particelle.
struct ButterflyIconShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // Ala superiore sinistra
        p.addEllipse(in: CGRect(x: w * 0.06, y: h * 0.10, width: w * 0.40, height: h * 0.42))
        // Ala superiore destra
        p.addEllipse(in: CGRect(x: w * 0.54, y: h * 0.10, width: w * 0.40, height: h * 0.42))
        // Ala inferiore sinistra
        p.addEllipse(in: CGRect(x: w * 0.16, y: h * 0.48, width: w * 0.30, height: h * 0.36))
        // Ala inferiore destra
        p.addEllipse(in: CGRect(x: w * 0.54, y: h * 0.48, width: w * 0.30, height: h * 0.36))
        // Corpo centrale
        p.addRoundedRect(
            in: CGRect(x: w * 0.45, y: h * 0.18, width: w * 0.10, height: h * 0.64),
            cornerSize: CGSize(width: w * 0.05, height: w * 0.05)
        )
        return p
    }
}

/// Badge icona app in stile timone/oblò fisheye per l'header della Galleria (`20`, `24` top-left).
struct AppIconBadgeView: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white)

            // 8 razze del timone nautico originale
            ForEach(0..<8, id: \.self) { idx in
                Rectangle()
                    .fill(Color.black)
                    .frame(width: size * 0.075, height: size * 0.90)
                    .rotationEffect(.degrees(Double(idx) * 22.5))
            }

            // Anello nero esterno dell'oblò
            Circle()
                .fill(Color.black)
                .frame(width: size * 0.72, height: size * 0.72)

            // Miniatura circolare cielo + mare + spiaggia
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0x228FE0), Color(hex: 0x89D0F5), Color(hex: 0xEFE0C2)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Circle()
                    .fill(Color(hex: 0x5C3D2E))
                    .frame(width: size * 0.24, height: size * 0.18)
                    .offset(y: size * 0.14)
            }
            .clipShape(Circle())
            .frame(width: size * 0.56, height: size * 0.56)
        }
        .frame(width: size, height: size)
        .clipped()
    }
}
