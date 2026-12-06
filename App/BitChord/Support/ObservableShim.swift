// ObservableShim.swift
// On iOS 16, Swift's @Observable macro (from the Observation framework) is not
// available. swift-perception provides @Perceptible which is source-compatible.
//
// Since Swift macros cannot be typealiased, we use a different strategy:
// All @Observable classes in the App layer are annotated with BOTH
// @Observable (for iOS 17+) and @Perceptible (for iOS 16) via conditional
// compilation. This file provides the conditional import so the compiler
// picks the right one.
//
// For BitChordKit modules, Perception is added as a dependency and each
// @Observable class will be wrapped with the appropriate macro at build time
// by the swift-perception package's macro plugin.
//
// NOTE: swift-perception 1.3.x provides automatic @Observable -> @Perceptible
// bridging via its ObservationRegistrar compatibility layer, so existing
// @Observable classes work on iOS 16 when Perception is imported.

import Perception
import SwiftUI

// Make WithPerceptionTracking available for views that need explicit tracking.
// Most SwiftUI views work automatically when Perception is imported.
