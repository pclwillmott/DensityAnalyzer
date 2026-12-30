// -----------------------------------------------------------------------------
// ParametersTabView.swift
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
//   26/12/2026  Paul Willmott - ParametersTabView.swift created
//   27/12/2026  Paul Willmott - Moved Enlarger Target to sidebar & added
//                               Development Time Recommendation row
//   28/12/2026  Paul Willmott - Removed Camera & Lens Exposure section (now in
//                               standalone Tools -> Create Step Wedge window)
//   30/12/2026  Paul Willmott - Added Film Batch Number & Film Expiry Date
//                               fields and renamed Apply -> Use Starting Time
//   30/12/2026  Paul Willmott - Standardized Film Strip & Wedge and Strip Label
//                               terminology
// -----------------------------------------------------------------------------

import SwiftUI

struct ParametersTabView: View {
  @Bindable var store: ProjectStore
  let project: DensityProject
  let dataset: DensityDataset

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }

  var body: some View {
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: dataset.metadata.filmStock,
      developer: dataset.metadata.developer,
      temperatureC: dataset.metadata.temperatureC,
      testedEI: dataset.metadata.testedEI
    )

    Form {
      Section("Film Strip & Wedge") {
        TextField("Strip Label", text: Binding(
          get: { dataset.title },
          set: { val in store.updateActiveDataset { $0.title = val } }
        ), prompt: Text("e.g., Strip 01 (9:30 @ 20°C)"))

        Picker("Step Wedge", selection: Binding(
          get: { dataset.wedgeMode },
          set: { newMode in
            store.updateActiveDataset { ds in
              ds.wedgeMode = newMode
              ds.exposureSettings.clampMeteredAperture(for: newMode)
            }
          }
        )) {
          ForEach(WedgeStepMode.allCases) { mode in
            Text(mode.rawValue).tag(mode)
          }
        }

        TextField("Roll / Strip ID", text: Binding(
          get: { dataset.metadata.rollNumber },
          set: { val in store.updateActiveDataset { $0.metadata.rollNumber = val } }
        ), prompt: Text("e.g., 01"))

        DatePicker("Test Date", selection: Binding(
          get: { dataset.metadata.testDate },
          set: { val in store.updateActiveDataset { $0.metadata.testDate = val } }
        ), displayedComponents: [.date])
      }

      Section("Film Stock & Speed") {
        LabeledContent("Film Stock") {
          FilmStockComboBox(selection: Binding(
            get: { dataset.metadata.filmStock },
            set: { val in store.updateActiveDataset { $0.metadata.filmStock = val } }
          )) { preset in
            store.updateActiveDataset { $0.metadata.testedEI = preset.boxISO }
          }
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        TextField("Film Batch Number", text: Binding(
          get: { dataset.metadata.filmBatchNumber },
          set: { val in store.updateActiveDataset { $0.metadata.filmBatchNumber = val } }
        ), prompt: Text("Optional (e.g., 42B109)"))

        TextField("Film Expiry Date", text: Binding(
          get: { dataset.metadata.filmExpiryDate },
          set: { val in store.updateActiveDataset { $0.metadata.filmExpiryDate = val } }
        ), prompt: Text("Optional (e.g., 2028-06)"))

        LabeledContent("Tested EI (ISO)") {
          TextField("EI", value: Binding(
            get: { dataset.metadata.testedEI },
            set: { val in store.updateActiveDataset { $0.metadata.testedEI = max(6, val) } }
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
            get: { dataset.metadata.developer },
            set: { val in store.updateActiveDataset { $0.metadata.developer = val } }
          ))
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        LabeledContent("Development Time") {
          let current = DevTimeFormatter.components(from: dataset.metadata.devTime)

          HStack(spacing: 6) {
            Picker("Minutes", selection: Binding(
              get: { current.minutes },
              set: { newMin in
                store.updateActiveDataset {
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
                store.updateActiveDataset {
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
               dataset.metadata.devTime != recommendation.formattedTime {
              Button("Use Starting Time") {
                store.updateActiveDataset {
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

        if let note = recommendation.advisoryNote {
          HStack(alignment: .top, spacing: 6) {
            Image(systemName: recommendation.hasWarning ? "exclamationmark.triangle.fill" : "info.circle")
              .font(.caption)
              .foregroundColor(recommendation.hasWarning ? .orange : .secondary)
              .padding(.top, 1)

            Text(note)
              .font(.caption)
              .foregroundColor(recommendation.hasWarning ? .orange : .secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        Picker("Solution Temperature", selection: Binding(
          get: { dataset.metadata.temperatureC },
          set: { val in store.updateActiveDataset { $0.metadata.temperatureC = val } }
        )) {
          ForEach(temperaturesC, id: \Double.self) { t in
            let cStr = t.truncatingRemainder(dividingBy: 1) == 0
              ? String(format: "%.0f°C", t)
              : String(format: "%.1f°C", t)
            Text(cStr).tag(t)
          }
        }

        Picker("Agitation Protocol", selection: Binding(
          get: { dataset.metadata.agitation },
          set: { val in store.updateActiveDataset { $0.metadata.agitation = val } }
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
}
