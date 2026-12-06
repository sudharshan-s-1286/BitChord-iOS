// SymbolEffectShim.swift
// symbolEffect(_:isActive:) and contentTransition(.symbolEffect) are iOS 17+.
// These shims provide no-op fallbacks on iOS 16.

import SwiftUI

extension View {
    /// symbolEffect(.variableColor.iterative, isActive:) is iOS 17+.
    /// On iOS 16 the waveform icon is shown statically.
    @ViewBuilder
    func variableColorEffect(isActive: Bool) -> some View {
        if #available(iOS 17.0, *) {
            self.symbolEffect(.variableColor.iterative, isActive: isActive)
        } else {
            self
        }
    }

    /// symbolEffect(.pulse, options: .repeating) is iOS 17+.
    @ViewBuilder
    func pulseEffect() -> some View {
        if #available(iOS 17.0, *) {
            self.symbolEffect(.pulse, options: .repeating)
        } else {
            self
        }
    }

    /// contentTransition(.symbolEffect(.replace)) is iOS 17+.
    @ViewBuilder
    func symbolReplaceTransition() -> some View {
        if #available(iOS 17.0, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self.contentTransition(.opacity)
        }
    }
}
