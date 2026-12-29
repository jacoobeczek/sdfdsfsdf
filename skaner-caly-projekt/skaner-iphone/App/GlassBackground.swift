import SwiftUI

extension View {
    // Liquid Glass od iOS 26, na starszych systemach materiał
    @ViewBuilder func glassBackground(cornerRadius: CGFloat = 28) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }
}
