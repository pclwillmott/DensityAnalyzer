// -----------------------------------------------------------------------------
// CreateStepWedgeView.swift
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
//   28/12/2026  Paul Willmott - CreateStepWedgeView.swift created as standalone
//                               Tools window replacing CameraExposureTabView;
//                               removed Notes column from schedule grid
//   28/12/2026  Paul Willmott - Added optional Batch / Sheet Label for batch
//                               step-wedge printing & Manage Lenses… shortcut
//   30/12/2026  Paul Willmott - Renamed Step-Wedge Control Sheet, added Save &
//                               Print… stub .filmstrip option, added free-form
//                               Film Batch Number and Film Expiry Date fields,
//                               added Widest/Narrowest Allowed Aperture bounds
//                               & deep-linked Manage Lenses… to active lens
//   30/12/2026  Paul Willmott - Updated FilmStripCSVManager reference
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

private struct StepWedgeToolState: Codable {
  var batchLabel: String = ""
  var filmBatchNumber: String = ""
  var filmExpiryDate: String = ""
  var wedgeMode: WedgeStepMode
  var filmStock: String
  var exposureSettings: CameraExposureSettings

  private static let storageKey = "com.densityanalyzer.stepWedgeTool.v2"

  static func load() -> StepWedgeToolState {
    if let data = UserDefaults.standard.data(forKey: storageKey),
       let decoded = try? JSONDecoder().decode(StepWedgeToolState.self, from: data) {
      return decoded
    }
    return StepWedgeToolState(
      batchLabel: "",
      filmBatchNumber: "",
      filmExpiryDate: "",
      wedgeMode: .elevenStep,
      filmStock: "Ilford FP4 Plus 125",
      exposureSettings: .default
    )
  }

  func save() {
    if let encoded = try? JSONEncoder().encode(self) {
      UserDefaults.standard.set(encoded, forKey: Self.storageKey)
    }
  }
}

struct CreateStepWedgeView: View {
  @Bindable var lensStore: LensLibraryStore
  @Environment(\.openSettings) private var openSettings

  @State private var batchLabel: String = ""
  @State private var filmBatchNumber: String = ""
  @State private var filmExpiryDate: String = ""
  @State private var wedgeMode: WedgeStepMode = .elevenStep
  @State private var filmStock: String = "Ilford FP4 Plus 125"
  @State private var settings: CameraExposureSettings = .default
  @State private var hasLoaded: Bool = false

  private var resolvedSettings: CameraExposureSettings {
    var resolved = settings
    if let liveLens = lensStore.lenses.first(where: { $0.id == resolved.lensID }) {
      resolved.apply(lens: liveLens, wedgeMode: wedgeMode)
    }
    return resolved
  }

  private var selectedFilmPreset: FilmStockPreset {
    FilmStockPreset.catalog.first(where: { $0.name == filmStock })
      ?? FilmStockPreset.catalog.first(where: { $0.name == "Ilford FP4 Plus 125" })
      ?? FilmStockPreset.catalog[0]
  }

