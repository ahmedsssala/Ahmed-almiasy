import SwiftUI

extension Color {
    /// Ocean cyan used across Mawj’s Liquid Glass controls.
    static let mawjAccent = Color(red: 0.05, green: 0.55, blue: 0.78)
}

// Shared controls keep both build variants on the same view and data paths.
extension View {
    @ViewBuilder func mawjGlassButton(clear: Bool = false) -> some View {
        #if MAWJ_COMPATIBILITY
            self.buttonStyle(.bordered)
        #else
            if #available(iOS 26, *) {
                if clear { self.buttonStyle(.glass(.clear)) } else { self.buttonStyle(.glass) }
            } else {
                self.buttonStyle(.bordered)
            }
        #endif
    }

    @ViewBuilder func mawjBottomBar<Bar: View>(@ViewBuilder content: () -> Bar) -> some View {
        #if MAWJ_COMPATIBILITY
            self.safeAreaInset(edge: .bottom, spacing: 0) { content().background(.bar) }
        #else
            if #available(iOS 26, *) {
                self.safeAreaBar(edge: .bottom, spacing: 0, content: content)
            } else {
                self.safeAreaInset(edge: .bottom, spacing: 0) { content().background(.bar) }
            }
        #endif
    }

    @ViewBuilder func mawjSoftScrollEdges() -> some View {
        #if MAWJ_COMPATIBILITY
            self
        #else
            if #available(iOS 26, *) { self.scrollEdgeEffectStyle(.soft, for: .all) } else { self }
        #endif
    }

    @ViewBuilder func mawjHideBottomEdge(_ hidden: Bool) -> some View {
        #if MAWJ_COMPATIBILITY
            self
        #else
            if #available(iOS 26, *) { self.scrollEdgeEffectHidden(hidden, for: .bottom) } else { self }
        #endif
    }

    @ViewBuilder func mawjMinimizeTabs() -> some View {
        #if MAWJ_COMPATIBILITY
            self
        #else
            if #available(iOS 26, *) { self.tabBarMinimizeBehavior(.onScrollDown) } else { self }
        #endif
    }

    @ViewBuilder func mawjLibraryToolbar(atTop: Bool) -> some View {
        #if MAWJ_COMPATIBILITY
            self
        #else
            if #available(iOS 27, *) {
                self.toolbarMinimizationBehavior(atTop ? .never : .onScrollDown, for: .navigationBar)
                    .toolbarMinimizationRestoration(.atScrollEdge, for: .navigationBar)
                    .toolbarMinimizationSafeAreaAdjustment(.disabled, for: .navigationBar)
            } else {
                self
            }
        #endif
    }
}
