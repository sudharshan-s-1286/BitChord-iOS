// iOS16Compat.swift
// Compatibility shims so the codebase compiles and runs on iOS 16.0+.
// All shims use #available guards so iOS 17+ uses the native APIs.

import SwiftUI

// MARK: - contentMargins (iOS 17+)

extension View {
    /// contentMargins(_:_:for:) is iOS 17+; on iOS 16 apply as padding on the scroll content.
    @ViewBuilder
    func contentMarginsCompat(_ edges: Edge.Set = .all, _ length: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            self.contentMargins(edges, length, for: .scrollContent)
        } else {
            self.padding(edges, length)
        }
    }
}

// MARK: - scrollBounceBehavior (iOS 16.4+)

extension View {
    /// scrollBounceBehavior(.basedOnSize) is iOS 16.4+; no-op on 16.0–16.3.
    @ViewBuilder
    func scrollBounceBasedOnSize() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }
}

// MARK: - safeAreaPadding (iOS 16.4+)

extension View {
    /// safeAreaPadding(_:) with EdgeInsets is iOS 16.4+; fall back to padding on 16.0–16.3.
    @ViewBuilder
    func safeAreaPaddingCompat(_ insets: EdgeInsets) -> some View {
        if #available(iOS 16.4, *) {
            self.safeAreaPadding(insets)
        } else {
            self.padding(insets)
        }
    }
}
