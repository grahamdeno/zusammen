import SwiftUI

/// Lays views out left to right and wraps to a new line when they don't fit, so buttons never get squeezed.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let fitted = CGSize(width: min(size.width, width), height: size.height)
            if x > 0, x + fitted.width > width { x = 0; y += line + spacing; line = 0 }
            x += fitted.width + spacing
            line = max(line, fitted.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let fitted = CGSize(width: min(size.width, bounds.width), height: size.height)
            if x > bounds.minX, x + fitted.width > bounds.maxX { x = bounds.minX; y += line + spacing; line = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(fitted))
            x += fitted.width + spacing
            line = max(line, fitted.height)
        }
    }
}