  var body: some View {
    let activeLens = resolvedSettings.effectiveLensProfile
    let lensSupportedStops = activeLens.availableApertures(allowHalfStops: wedgeMode == .twentyOneStep)
    let availableStops = resolvedSettings.validApertures(for: wedgeMode)
    let validShutters = resolvedSettings.validShutters
    let exposureSteps = StepWedgeCalculator.generate(
      wedgeMode: wedgeMode,
      settings: resolvedSettings,
      filmStock: filmStock
    )

    VStack(spacing: 0) {
      Form {
        Section("Step Wedge & Film") {
          TextField("Batch / Sheet Label", text: Binding(
            get: { batchLabel },
            set: { newLabel in
              batchLabel = newLabel
              persistState()
            }
          ), prompt: Text("Optional (e.g., Roll #3 or Holder A/B)"))

          Picker("Step Wedge", selection: Binding(
            get: { wedgeMode },
            set: { newMode in
              wedgeMode = newMode
              settings.clampMeteredAperture(for: newMode)
              persistState()
            }
          )) {
            ForEach(WedgeStepMode.allCases) { mode in
              Text(mode.rawValue).tag(mode)
            }
          }

          Picker("Film Stock", selection: Binding(
            get: { selectedFilmPreset.name },
            set: { newStock in
              filmStock = newStock
              persistState()
            }
          )) {
            ForEach(FilmStockPreset.catalog) { preset in
              Text("\(preset.name) (ISO \(preset.boxISO))").tag(preset.name)
            }
          }

          TextField("Film Batch Number", text: Binding(
            get: { filmBatchNumber },
            set: { newBatch in
              filmBatchNumber = newBatch
              persistState()
            }
          ), prompt: Text("Optional (e.g., 42B109)"))

          TextField("Film Expiry Date", text: Binding(
            get: { filmExpiryDate },
            set: { newExpiry in
              filmExpiryDate = newExpiry
              persistState()
            }
          ), prompt: Text("Optional (e.g., 2028-06)"))
        }

        Section("Camera & Lens") {
          Picker("Lens Profile", selection: Binding(
            get: { activeLens.id },
            set: { newID in
              if let chosen = lensStore.lenses.first(where: { $0.id == newID }) {
                settings.apply(lens: chosen, wedgeMode: wedgeMode)
                persistState()
              }
            }
          )) {
            ForEach(lensStore.lenses) { lens in
              Text(lens.name).tag(lens.id)
            }
            if !lensStore.lenses.contains(where: { $0.id == activeLens.id }) {
              Text(activeLens.name).tag(activeLens.id)
            }
          }

          HStack {
            Text("Lens Physical Range: \(activeLens.widestAperture.label) – \(activeLens.narrowestAperture.label)")
              .font(.caption)
              .foregroundColor(.secondary)
            Spacer()
            Button("Manage Lenses…") {
              lensStore.pendingSettingsLensID = activeLens.id
              openSettings()
            }
            .controlSize(.small)
          }
        }

        Section("Metered Zone V (0 EV)") {
          Picker("Metered Aperture", selection: Binding(
            get: {
              availableStops.contains(resolvedSettings.meteredAperture)
                ? resolvedSettings.meteredAperture
                : (availableStops.first ?? .f8)
            },
            set: { val in
              settings.meteredAperture = val
              persistState()
            }
          )) {
            ForEach(availableStops) { stop in
              Text(stop.label).tag(stop)
            }
          }

          Picker("Metered Shutter", selection: Binding(
            get: {
              validShutters.contains(resolvedSettings.meteredShutter)
                ? resolvedSettings.meteredShutter
                : (validShutters.last ?? .s1_30)
            },
            set: { val in
              settings.meteredShutter = val
              persistState()
            }
          )) {
            ForEach(validShutters) { speed in
              Text(speed.label).tag(speed)
            }
          }
        }
        Section("Test Exposure Limits & Blank Frames") {
          Picker("Widest Allowed Aperture", selection: Binding(
            get: {
              lensSupportedStops.contains(resolvedSettings.widestAllowedAperture)
                ? resolvedSettings.widestAllowedAperture
                : (lensSupportedStops.first ?? .f2_8)
            },
            set: { newWide in
              settings.widestAllowedAperture = newWide
              if settings.narrowestAllowedAperture.rawValue < newWide.rawValue {
                settings.narrowestAllowedAperture = newWide
              }
              settings.clampMeteredAperture(for: wedgeMode)
              persistState()
            }
          )) {
            ForEach(lensSupportedStops) { stop in
              Text(stop.label).tag(stop)
            }
          }

          Picker("Narrowest Allowed Aperture", selection: Binding(
            get: {
              lensSupportedStops.contains(resolvedSettings.narrowestAllowedAperture)
                ? resolvedSettings.narrowestAllowedAperture
                : (lensSupportedStops.last ?? .f22)
            },
            set: { newNarrow in
              settings.narrowestAllowedAperture = newNarrow
              if settings.widestAllowedAperture.rawValue > newNarrow.rawValue {
                settings.widestAllowedAperture = newNarrow
              }
              settings.clampMeteredAperture(for: wedgeMode)
              persistState()
            }
          )) {
            ForEach(lensSupportedStops) { stop in
              Text(stop.label).tag(stop)
            }
          }

          Picker("Slowest Allowed Shutter", selection: Binding(
            get: { resolvedSettings.slowestShutter },
            set: { newSlow in
              settings.slowestShutter = newSlow
              if settings.fastestShutter.rawValue < newSlow.rawValue {
                settings.fastestShutter = newSlow
              }
              persistState()
            }
          )) {
            ForEach(ShutterSpeed.allCases) { speed in
              Text(speed.label).tag(speed)
            }
          }

          Picker("Fastest Allowed Shutter", selection: Binding(
            get: { resolvedSettings.fastestShutter },
            set: { newFast in
              settings.fastestShutter = newFast
              if settings.slowestShutter.rawValue > newFast.rawValue {
                settings.slowestShutter = newFast
              }
              persistState()
            }
          )) {
            ForEach(ShutterSpeed.allCases) { speed in
              Text(speed.label).tag(speed)
            }
          }

          Picker("Base + Fog Blank Frames", selection: Binding(
            get: { min(10, max(0, resolvedSettings.blankFrames)) },
            set: { val in
              settings.blankFrames = val
              persistState()
            }
          )) {
            ForEach(0...10, id: \.self) { count in
              if count == 0 {
                Text("None").tag(0)
              } else {
                Text(count == 1 ? "1 frame" : "\(count) frames").tag(count)
              }
            }
          }
        }

        Section("Step-Wedge Exposure Schedule") {
          Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
            GridRow {
              Text("Frame")
              Text("EV / Zone")
              Text("Aperture")
              Text("Shutter")
                .gridColumnAlignment(.leading)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(.secondary)

            Divider()
              .gridCellUnsizedAxes([.horizontal, .vertical])

            ForEach(Array(exposureSteps.enumerated()), id: \.element.id) { index, step in
              let isZoneV = step.ev == 0
              GridRow {
                Text(step.frame)
                  .font(.callout.monospacedDigit().weight(isZoneV ? .semibold : .regular))

                Text(step.evDisplay)
                  .font(.callout.monospacedDigit().weight(isZoneV ? .semibold : .regular))
                  .foregroundColor(isZoneV ? .accentColor : .primary)

                Text(step.aperture)
                  .font(.callout.monospacedDigit().weight(isZoneV ? .semibold : .regular))
                  .foregroundColor(step.isClamped ? .orange : .primary)

                Text(step.shutterSpeed)
                  .font(.callout.monospacedDigit().weight(isZoneV ? .semibold : .regular))
                  .foregroundColor(step.isClamped ? .orange : .primary)
              }

              if index < exposureSteps.count - 1 {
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
        Spacer()

        Button("Print Step Wedge…") {
          handleSaveAndPrint(exposureSteps: exposureSteps)
        }
        .buttonStyle(.borderedProminent)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 10)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(minWidth: 540, idealWidth: 580, minHeight: 820, idealHeight: 870)
    .onAppear {
      if !hasLoaded {
        let saved = StepWedgeToolState.load()
        batchLabel = saved.batchLabel
        filmBatchNumber = saved.filmBatchNumber
        filmExpiryDate = saved.filmExpiryDate
        wedgeMode = saved.wedgeMode
        filmStock = saved.filmStock
        settings = saved.exposureSettings
        hasLoaded = true
      }
    }
  }

  private func handleSaveAndPrint(exposureSteps: [ExposureStep]) {
    let trimmedBatch = batchLabel.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedFilmBatch = filmBatchNumber.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedExpiry = filmExpiryDate.trimmingCharacters(in: .whitespacesAndNewlines)

    let sheetTitle = trimmedBatch.isEmpty
      ? "Step-Wedge Control Sheet"
      : "Step-Wedge Control Sheet — \(trimmedBatch)"

    let alert = NSAlert()
    alert.messageText = "Save Stub .filmstrip File?"
    alert.informativeText = "Would you like to save a pre-filled .filmstrip template for this step wedge before printing the Step-Wedge Control Sheet?"
    alert.addButton(withTitle: "Save & Print…")
    alert.addButton(withTitle: "Print Only")
    alert.addButton(withTitle: "Cancel")
    alert.alertStyle = .informational

    let response = alert.runModal()
    if response == .alertThirdButtonReturn {
      return
    }

    if response == .alertFirstButtonReturn {
      let saved = FilmStripCSVManager.exportStubFilmStrip(
        mode: wedgeMode,
        rollNumber: trimmedBatch.isEmpty ? "01" : trimmedBatch,
        filmStock: selectedFilmPreset.name,
        filmBatchNumber: trimmedFilmBatch,
        filmExpiryDate: trimmedExpiry,
        testedEI: selectedFilmPreset.boxISO
      )
      guard saved else { return }
    }

    StepWedgePDFExporter.printSheet(
      steps: exposureSteps,
      filmStock: selectedFilmPreset.name,
      boxISO: selectedFilmPreset.boxISO,
      filmBatchNumber: trimmedFilmBatch,
      filmExpiryDate: trimmedExpiry,
      lensName: resolvedSettings.lensName,
      title: sheetTitle
    )
  }

  private func persistState() {
    StepWedgeToolState(
      batchLabel: batchLabel,
      filmBatchNumber: filmBatchNumber,
      filmExpiryDate: filmExpiryDate,
      wedgeMode: wedgeMode,
      filmStock: filmStock,
      exposureSettings: settings
    ).save()
  }
}
