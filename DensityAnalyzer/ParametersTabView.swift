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
//   27/12/2026  Paul Willmott - ParametersTabView.swift created with adaptive
//                               task controls & 2-space indentation
//   27/12/2026  Paul Willmott - Added Recommended Development Time, streamlined
//                               Develop Negative mode & Development Assistant button
//   28/12/2026  Paul Willmott - Restricted Darkroom Timer section to
//                               developNegative project type only
// -----------------------------------------------------------------------------

import SwiftUI

struct ParametersTabView: View {
  @Bindable var store: ProjectStore
  let project: DensityProject
  let dataset: DensityDataset
  @Environment(\.openWindow) private var openWindow

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }

  var body: some View {
    let isSensitometric = project.calibrationTask.isSensitometric
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: dataset.metadata.filmStock,
      developer: dataset.metadata.developer,
      temperatureC: dataset.metadata.temperatureC,
      testedEI: dataset.metadata.testedEI
    )

    Form {
      Section(isSensitometric ? "Dataset & Wedge" : "Roll Identification") {
        TextField(isSensitometric ? "Dataset Label" : "Roll Label", text: Binding(
          get: { dataset.title },
          set: { val in store.updateActiveDataset { $0.title = val } }
        ))

        TextField(isSensitometric ? "Roll / Strip No." : "Roll Number", text: Binding(
          get: { dataset.metadata.rollNumber },
          set: { val in store.updateActiveDataset { $0.metadata.rollNumber = val } }
        ))

        DatePicker(isSensitometric ? "Test Date" : "Development Date", selection: Binding(
          get: { dataset.metadata.testDate },
          set: { val in store.updateActiveDataset { $0.metadata.testDate = val } }
        ), displayedComponents: .date)

        if isSensitometric {
          Picker("Step Wedge", selection: Binding(
            get: { dataset.wedgeMode },
            set: { val in
              store.updateActiveDataset {
                $0.wedgeMode = val
                $0.exposureSettings.clampMeteredAperture(for: val)
              }
            }
          )) {
            ForEach(WedgeStepMode.allCases) { m in
              Text(m.rawValue).tag(m)
            }
          }
        }
      }

      Section("Film & Exposure") {
        LabeledContent("Film Stock") {
          FilmStockComboBox(selection: Binding(
            get: { dataset.metadata.filmStock },
            set: { val in store.updateActiveDataset { $0.metadata.filmStock = val } }
          )) { preset in
            store.updateActiveDataset { $0.metadata.testedEI = preset.boxISO }
          }
          .frame(width: 220)
        }

        TextField(
          project.calibrationTask == .isoFilmSpeed ? "Metered Reference EI" : (isSensitometric ? "Tested EI" : "Rated EI"),
          value: Binding(
            get: { dataset.metadata.testedEI },
            set: { val in store.updateActiveDataset { $0.metadata.testedEI = val } }
          ),
          format: .number
        )
        .monospacedDigit()
      }

      Section(developmentSectionTitle) {
        LabeledContent("Developer") {
          DeveloperComboBox(selection: Binding(
            get: { dataset.metadata.developer },
            set: { val in store.updateActiveDataset { $0.metadata.developer = val } }
          ))
          .frame(width: 220)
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
              ForEach(0..<60, id: \.self) { m in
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
              ForEach(0..<60, id: \.self) { s in
                Text(String(format: "%02d sec", s)).tag(s)
              }
            }
            .labelsHidden()
            .frame(width: 88)
          }
        }
        LabeledContent("Recommended Development Time") {
          HStack(spacing: 8) {
            Text(recommendation.formattedTime)
              .font(.body.monospacedDigit().weight(.semibold))
              .foregroundColor(recommendation.hasWarning ? .orange : .primary)

            Text(recommendation.provenanceTag)
              .font(.caption)
              .foregroundColor(.secondary)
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
          ForEach(temperaturesC, id: \.self) { t in
            let cStr = t.truncatingRemainder(dividingBy: 1) == 0
              ? String(format: "%.0f°C", t)
              : String(format: "%.1f°C", t)
            Text(cStr).tag(t)
          }
        }

        Picker("Agitation", selection: Binding(
          get: { dataset.metadata.agitation },
          set: { val in store.updateActiveDataset { $0.metadata.agitation = val } }
        )) {
          ForEach(AgitationProtocol.allCases) { protocolItem in
            Text(protocolItem.rawValue).tag(protocolItem)
          }
        }

        taskSpecificTargetControls
      }

      if project.calibrationTask == .developNegative {
        Section("Darkroom Timer") {
          HStack(spacing: 12) {
            Button {
              openWindow(id: "dev-assistant")
            } label: {
              Label("Open Development Assistant…", systemImage: "timer")
            }
            .buttonStyle(.borderedProminent)

            Button {
              openWindow(id: "workflow-editor")
            } label: {
              Label("Workflow Setup…", systemImage: "list.bullet.rectangle")
            }
          }
        }
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
  }

  private var developmentSectionTitle: String {
    switch project.calibrationTask {
    case .developNegative:
      return "Development Parameters"
    case .kodakContrastIndex:
      return "Development & Kodak Contrast Index Target"
    case .ilfordAverageGradient:
      return "Development & Ilford Ḡ Target"
    case .temperatureConstantK:
      return "Development & Temperature Conditions"
    case .isoFilmSpeed:
      return "Development & ISO 6:1993 Conditions"
    }
  }

  @ViewBuilder
  private var taskSpecificTargetControls: some View {
    switch project.calibrationTask {
    case .developNegative:
      EmptyView()

    case .kodakContrastIndex:
      Picker("Project Enlarger Target", selection: Binding(
        get: { project.enlargerTarget },
        set: { val in
          store.updateProject { $0.enlargerTarget = val }
        }
      )) {
        ForEach(EnlargerTarget.allCases) { target in
          Text(target.rawValue).tag(target)
        }
      }

    case .ilfordAverageGradient:
      Picker("Project Ilford Ḡ Target", selection: Binding(
        get: { project.ilfordGBarTarget },
        set: { val in
          store.updateProject { $0.ilfordGBarTarget = val }
        }
      )) {
        ForEach(IlfordGBarTarget.allCases) { target in
          Text(target.rawValue).tag(target)
        }
      }

    case .temperatureConstantK:
      Picker("Baseline Reference Temp", selection: Binding(
        get: { project.referenceTempC },
        set: { val in
          store.updateProject { $0.referenceTempC = val }
        }
      )) {
        ForEach(temperaturesC, id: \.self) { t in
          let cStr = t.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f°C", t)
            : String(format: "%.1f°C", t)
          Text(cStr).tag(t)
        }
      }

      Text("Tip: Check 2+ datasets with identical contrast (C.I. or Ḡ) developed at different temperatures (18°C–24°C recommended) to solve k.")
        .font(.caption)
        .foregroundColor(.secondary)

    case .isoFilmSpeed:
      Text("ISO 6:1993 Method: Point m at Base+Fog + 0.10; Point n at +1.30 log E. Check multiple development times to interpolate ΔD = 0.80 (Annex A).")
        .font(.caption)
        .foregroundColor(.secondary)
    }
  }
}
