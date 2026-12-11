import SwiftUI

/// A wrapping horizontal flow layout for badges, tags, filter pills, and tool chips.
/// Clamps individual child widths to `maxWidth` so enlarged text (up to 160%) wraps instead of overflowing horizontally.
public struct FlowLayout: Layout {
    public struct Cache: Sendable {
        public var widthKey: CGFloat?
        public var itemSizes: [CGSize] = []

        public init(widthKey: CGFloat? = nil, itemSizes: [CGSize] = []) {
            self.widthKey = widthKey
            self.itemSizes = itemSizes
        }
    }

    public var spacing: CGFloat
    public var lineSpacing: CGFloat
    public var alignment: HorizontalAlignment

    public init(spacing: CGFloat = 6, lineSpacing: CGFloat = 6, alignment: HorizontalAlignment = .leading) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.alignment = alignment
    }

    public func makeCache(subviews: Subviews) -> Cache {
        Cache()
    }

    public func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func resolvedSizes(maxWidth: CGFloat, subviews: Subviews, cache: inout Cache) -> [CGSize] {
        let normalizedWidth: CGFloat? = maxWidth.isFinite ? maxWidth : nil
        if cache.itemSizes.count == subviews.count,
           let cachedWidth = cache.widthKey,
           let targetWidth = normalizedWidth,
           abs(cachedWidth - targetWidth) < 0.5 {
            return cache.itemSizes
        }
        if cache.itemSizes.count == subviews.count, cache.widthKey == nil, normalizedWidth == nil {
            return cache.itemSizes
        }
        let childProposal = ProposedViewSize(width: normalizedWidth, height: nil)
        let sizes = subviews.map { subview -> CGSize in
            let rawSize = subview.sizeThatFits(childProposal)
            let itemWidth = maxWidth.isFinite ? min(rawSize.width, maxWidth) : rawSize.width
            return CGSize(width: itemWidth, height: rawSize.height)
        }
        cache.widthKey = normalizedWidth
        cache.itemSizes = sizes
        return sizes
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        if maxWidth <= 0 {
            // Minimum-size probes (ProposedViewSize.zero) must not propose width=0, height=nil
            // to children, which causes multi-word labels to wrap character-by-character into
            // hundreds of points of vertical height and breaks NSHostingView/NavigationSplitView sizing.
            let idealSizes = resolvedSizes(maxWidth: .infinity, subviews: subviews, cache: &cache)
            let minHeight = idealSizes.map(\.height).max() ?? 0
            return CGSize(width: 0, height: minHeight)
        }
        let sizes = resolvedSizes(maxWidth: maxWidth, subviews: subviews, cache: &cache)
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for size in sizes {
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + lineSpacing
                lineHeight = 0
            }
            totalWidth = max(totalWidth, currentX + size.width)
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(
            width: maxWidth.isFinite ? min(maxWidth, totalWidth) : totalWidth,
            height: currentY + lineHeight
        )
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let maxWidth = bounds.width
        let sizes = resolvedSizes(maxWidth: maxWidth, subviews: subviews, cache: &cache)

        if alignment == .leading {
            var currentX = bounds.minX
            var currentY = bounds.minY
            var lineHeight: CGFloat = 0

            for (subview, size) in zip(subviews, sizes) {
                if currentX > bounds.minX && currentX + size.width > bounds.maxX + 0.5 {
                    currentX = bounds.minX
                    currentY += lineHeight + lineSpacing
                    lineHeight = 0
                }
                subview.place(
                    at: CGPoint(x: currentX, y: currentY),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                currentX += size.width + spacing
                lineHeight = max(lineHeight, size.height)
            }
            return
        }

        // Group subviews into rows for centered / trailing horizontal alignment + vertical row centering
        var rows: [[(LayoutSubview, CGSize)]] = []
        var currentRow: [(LayoutSubview, CGSize)] = []
        var currentRowWidth: CGFloat = 0

        for (subview, size) in zip(subviews, sizes) {
            let nextWidth = currentRow.isEmpty ? size.width : currentRowWidth + spacing + size.width
            if !currentRow.isEmpty && nextWidth > maxWidth + 0.5 {
                rows.append(currentRow)
                currentRow = [(subview, size)]
                currentRowWidth = size.width
            } else {
                currentRow.append((subview, size))
                currentRowWidth = nextWidth
            }
        }
        if !currentRow.isEmpty {
            rows.append(currentRow)
        }

        var currentY = bounds.minY
        for row in rows {
            let rowWidth = row.reduce(CGFloat(0)) { $0 + $1.1.width } + spacing * CGFloat(max(0, row.count - 1))
            let rowHeight = row.reduce(CGFloat(0)) { max($0, $1.1.height) }
            let startX: CGFloat
            if alignment == .trailing {
                startX = bounds.maxX - rowWidth
            } else {
                startX = bounds.minX + max(0, (bounds.width - rowWidth) / 2)
            }

            var x = startX
            for (subview, size) in row {
                let y = currentY + (rowHeight - size.height) / 2
                subview.place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing
            }
            currentY += rowHeight + lineSpacing
        }
    }
}

/// Centers a single child view at a proportional fraction of available width (with a safe minimum),
/// without distorting text or collapsing ScrollView height like GeometryReader.
public struct ProportionalCenteredLayout: Layout {
    public var widthRatio: CGFloat
    public var minWidth: CGFloat

    public init(widthRatio: CGFloat, minWidth: CGFloat = 220) {
        self.widthRatio = widthRatio
        self.minWidth = minWidth
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let availableWidth = proposal.width ?? 520
        let targetWidth = min(availableWidth, max(minWidth, availableWidth * widthRatio))
        let childSize = child.sizeThatFits(ProposedViewSize(width: targetWidth, height: nil))
        return CGSize(width: availableWidth, height: childSize.height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let targetWidth = min(bounds.width, max(minWidth, bounds.width * widthRatio))
        let childSize = child.sizeThatFits(ProposedViewSize(width: targetWidth, height: nil))
        let originX = bounds.midX - targetWidth / 2
        child.place(
            at: CGPoint(x: originX, y: bounds.minY),
            proposal: ProposedViewSize(width: targetWidth, height: childSize.height)
        )
    }
}
