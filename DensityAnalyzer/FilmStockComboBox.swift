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
//   24/12/2026  Paul Willmott - FilmStockComboBox.swift created
//   27/12/2026  Paul Willmott - Added ReciprocityModel for Ilford/Kentmere and
//                               Kodak datasheets, cleaned catalog & 2-space indent
//   28/12/2026  Paul Willmott - Added Fujifilm Acros II, Fomapan 100/200/400,
//                               ADOX CHS 100 II/HR-50, Rollei RPX/Retro/
//                               Superpan, and Bergger Pancro 400 reciprocity
//                               models and catalog presets
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

enum ReciprocityModel: Hashable, Codable {
  case ilfordPowerLaw(p: Double)
  case kodakTMax100
  case kodakTMax400
  case kodakTriX
  case kodakEktapan100
  case fujifilmAcrosII
  case fomapanClassic
  case fomapan200
  case adoxCHS100II
  case adoxHR50
  case rolleiRetro80S
  case berggerPancro400
  case none

  var formulaSummary: String {
    switch self {
    case .ilfordPowerLaw(let p):
      return String(format: "Ilford Power Law: Tc = Tm^%.2f (no compensation ≤ 1s)", p)
    case .kodakTMax100:
      return "Kodak Data Sheet F-4016: +1/3 stop (1–10s), +1/2 stop (10–100s), +1 stop (> 100s)"
    case .kodakTMax400:
      return "Kodak Data Sheet F-4016 / F-4001: +1/3 stop (1–10s), +1/2 stop (10–100s), +2/3 stop (> 100s)"
    case .kodakTriX:
      return "Kodak Data Sheet F-4017 / H-1-5222: +1 stop at 1s, +2 stops at 10s, +3 stops at 100s"
    case .kodakEktapan100:
      return "Kodak Data Sheet F-10: +1/2 stop at 1s, +1.5 stops at 10s, +2.5 stops at 100s"
    case .fujifilmAcrosII:
      return "Fujifilm Data Sheet: No compensation < 120s; +1/2 stop from 120s to 1000s"
    case .fomapanClassic:
      return "Foma Data Sheet (100/400): +1 stop at 1s, +3 stops at 10s, +4 stops at 100s"
    case .fomapan200:
      return "Foma Data Sheet (200 Creative): +1/2 stop at 1s, +1.5 stops at 10s, +3 stops at 100s"
    case .adoxCHS100II:
      return "ADOX CHS 100 II Data Sheet: +1/2 stop at 1s, +1 stop at 10s, +2 stops at 100s"
    case .adoxHR50:
      return "ADOX HR-50 Data Sheet: +1/3 stop at 1s, +1 stop at 10s, +2 stops at 100s"
    case .rolleiRetro80S:
      return "Rollei Data Sheet R210101: +1/2 stop at 1s, +1.5 stops at 10s, +2.5 stops at 100s"
    case .berggerPancro400:
      return "Bergger Data Sheet: +1/2 stop at 1s, +1 stop at 10s, +2 stops at 60s"
    case .none:
      return "No reciprocity profile defined (1:1 metered time)"
    }
  }

