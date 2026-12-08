// iOS16Compat.swift
// Compatibility shims so the codebase compiles and runs on iOS 16.0+.
// Every shim uses `#available` so iOS 17+ keeps the native behaviour.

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
    /// scrollBounceBehavior(.basedOnSize) is iOS 16.4+; no-op on 16.0-16.3.
    @ViewBuilder
    func scrollBounceBasedOnSize() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }
}

// MARK: - safeAreaPadding (iOS 17+)

extension View {
    /// safeAreaPadding(_:) with EdgeInsets is iOS 17+; fall back to padding on iOS 16.
    @ViewBuilder
    func safeAreaPaddingCompat(_ insets: EdgeInsets) -> some View {
        if #available(iOS 17.0, *) {
            self.safeAreaPadding(insets)
        } else {
            self.padding(insets)
        }
    }
}

// MARK: - scrollClipDisabled (iOS 17+)

extension View {
    /// scrollClipDisabled() is iOS 17+; iOS 16 always clips, so this is a no-op there.
    @ViewBuilder
    func scrollClipDisabledCompat() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollClipDisabled()
        } else {
            self
        }
    }
}

// MARK: - scroll snapping (iOS 17+)

extension View {
    /// scrollTargetLayout() is iOS 17+; without it iOS 16 simply scrolls freely.
    @ViewBuilder
    func scrollTargetLayoutCompat() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollTargetLayout()
        } else {
            self
        }
    }

    /// scrollTargetBehavior(.viewAligned) is iOS 17+; a no-op on iOS 16.
    @ViewBuilder
    func scrollTargetBehaviorViewAlignedCompat() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollTargetBehavior(.viewAligned)
        } else {
            self
        }
    }
}

// MARK: - list section spacing (iOS 17+)

extension View {
    /// listSectionSpacing(_:) is iOS 17+; iOS 16 keeps the inset-grouped default.
    @ViewBuilder
    func listSectionSpacingCompat(_ spacing: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            self.listSectionSpacing(spacing)
        } else {
            self
        }
    }
}

// MARK: - presentation background / corner radius (iOS 16.4+)

extension View {
    /// presentationBackground(_:) is iOS 16.4+; earlier systems keep the sheet's own background.
    @ViewBuilder
    func presentationBackgroundCompat<S: ShapeStyle>(_ style: S) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationBackground(style)
        } else {
            self
        }
    }

    /// presentationBackground(alignment:content:) is iOS 16.4+.
    @ViewBuilder
    func presentationBackgroundCompat<Background: View>(@ViewBuilder _ background: () -> Background) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationBackground(alignment: .center) { background() }
        } else {
            self
        }
    }

    /// presentationCornerRadius(_:) is iOS 16.4+; ignored on earlier systems.
    @ViewBuilder
    func presentationCornerRadiusCompat(_ radius: CGFloat) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationCornerRadius(radius)
        } else {
            self
        }
    }
}

// MARK: - presentationCompactAdaptation (iOS 16.4+)

extension View {
    /// A popover that stays a popover in compact widths; iOS 16.0–16.3 ignore the request.
    @ViewBuilder
    func presentationCompactAdaptationPopoverCompat() -> some View {
        if #available(iOS 16.4, *) {
            self.presentationCompactAdaptation(.popover)
        } else {
            self
        }
    }
}

// MARK: - sensoryFeedback (iOS 17+)

extension View {
    /// sensoryFeedback(_:trigger:) is iOS 17+; iOS 16 has no equivalent haptic hook here.
    @ViewBuilder
    func sensoryFeedbackSelectionCompat<T: Equatable>(trigger: T) -> some View {
        if #available(iOS 17.0, *) {
            self.sensoryFeedback(.selection, trigger: trigger)
        } else {
            self
        }
    }
}

// MARK: - containerRelativeFrame (iOS 17+)

extension View {
    /// A horizontal fraction of the container, backported to a GeometryReader on iOS 16.
    @ViewBuilder
    func containerRelativeWidthCompat(_ fraction: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            self.containerRelativeFrame(.horizontal) { length, _ in length * fraction }
        } else {
            GeometryReader { geo in
                self
                    .frame(width: geo.size.width * fraction)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

// MARK: - Spring presets (iOS 17+)

extension Animation {
    /// `.snappy` is iOS 17+; a close spring on iOS 16.
    static var snappyCompat: Animation {
        .spring(response: 0.3, dampingFraction: 0.85)
    }

    /// `.snappy(duration:)` is iOS 17+.
    static func snappyCompat(duration: Double) -> Animation {
        .spring(response: duration, dampingFraction: 0.85)
    }

    /// `.smooth(duration:)` is iOS 17+.
    static func smoothCompat(duration: Double) -> Animation {
        .easeInOut(duration: duration)
    }
}
