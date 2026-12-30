// -----------------------------------------------------------------------------
// FilmStripEditorView.swift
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
//   30/12/2026  Paul Willmott - FilmStripEditorView.swift created to allow
//                               opening, inspecting, editing & saving
//                               standalone .filmstrip files
//   30/12/2026  Paul Willmott - Standardized Datasheet Starting Time & Use
//                               Starting Time button to match workspace and
//                               updated RecommendedDevTimeResult type name
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct FilmStripEditorView: View {
  @Bindable var store: ProjectStore
  let strip: DensityDataset

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }
  @FocusState private var focusedRowID: Int?

  var body: some View {
    let computed = DensityAnalyzerEngine.analyze(
      mode: strip.wedgeMode,
      basePlusFogText: strip.basePlusFog,
      rawInputs: strip.rawInputs,
      testedEI: strip.metadata.testedEI
    )
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: strip.metadata.filmStock,
      developer: strip.metadata.developer,
      temperatureC: strip.metadata.temperatureC,
      testedEI: strip.metadata.testedEI
    )

    VStack(spacing: 0) {
      topActionBar
      Divider()

      HSplitView {
        stripParametersForm(recommendation: recommendation)
          .frame(minWidth: 420, idealWidth: 480, maxWidth: 620)

        stripDensityTable(rows: computed.rows, analysis: computed.result)
          .frame(minWidth: 420, idealWidth: 520, maxWidth: .infinity)
      }
    }
  }

  private var topActionBar: some View {
    HStack(spacing: 10) {
      Label("Film Strip", systemImage: "film")
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.orange.opacity(0.16))
        .foregroundColor(.orange)
        .cornerRadius(5)

      Text(strip.displayTitle)
        .font(.headline)
        .lineLimit(1)

      Text("•  \(strip.metadata.formattedSummary)")
        .font(.subheadline)
        .foregroundColor(.secondary)
        .lineLimit(1)

      if store.hasUnsavedChanges {
        Text("Edited")
          .font(.caption)
          .foregroundColor(.orange)
      }

      Spacer(minLength: 0)

      Button {
        store.promoteFilmStripToProject()
      } label: {
        Label("Open in Calibration Project…", systemImage: "chart.xyaxis.line")
          .font(.caption.weight(.semibold))
      }
      .buttonStyle(.borderedProminent)
      .help("Create a Calibration Project containing this film strip for curve plotting and regression")
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
  }

  private func stripParametersForm(recommendation: RecommendedDevTimeResult) -> some View {
    Form {
      Section("Strip Identification & Wedge") {
        TextField("Roll / Strip ID", text: Binding(
          get: { strip.metadata.rollNumber },
          set: { val in store.updateFilmStrip { $0.metadata.rollNumber = val } }
        ), prompt: Text("e.g., 01"))

        DatePicker("Test Date", selection: Binding(
          get: { strip.metadata.testDate },
          set: { val in store.updateFilmStrip { $0.metadata.testDate = val } }
        ), displayedComponents: [.date])

        Picker("Step Wedge", selection: Binding(
          get: { strip.wedgeMode },
          set: { newMode in
            store.updateFilmStrip { $0.wedgeMode = newMode }
          }
        )) {
          ForEach(WedgeStepMode.allCases) { mode in
            Text(mode.rawValue).tag(mode)
          }
        }
      }

      Section("Film Stock & Batch") {
        LabeledContent("Film Stock") {
          FilmStockComboBox(selection: Binding(
            get: { strip.metadata.filmStock },
            set: { val in store.updateFilmStrip { $0.metadata.filmStock = val } }
          )) { preset in
            store.updateFilmStrip { $0.metadata.testedEI = preset.boxISO }
          }
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        TextField("Film Batch Number", text: Binding(
          get: { strip.metadata.filmBatchNumber },
          set: { val in store.updateFilmStrip { $0.metadata.filmBatchNumber = val } }
        ), prompt: Text("Optional (e.g., 42B109)"))

        TextField("Film Expiry Date", text: Binding(
          get: { strip.metadata.filmExpiryDate },
          set: { val in store.updateFilmStrip { $0.metadata.filmExpiryDate = val } }
        ), prompt: Text("Optional (e.g., 2028-06)"))

        LabeledContent("Tested EI (ISO)") {
          TextField("EI", value: Binding(
            get: { strip.metadata.testedEI },
            set: { val in store.updateFilmStrip { $0.metadata.testedEI = max(6, val) } }
          ), format: .number)
          .labelsHidden()
          .textFieldStyle(.roundedBorder)
          .monospacedDigit()
          .frame(width: 95)
        }
      }

      Section("Development Chemistry & Time") {
        LabeledContent("Developer & Dilution") {
          DeveloperComboBox(selection: Binding(
            get: { strip.metadata.developer },
            set: { val in store.updateFilmStrip { $0.metadata.developer = val } }
          ))
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        LabeledContent("Development Time") {
          let current = DevTimeFormatter.components(from: strip.metadata.devTime)

          HStack(spacing: 6) {
            Picker("Minutes", selection: Binding(
              get: { current.minutes },
              set: { newMin in
                store.updateFilmStrip {
                  $0.metadata.devTime = DevTimeFormatter.format(minutes: newMin, seconds: current.seconds)
                }
              }
            )) {
              ForEach(0..<60, id: \Int.self) { m in
                Text(String(format: "%02d min", m)).tag(m)
              }
            }
            .labelsHidden()
            .frame(width: 88)

            Text(":")
              .font(.body.monospacedDigit().weight(.semibold))
              .foregroundColor(.secondary)

            Picker("Seconds", selection: Binding(
              get: { current.seconds },
              set: { newSec in
                store.updateFilmStrip {
                  $0.metadata.devTime = DevTimeFormatter.format(minutes: current.minutes, seconds: newSec)
                }
              }
            )) {
              ForEach(0..<60, id: \Int.self) { s in
                Text(String(format: "%02d sec", s)).tag(s)
              }
            }
            .labelsHidden()
            .frame(width: 88)
          }
        }

        LabeledContent("Datasheet Starting Time") {
          HStack(spacing: 8) {
            Text(recommendation.formattedTime)
              .font(.body.monospacedDigit().weight(.semibold))
              .foregroundColor(recommendation.hasWarning ? .orange : .primary)

            if DevTimeFormatter.parseMinutes(from: recommendation.formattedTime) != nil,
               !recommendation.formattedTime.contains("+"),
               strip.metadata.devTime != recommendation.formattedTime {
              Button("Use Starting Time") {
                store.updateFilmStrip {
                  $0.metadata.devTime = recommendation.formattedTime
                }
              }
              .controlSize(.small)
              .help("Set Development Time to the temperature-compensated manufacturer datasheet starting point")
            }

            Text(recommendation.provenanceTag)
              .font(.caption)
              .foregroundColor(.secondary)
              .lineLimit(1)
          }
        }

        Picker("Solution Temperature", selection: Binding(
          get: { strip.metadata.temperatureC },
          set: { val in store.updateFilmStrip { $0.metadata.temperatureC = val } }
        )) {
          ForEach(temperaturesC, id: \Double.self) { t in
            let cStr = t.truncatingRemainder(dividingBy: 1) == 0
              ? String(format: "%.0f°C", t)
              : String(format: "%.1f°C", t)
            Text(cStr).tag(t)
          }
        }

        Picker("Agitation Protocol", selection: Binding(
          get: { strip.metadata.agitation },
          set: { val in store.updateFilmStrip { $0.metadata.agitation = val } }
        )) {
          ForEach(AgitationProtocol.allCases) { protocolItem in
            Text(protocolItem.rawValue).tag(protocolItem)
          }
        }
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
  }

  private func stripDensityTable(rows: [ZoneDensityRow], analysis: CurveAnalysisResult) -> some View {
    VStack(spacing: 0) {
      HStack {
        Text("Transmission Density Readings")
          .font(.headline)

        Spacer()

        if let ci = analysis.contrastIndexData?.contrastIndex {
          Text(String(format: "C.I. %.2f", ci))
            .font(.caption.monospacedDigit().weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.accentColor.opacity(0.14))
            .foregroundColor(.accentColor)
            .cornerRadius(4)
        }

        if let gBar = analysis.ilfordGBar {
          Text(String(format: "Ḡ %.2f", gBar))
            .font(.caption.monospacedDigit().weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.teal.opacity(0.14))
            .foregroundColor(.teal)
            .cornerRadius(4)
        }

        Button("Clear Readings") {
          store.updateFilmStrip {
            $0.basePlusFog = ""
            $0.rawInputs = [:]
          }
        }
        .controlSize(.small)

        Button("Export Copy…") {
          FilmStripCSVManager.exportCSV(
            mode: strip.wedgeMode,
            metadata: strip.metadata,
            basePlusFog: strip.basePlusFog,
            rows: rows,
            analysis: analysis
          )
        }
        .controlSize(.small)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      HStack {
        Text("Step / Zone").frame(width: 135, alignment: .leading)
        Text("Rel. log E").frame(width: 75, alignment: .trailing)
        Text("Raw D").frame(width: 90, alignment: .trailing)
        Text("Net D").frame(width: 75, alignment: .trailing)
        Spacer()
      }
      .font(.caption.weight(.semibold))
      .foregroundColor(.secondary)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(rows) { row in
            HStack {
              Text(row.stepLabel)
                .font(.callout.monospacedDigit())
                .fontWeight(row.isBasePlusFog ? .semibold : .regular)
                .frame(width: 135, alignment: .leading)

              Text(row.isBasePlusFog ? "—" : String(format: "%.2f", row.logE))
                .font(.callout.monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: 75, alignment: .trailing)

              TextField("0.00", text: Binding(
                get: {
                  row.isBasePlusFog ? strip.basePlusFog : (strip.rawInputs[row.id] ?? "")
                },
                set: { newVal in
                  store.updateFilmStrip { ds in
                    if row.isBasePlusFog {
                      ds.basePlusFog = newVal
                    } else {
                      ds.rawInputs[row.id] = newVal
                    }
                  }
                }
              ))
              .textFieldStyle(.roundedBorder)
              .multilineTextAlignment(.trailing)
              .font(.callout.monospacedDigit())
              .frame(width: 90)
              .focused($focusedRowID, equals: row.id)
              .onSubmit {
                if row.id == -1 {
                  focusedRowID = 0
                } else if row.id + 1 < strip.wedgeMode.stepCount {
                  focusedRowID = row.id + 1
                } else {
                  focusedRowID = nil
                }
              }

              Text(row.netDensity != nil ? String(format: "%.2f", row.netDensity!) : "—")
                .font(.callout.monospacedDigit())
                .fontWeight(.medium)
                .foregroundColor(row.isBasePlusFog ? .secondary : .primary)
                .frame(width: 75, alignment: .trailing)

              Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(
              row.isBasePlusFog
                ? Color.accentColor.opacity(0.08)
                : (row.id % 2 == 0 ? Color.clear : Color.gray.opacity(0.04))
            )
          }
        }
      }
    }
  }
}

