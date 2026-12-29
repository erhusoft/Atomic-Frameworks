// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// One component of the gallery: what the list column shows for it.
struct GalleryComponent {
    let name: String
    let group: String
    let symbol: String
    let summary: String
}

extension GalleryCatalog {
    /// Every component, in the order of the groups.
    static var components: [GalleryComponent] {
        groups.flatMap { group in
            group.pages.map { GalleryComponent(name: $0, group: group.title, symbol: symbol(of: $0, in: group), summary: summary(of: $0)) }
        }
    }

    /// The API and host shown in the detail header. The same source runs on both frameworks.
    static func platforms(of page: String) -> [String] {
        if page == "Data" {
            #if USE_ATOMIC_UI
            return ["AtomicData", hostPlatform]
            #else
            return ["SwiftData", hostPlatform]
            #endif
        }
        return [framework, hostPlatform]
    }

    /// The operating system and version currently running the gallery.
    static let hostPlatform: String = {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        #if os(macOS)
        let version = v.patchVersion > 0
            ? "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
            : "\(v.majorVersion).\(v.minorVersion)"
        return "macOS \(version)"
        #elseif os(Windows)
        if v.majorVersion == 10, v.patchVersion >= 22000 {
            return "Windows 11 (Build \(v.patchVersion))"
        } else if v.majorVersion >= 10 {
            return "Windows \(v.majorVersion) (Build \(v.patchVersion))"
        } else {
            return "Windows \(v.majorVersion).\(v.minorVersion)"
        }
        #else
        return "Linux \(v.majorVersion).\(v.minorVersion)"
        #endif
    }()

    /// The title of a window, with the build it belongs to in front, to tell the two apart: "Nativo · Slider".
    static func title(_ name: String = "") -> String {
        #if USE_ATOMIC_UI
        let build = "Atomic"
        #else
        let build = "Nativo"
        #endif
        return name.isEmpty ? build : "\(build) · \(name)"
    }

    /// The framework this copy of the gallery was built with.
    static var framework: String {
        #if USE_ATOMIC_UI
        "AtomicUI"
        #else
        "SwiftUI"
        #endif
    }
}
