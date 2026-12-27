// -----------------------------------------------------------------------------
// FilmStockComboBox.swift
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
//     24/12/2026  Paul Willmott - FilmStockComboBox.swift created
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct FilmStockPreset: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let boxISO: Int
    
    static let catalog: [FilmStockPreset] = [
        // Ilford Photo (Harman Technology)
        FilmStockPreset(name: "Ilford Pan F Plus 50", boxISO: 50),
        FilmStockPreset(name: "Ilford Ortho Plus 80", boxISO: 80),
        FilmStockPreset(name: "Ilford Delta 100 Professional", boxISO: 100),
        FilmStockPreset(name: "Ilford FP4 Plus 125", boxISO: 125),
        FilmStockPreset(name: "Ilford SFX 200", boxISO: 200),
        FilmStockPreset(name: "Ilford Delta 400 Professional", boxISO: 400),
        FilmStockPreset(name: "Ilford HP5 Plus 400", boxISO: 400),
        FilmStockPreset(name: "Ilford Delta 3200 Professional", boxISO: 3200),
        
        // Kentmere (Harman / Ilford)
        FilmStockPreset(name: "Kentmere Pan 100", boxISO: 100),
        FilmStockPreset(name: "Kentmere Pan 200", boxISO: 200),
        FilmStockPreset(name: "Kentmere Pan 400", boxISO: 400),
        
        // Kodak (Kodak Alaris & Eastman Kodak)
        FilmStockPreset(name: "Kodak T-Max 100", boxISO: 100),
        FilmStockPreset(name: "Kodak Ektapan 100", boxISO: 100),
        FilmStockPreset(name: "Kodak Eastman Double-X 5222", boxISO: 250),
        FilmStockPreset(name: "Kodak Tri-X 320", boxISO: 320),
        FilmStockPreset(name: "Kodak Tri-X 400", boxISO: 400),
        FilmStockPreset(name: "Kodak T-Max 400", boxISO: 400),
        FilmStockPreset(name: "Kodak Ektapan 400", boxISO: 400),
        FilmStockPreset(name: "Kodak T-Max P3200", boxISO: 3200),
        FilmStockPreset(name: "Kodak Ektapan P3200", boxISO: 3200)
    ]
}

struct FilmStockComboBox: NSViewRepresentable {
    @Binding var selection: String
    var onPresetSelected: ((FilmStockPreset) -> Void)?
    
    func makeNSView(context: Context) -> NSComboBox {
        let comboBox = NSComboBox()
        comboBox.usesDataSource = false
        comboBox.completes = true
        comboBox.numberOfVisibleItems = 14
        comboBox.addItems(withObjectValues: FilmStockPreset.catalog.map(\.name))
        comboBox.stringValue = selection
        comboBox.delegate = context.coordinator
        return comboBox
    }
    
    func updateNSView(_ nsView: NSComboBox, context: Context) {
        if nsView.stringValue != selection {
            nsView.stringValue = selection
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, NSComboBoxDelegate {
        var parent: FilmStockComboBox
        
        init(_ parent: FilmStockComboBox) {
            self.parent = parent
        }
        
        func comboBoxSelectionDidChange(_ notification: Notification) {
            guard let comboBox = notification.object as? NSComboBox else { return }
            let idx = comboBox.indexOfSelectedItem
            guard idx >= 0, idx < FilmStockPreset.catalog.count else { return }
            
            let chosen = FilmStockPreset.catalog[idx]
            parent.selection = chosen.name
            parent.onPresetSelected?(chosen)
        }
        
        func controlTextDidChange(_ obj: Notification) {
            guard let comboBox = obj.object as? NSComboBox else { return }
            parent.selection = comboBox.stringValue
            
            if let match = FilmStockPreset.catalog.first(where: { $0.name.caseInsensitiveCompare(comboBox.stringValue) == .orderedSame }) {
                parent.onPresetSelected?(match)
            }
        }
    }
}
