import SwiftUI

struct ControlButton: View {
    let title: String
    let symbol: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(active ? .yellow : .white)
                    .frame(width: 64, height: 64)
                    .glassBackground(cornerRadius: 32)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .shadow(radius: 3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
