// -----------------------------------------------------------------------------
// DeveloperComboBox.swift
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
//     24/12/2026  Paul Willmott - DeveloperComboBox.swift created
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI
import AppKit

enum DeveloperCatalog {
    static let presets: [String] = [
        // Ilford Photo
        "Ilford ID-11 (Stock)",
        "Ilford ID-11 (1+1)",
        "Ilford ID-11 (1+3)",
        "Ilford Ilfotec DD-X (1+4)",
        "Ilford Ilfotec LC29 (1+19)",
        "Ilford Ilfotec LC29 (1+29)",
        "Ilford Microphen (Stock)",
        "Ilford Microphen (1+1)",
        "Ilford Perceptol (Stock)",
        "Ilford Perceptol (1+1)",
        "Ilford Perceptol (1+3)",
        "Ilford Ilfosol 3 (1+9)",
        "Ilford Ilfosol 3 (1+14)",
        
        // Kodak
        "Kodak D-76 (Stock)",
        "Kodak D-76 (1+1)",
        "Kodak D-76 (1+3)",
        "Kodak XTOL (Stock)",
        "Kodak XTOL (1+1)",
        "Kodak HC-110 Dilution A (1+15)",
        "Kodak HC-110 Dilution B (1+31)",
        "Kodak HC-110 Dilution E (1+47)",
        "Kodak HC-110 Dilution H (1+63)",
        "Kodak T-Max Developer (1+4)",
        "Kodak Microdol-X (Stock)",
        "Kodak Microdol-X (1+3)",
        
        // Classics / Acutance
        "Rodinal / Adox Adonal (1+25)",
        "Rodinal / Adox Adonal (1+50)",
        "Rodinal / Adox Adonal (1+100)",
        "Diafine (Two-Bath A+B)",
        "PMK Pyro (1+2+100)"
    ]
}

struct DeveloperComboBox: NSViewRepresentable {
    @Binding var selection: String
    
    func makeNSView(context: Context) -> NSComboBox {
        let comboBox = NSComboBox()
        comboBox.usesDataSource = false
        comboBox.completes = true
        comboBox.numberOfVisibleItems = 14
        comboBox.addItems(withObjectValues: DeveloperCatalog.presets)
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
        var parent: DeveloperComboBox
        
        init(_ parent: DeveloperComboBox) {
            self.parent = parent
        }
        
        func comboBoxSelectionDidChange(_ notification: Notification) {
            guard let comboBox = notification.object as? NSComboBox else { return }
            let idx = comboBox.indexOfSelectedItem
            guard idx >= 0, idx < DeveloperCatalog.presets.count else { return }
            parent.selection = DeveloperCatalog.presets[idx]
        }
        
        func controlTextDidChange(_ obj: Notification) {
            guard let comboBox = obj.object as? NSComboBox else { return }
            parent.selection = comboBox.stringValue
        }
    }
}
