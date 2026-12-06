// BindableShim.swift
// Provides @Bindable on iOS 16 via swift-perception.
// On iOS 17+ the native SwiftUI @Bindable is used automatically.
// This file makes `@Bindable` resolve to `Perception.Bindable` on iOS 16.

import Perception

// Re-export Perception's Bindable as the module-level Bindable so that
// `@Bindable var x = x` in view bodies compiles on iOS 16.
// On iOS 17+ SwiftUI's own @Bindable takes precedence (it's in SwiftUI module).
@available(iOS, deprecated: 17.0, renamed: "SwiftUI.Bindable")
public typealias Bindable = Perception.Bindable
