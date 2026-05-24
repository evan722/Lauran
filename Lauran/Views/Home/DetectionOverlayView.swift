import SwiftUI

struct DetectionOverlayView: View {
    let detections: [YOLODetection]

    var body: some View {
        GeometryReader { geometry in
            ForEach(detections) { detection in
                let rect = visionRectToView(detection.boundingBox, in: geometry.size)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(color(for: detection.label), lineWidth: 3)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)

                    Text(detection.displayLabel)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(color(for: detection.label).opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .position(x: rect.minX + 48, y: max(rect.minY - 12, 12))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func color(for label: String) -> Color {
        switch SceneContextBuilder.overlayColor(for: label) {
        case "walkable": LauranTheme.success
        case "not_walkable": LauranTheme.error
        case "vehicle": LauranTheme.warning
        case "person": Color.blue
        case "fast_mover": Color.orange
        case "signal": LauranTheme.primary
        default: LauranTheme.primary
        }
    }

    /// Vision uses bottom-left origin; SwiftUI uses top-left.
    private func visionRectToView(_ box: CGRect, in size: CGSize) -> CGRect {
        let width = box.width * size.width
        let height = box.height * size.height
        let x = box.minX * size.width
        let y = (1 - box.maxY) * size.height
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

struct StreamPreviewView: View {
    let image: UIImage
    let detections: [YOLODetection]
    let yoloStatus: String
    let isModelLoaded: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 220)

            DetectionOverlayView(detections: detections)
                .frame(maxHeight: 220)

            if !isModelLoaded {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Detection off")
                        .font(LauranTheme.captionFont)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(LauranTheme.warning.opacity(0.9))
                        .clipShape(Capsule())
                }
                .padding(8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous)
                .stroke(LauranTheme.border, lineWidth: 1)
        )
        .accessibilityHidden(true)
    }
}
