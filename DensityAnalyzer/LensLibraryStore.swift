// -----------------------------------------------------------------------------
// LensLibraryStore.swift
// DensityAnalyzer
//
// Copyright © 2026 Paul C. L. Willmott. All rights reserved.
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the “Software”), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.
// -----------------------------------------------------------------------------
//
// Revision History:
//
//     26/12/2026  Paul Willmott - LensLibraryStore.swift created
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI

@MainActor
@Observable
final class LensLibraryStore {
    var lenses: [LensProfile] = [] {
        didSet { save() }
    }
    
    private static var storageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("DensityAnalyzer", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("Lenses.json")
    }
    
    init() {
        if let data = try? Data(contentsOf: Self.storageURL),
           let decoded = try? JSONDecoder().decode([LensProfile].self, from: data),
           !decoded.isEmpty {
            self.lenses = decoded
        } else {
            self.lenses = Self.defaultPresets
            save()
        }
    }
    
    func addLens() -> LensProfile {
        let newLens = LensProfile(
            id: UUID(),
            name: "New Lens \(lenses.count + 1)",
            widestAperture: .f2_8,
            narrowestAperture: .f22,
            supportsHalfStops: true
        )
        lenses.append(newLens)
        return newLens
    }
    
    func duplicateLens(_ lens: LensProfile) -> LensProfile {
        var copy = lens
        copy.id = UUID()
        copy.name = "\(lens.name) Copy"
        lenses.append(copy)
        return copy
    }
    
    func deleteLens(_ id: UUID) {
        guard lenses.count > 1 else { return }
        lenses.removeAll { $0.id == id }
    }
    
    func resetToDefaults() {
        lenses = Self.defaultPresets
    }
    
    private func save() {
        guard let data = try? JSONEncoder().encode(lenses) else { return }
        try? data.write(to: Self.storageURL, options: .atomic)
    }
    
    static let defaultPresets: [LensProfile] = [
        LensProfile(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Hasselblad Carl Zeiss Planar 80mm f/2.8",
            widestAperture: .f2_8,
            narrowestAperture: .f22,
            supportsHalfStops: true
        ),
        LensProfile(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "35mm SLR Standard 50mm f/1.8",
            widestAperture: .f2,
            narrowestAperture: .f16,
            supportsHalfStops: false
        ),
        LensProfile(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Large Format 150mm f/5.6",
            widestAperture: .f5_6,
            narrowestAperture: .f45,
            supportsHalfStops: true
        )
    ]
}