  func correctedSeconds(forMetered meteredSeconds: Double) -> Double {
    guard meteredSeconds.isFinite, meteredSeconds > 0 else { return 0 }
    switch self {
    case .ilfordPowerLaw(let p):
      guard meteredSeconds > 1.0 else { return meteredSeconds }
      return pow(meteredSeconds, p)

    case .kodakTMax100:
      if meteredSeconds <= 1.0 { return meteredSeconds }
      if meteredSeconds <= 10.0 { return meteredSeconds * pow(2.0, 1.0 / 3.0) }
      if meteredSeconds <= 100.0 { return meteredSeconds * pow(2.0, 0.5) }
      return meteredSeconds * 2.0

    case .kodakTMax400:
      if meteredSeconds <= 1.0 { return meteredSeconds }
      if meteredSeconds <= 10.0 { return meteredSeconds * pow(2.0, 1.0 / 3.0) }
      if meteredSeconds <= 100.0 { return meteredSeconds * pow(2.0, 0.5) }
      return meteredSeconds * pow(2.0, 2.0 / 3.0)

    case .kodakTriX:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let stopsAdded = 1.0 + log10(meteredSeconds)
      return meteredSeconds * pow(2.0, stopsAdded)

    case .kodakEktapan100, .rolleiRetro80S:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let stopsAdded = 0.5 + log10(meteredSeconds)
      return meteredSeconds * pow(2.0, stopsAdded)

    case .fujifilmAcrosII:
      if meteredSeconds < 120.0 { return meteredSeconds }
      return meteredSeconds * pow(2.0, 0.5)

    case .fomapanClassic:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let l = log10(meteredSeconds)
      let stopsAdded = l <= 1.0 ? (1.0 + 2.0 * l) : (3.0 + (l - 1.0))
      return meteredSeconds * pow(2.0, stopsAdded)

    case .fomapan200:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let l = log10(meteredSeconds)
      let stopsAdded = l <= 1.0 ? (0.5 + l) : (1.5 + 1.5 * (l - 1.0))
      return meteredSeconds * pow(2.0, stopsAdded)

    case .adoxCHS100II:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let l = log10(meteredSeconds)
      let stopsAdded = l <= 1.0 ? (0.5 + 0.5 * l) : (1.0 + (l - 1.0))
      return meteredSeconds * pow(2.0, stopsAdded)

    case .adoxHR50:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let l = log10(meteredSeconds)
      let stopsAdded = l <= 1.0 ? ((1.0 / 3.0) + (2.0 / 3.0) * l) : (1.0 + (l - 1.0))
      return meteredSeconds * pow(2.0, stopsAdded)

    case .berggerPancro400:
      guard meteredSeconds >= 1.0 else { return meteredSeconds }
      let l = log10(meteredSeconds)
      let stopsAdded = l <= 1.0 ? (0.5 + 0.5 * l) : (1.0 + ((l - 1.0) / 0.77815))
      return meteredSeconds * pow(2.0, stopsAdded)

    case .none:
      return meteredSeconds
    }
  }

  static func formatExposureDuration(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "—" }
    if seconds < 0.75 {
      let denom = Int((1.0 / seconds).rounded())
      return "1/\(max(2, denom))s"
    }
    if seconds < 10.0 {
      let rounded = (seconds * 10.0).rounded() / 10.0
      return rounded.truncatingRemainder(dividingBy: 1) == 0
        ? String(format: "%.0fs", rounded)
        : String(format: "%.1fs", rounded)
    }
    if seconds < 90.0 {
      return String(format: "%.0fs", seconds.rounded())
    }
    let totalSec = Int(seconds.rounded())
    let mins = totalSec / 60
    let remSec = totalSec % 60
    return remSec == 0 ? "\(mins)m" : String(format: "%dm %02ds", mins, remSec)
  }
}
struct FilmStockPreset: Identifiable, Hashable {
  let id = UUID()
  let name: String
  let boxISO: Int
  let reciprocity: ReciprocityModel

