// -----------------------------------------------------------------------------
// ReciprocityCheatSheetView.swift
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
//   27/12/2026  Paul Willmott - ReciprocityCheatSheetView.swift created for
//                               Tools -> Reciprocity Cheat Sheet window
//   27/12/2026  Paul Willmott - Extended metered times up to 10 minutes and
//                               resized window frame to prevent clipping
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct ReciprocityRow: Identifiable {
  let id: Int
  let meteredSeconds: Double
  let meteredLabel: String
  let correctedSeconds: Double
  let correctedLabel: String
  let evGainText: String
  let note: String
}

enum ReciprocityTableBuilder {
  static let standardMeteredTimes: [(seconds: Double, label: String)] = [
    (0.5, "1/2s"),
    (1.0, "1s"),
    (2.0, "2s"),
    (4.0, "4s"),
    (8.0, "8s"),
    (10.0, "10s"),
    (15.0, "15s"),
    (20.0, "20s"),
    (30.0, "30s"),
    (45.0, "45s"),
    (60.0, "1m (60s)"),
    (90.0, "1m 30s"),
    (120.0, "2m (120s)"),
    (180.0, "3m (180s)"),
    (240.0, "4m (240s)"),
    (300.0, "5m (300s)"),
    (360.0, "6m (360s)"),
    (480.0, "8m (480s)"),
    (600.0, "10m (600s)")
  ]

  static func buildRows(model: ReciprocityModel) -> [ReciprocityRow] {
    standardMeteredTimes.enumerated().map { idx, item in
      let corr = model.correctedSeconds(forMetered: item.seconds)
      let corrLabel = ReciprocityModel.formatExposureDuration(corr)
      let ratio = corr / item.seconds
      let evGain = ratio > 1.001 ? log2(ratio) : 0.0
      let evText = evGain > 0.05 ? String(format: "+%.1f EV", evGain) : "0 EV"

      let note: String
      if evGain <= 0.05 {
        note = "No reciprocity departure"
      } else if item.seconds >= 60.0 {
        note = "Consider ~10–15% dev pull for contrast"
      } else {
        note = ""
      }

      return ReciprocityRow(
        id: idx,
        meteredSeconds: item.seconds,
        meteredLabel: item.label,
        correctedSeconds: corr,
        correctedLabel: corrLabel,
        evGainText: evText,
        note: note
      )
    }
  }
}

struct ReciprocityCheatSheetView: View {
  let initialFilmStock: String

  @State private var selectedFilmName: String = "Ilford FP4 Plus 125"
  @State private var useCustomExponent: Bool = false
  @State private var customExponent: Double = 1.30

  private var activePreset: FilmStockPreset {
    FilmStockPreset.catalog.first(where: { $0.name == selectedFilmName })
      ?? FilmStockPreset.catalog.first(where: { $0.name == "Ilford FP4 Plus 125" })!
  }

  private var activeModel: ReciprocityModel {
    useCustomExponent ? .ilfordPowerLaw(p: customExponent) : activePreset.reciprocity
  }

  private var rows: [ReciprocityRow] {
    ReciprocityTableBuilder.buildRows(model: activeModel)
  }

  var body: some View {
    VStack(spacing: 0) {
      Form {
        Section("Film Stock & Reciprocity Model") {
          Picker("Film Stock", selection: $selectedFilmName) {
            ForEach(FilmStockPreset.catalog) { preset in
              Text("\(preset.name) (ISO \(preset.boxISO))").tag(preset.name)
            }
          }
          .disabled(useCustomExponent)

          Toggle("Use Custom Schwarzschild Exponent (Tc = Tm^p)", isOn: $useCustomExponent)

          if useCustomExponent {
            LabeledContent("Custom Factor (p)") {
              HStack(spacing: 6) {
                Text(String(format: "%.2f", customExponent))
                  .monospacedDigit()
                Stepper("", value: $customExponent, in: 1.05...1.60, step: 0.01)
                  .labelsHidden()
              }
            }
          }

          Text(activeModel.formulaSummary)
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Section("Field Exposure Compensation Table") {
          Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            GridRow {
              Text("Metered (Tm)")
                .gridColumnAlignment(.trailing)
              Text("Corrected (Tc)")
                .gridColumnAlignment(.trailing)
              Text("Compensation")
                .gridColumnAlignment(.trailing)
              Text("Field Notes")
                .gridColumnAlignment(.leading)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(.secondary)

            Divider()
              .gridCellUnsizedAxes([.horizontal, .vertical])

            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
              let isAdjusted = row.evGainText != "0 EV"
              GridRow {
                Text(row.meteredLabel)
                  .font(.callout.monospacedDigit())

                Text(row.correctedLabel)
                  .font(.callout.monospacedDigit().weight(isAdjusted ? .semibold : .regular))
                  .foregroundColor(isAdjusted ? .accentColor : .primary)

                Text(row.evGainText)
                  .font(.callout.monospacedDigit())
                  .foregroundColor(isAdjusted ? .primary : .secondary)

                Text(row.note)
                  .font(.caption)
                  .foregroundColor(.secondary)
                  .lineLimit(1)
              }

              if index < rows.count - 1 {
                Divider()
                  .gridCellUnsizedAxes([.horizontal, .vertical])
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .formStyle(.grouped)
      .controlSize(.regular)

      Divider()

      HStack {
        Text("Keep in camera bag for exposures > 1s")
          .font(.caption)
          .foregroundColor(.secondary)

        Spacer()

        Button("Print Cheat Sheet…") {
          let titleName = useCustomExponent
            ? String(format: "Custom Film (p = %.2f)", customExponent)
            : activePreset.name
          ReciprocityPDFExporter.printCheatSheet(
            filmName: titleName,
            model: activeModel,
            rows: rows
          )
        }
        .buttonStyle(.borderedProminent)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 10)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(minWidth: 560, idealWidth: 580, minHeight: 760, idealHeight: 780)
    .onAppear {
      if let match = FilmStockPreset.catalog.first(where: { $0.name.caseInsensitiveCompare(initialFilmStock) == .orderedSame }) {
        selectedFilmName = match.name
      }
    }
  }
}
