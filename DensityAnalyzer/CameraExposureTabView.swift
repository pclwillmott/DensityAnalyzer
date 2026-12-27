// -----------------------------------------------------------------------------
// CameraExposureTabView.swift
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
//   27/12/2026  Paul Willmott - CameraExposureTabView.swift extracted from
//                               ContentView.swift & formatted with 2-space indent
//   27/12/2026  Paul Willmott - Compact schedule Grid card & reciprocity-adjusted
//                               shutter display
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct CameraExposureTabView: View {
  @Bindable var store: ProjectStore
  @Bindable var lensStore: LensLibraryStore
  let dataset: DensityDataset
  let resolvedSettings: CameraExposureSettings

  var body: some View {
    let activeLens = resolvedSettings.effectiveLensProfile
    let availableStops = activeLens.availableApertures(allowHalfStops: dataset.wedgeMode == .twentyOneStep)
    let validShutters = resolvedSettings.validShutters
    let exposureSteps = StepWedgeCalculator.generate(
      wedgeMode: dataset.wedgeMode,
      settings: resolvedSettings,
      filmStock: dataset.metadata.filmStock
    )

    VStack(spacing: 0) {
      Form {
        Section("Camera & Lens") {
          Picker("Lens Profile", selection: Binding(
            get: { activeLens.id },
            set: { newID in
              if let chosen = lensStore.lenses.first(where: { $0.id == newID }) {
                store.updateActiveDataset {
                  $0.exposureSettings.apply(lens: chosen, wedgeMode: dataset.wedgeMode)
                }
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
        }

        Section("Metered Zone V (0 EV)") {
          Picker("Metered Aperture", selection: Binding(
            get: {
              availableStops.contains(resolvedSettings.meteredAperture)
                ? resolvedSettings.meteredAperture
                : (availableStops.first ?? .f8)
            },
            set: { val in
              store.updateActiveDataset { $0.exposureSettings.meteredAperture = val }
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
              store.updateActiveDataset { $0.exposureSettings.meteredShutter = val }
            }
          )) {
            ForEach(validShutters) { speed in
              Text(speed.label).tag(speed)
            }
          }
        }

        Section("Test Shutter Limits & Blank Frames") {
          Picker("Slowest Allowed Shutter", selection: Binding(
            get: { resolvedSettings.slowestShutter },
            set: { newSlow in
              store.updateActiveDataset { ds in
                ds.exposureSettings.slowestShutter = newSlow
                if ds.exposureSettings.fastestShutter.rawValue < newSlow.rawValue {
                  ds.exposureSettings.fastestShutter = newSlow
                }
              }
            }
          )) {
            ForEach(ShutterSpeed.allCases) { speed in
              Text(speed.label).tag(speed)
            }
          }

          Picker("Fastest Allowed Shutter", selection: Binding(
            get: { resolvedSettings.fastestShutter },
            set: { newFast in
              store.updateActiveDataset { ds in
                ds.exposureSettings.fastestShutter = newFast
                if ds.exposureSettings.slowestShutter.rawValue > newFast.rawValue {
                  ds.exposureSettings.slowestShutter = newFast
                }
              }
            }
          )) {
            ForEach(ShutterSpeed.allCases) { speed in
              Text(speed.label).tag(speed)
            }
          }

          LabeledContent("Base + Fog Blank Frames") {
            HStack(spacing: 6) {
              Text("\(resolvedSettings.blankFrames)")
                .monospacedDigit()
              Stepper("", value: Binding(
                get: { resolvedSettings.blankFrames },
                set: { val in store.updateActiveDataset { $0.exposureSettings.blankFrames = val } }
              ), in: 0...4)
              .labelsHidden()
            }
          }
        }

        Section("Step-Wedge Exposure Schedule") {
          Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            GridRow {
              Text("Frame")
              Text("EV / Zone")
              Text("Aperture")
              Text("Shutter")
              Text("Notes")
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

                Text(step.note)
                  .font(.caption)
                  .foregroundColor(step.isClamped ? .orange : .secondary)
                  .lineLimit(1)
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

      HStack(spacing: 8) {
        Text("\(exposureSteps.count) exposures")
          .font(.caption)
          .foregroundColor(.secondary)

        Spacer()
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
    }
  }
}