  static let catalog: [FilmStockPreset] = [
    // Ilford Photo (Harman Technology Dec 2023 Reciprocity Table)
    FilmStockPreset(name: "Ilford Pan F Plus 50", boxISO: 50, reciprocity: .ilfordPowerLaw(p: 1.33)),
    FilmStockPreset(name: "Ilford Ortho Plus 80", boxISO: 80, reciprocity: .ilfordPowerLaw(p: 1.25)),
    FilmStockPreset(name: "Ilford Delta 100 Professional", boxISO: 100, reciprocity: .ilfordPowerLaw(p: 1.26)),
    FilmStockPreset(name: "Ilford FP4 Plus 125", boxISO: 125, reciprocity: .ilfordPowerLaw(p: 1.26)),
    FilmStockPreset(name: "Ilford SFX 200", boxISO: 200, reciprocity: .ilfordPowerLaw(p: 1.43)),
    FilmStockPreset(name: "Ilford Delta 400 Professional", boxISO: 400, reciprocity: .ilfordPowerLaw(p: 1.41)),
    FilmStockPreset(name: "Ilford HP5 Plus 400", boxISO: 400, reciprocity: .ilfordPowerLaw(p: 1.31)),
    FilmStockPreset(name: "Ilford Delta 3200 Professional", boxISO: 3200, reciprocity: .ilfordPowerLaw(p: 1.33)),

    // Kentmere (Harman / Ilford)
    FilmStockPreset(name: "Kentmere Pan 100", boxISO: 100, reciprocity: .ilfordPowerLaw(p: 1.26)),
    FilmStockPreset(name: "Kentmere Pan 200", boxISO: 200, reciprocity: .ilfordPowerLaw(p: 1.28)),
    FilmStockPreset(name: "Kentmere Pan 400", boxISO: 400, reciprocity: .ilfordPowerLaw(p: 1.30)),

    // Kodak (Kodak Alaris & Eastman Kodak Technical Data Sheets)
    FilmStockPreset(name: "Kodak T-Max 100", boxISO: 100, reciprocity: .kodakTMax100),
    FilmStockPreset(name: "Kodak Ektapan 100", boxISO: 100, reciprocity: .kodakEktapan100),
    FilmStockPreset(name: "Kodak Eastman Double-X 5222", boxISO: 250, reciprocity: .kodakTriX),
    FilmStockPreset(name: "Kodak Tri-X 320", boxISO: 320, reciprocity: .kodakTriX),
    FilmStockPreset(name: "Kodak Tri-X 400", boxISO: 400, reciprocity: .kodakTriX),
    FilmStockPreset(name: "Kodak T-Max 400", boxISO: 400, reciprocity: .kodakTMax400),
    FilmStockPreset(name: "Kodak T-Max P3200", boxISO: 3200, reciprocity: .kodakTMax400),

    // Fujifilm
    FilmStockPreset(name: "Fujifilm Neopan 100 Acros II", boxISO: 100, reciprocity: .fujifilmAcrosII),

    // Foma Bohemia
    FilmStockPreset(name: "Fomapan 100 Classic", boxISO: 100, reciprocity: .fomapanClassic),
    FilmStockPreset(name: "Fomapan 200 Creative", boxISO: 200, reciprocity: .fomapan200),
    FilmStockPreset(name: "Fomapan 400 Action", boxISO: 400, reciprocity: .fomapanClassic),

    // ADOX
    FilmStockPreset(name: "ADOX HR-50", boxISO: 50, reciprocity: .adoxHR50),
    FilmStockPreset(name: "ADOX CHS 100 II", boxISO: 100, reciprocity: .adoxCHS100II),

    // Rollei
    FilmStockPreset(name: "Rollei Retro 80S", boxISO: 80, reciprocity: .rolleiRetro80S),
    FilmStockPreset(name: "Rollei RPX 100", boxISO: 100, reciprocity: .ilfordPowerLaw(p: 1.26)),
    FilmStockPreset(name: "Rollei Superpan 200", boxISO: 200, reciprocity: .rolleiRetro80S),
    FilmStockPreset(name: "Rollei RPX 400", boxISO: 400, reciprocity: .ilfordPowerLaw(p: 1.31)),
    FilmStockPreset(name: "Rollei Retro 400S", boxISO: 400, reciprocity: .rolleiRetro80S),

    // Bergger
    FilmStockPreset(name: "Bergger Pancro 400", boxISO: 400, reciprocity: .berggerPancro400)
  ]

  static func reciprocityModel(for filmName: String) -> ReciprocityModel {
    let trimmed = filmName.trimmingCharacters(in: .whitespacesAndNewlines)
    if let exact = catalog.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
      return exact.reciprocity
    }
    if let partial = catalog.first(where: { trimmed.localizedCaseInsensitiveContains($0.name) || $0.name.localizedCaseInsensitiveContains(trimmed) }) {
      return partial.reciprocity
    }
    return .none
  }
}

struct FilmStockComboBox: NSViewRepresentable {
  @Binding var selection: String
  var onPresetSelected: ((FilmStockPreset) -> Void)?

  func makeNSView(context: Context) -> NSComboBox {
    let comboBox = NSComboBox()
    comboBox.usesDataSource = false
    comboBox.completes = true
    comboBox.controlSize = .regular
    comboBox.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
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
