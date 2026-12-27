// -----------------------------------------------------------------------------
// NewProjectAssistantView.swift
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
//   27/12/2026  Paul Willmott - NewProjectAssistantView.swift created to guide
//                               project type selection before project creation
// -----------------------------------------------------------------------------

import SwiftUI

struct NewProjectConfiguration {
  var projectName: String
  var task: CalibrationTask
  var filmStock: String
  var testedEI: Int
  var developer: String
  var temperatureC: Double
  var agitation: AgitationProtocol
  var wedgeMode: WedgeStepMode
  var enlargerTarget: EnlargerTarget
  var ilfordGBarTarget: IlfordGBarTarget
}

struct NewProjectAssistantView: View {
  @Bindable var store: ProjectStore
  @Environment(\.dismiss) private var dismiss

  @State private var selectedTask: CalibrationTask = .developNegative
  @State private var projectName: String = CalibrationTask.developNegative.defaultProjectName
  @State private var hasEditedName: Bool = false

  @State private var filmStock: String = "Ilford FP4 Plus 125"
  @State private var testedEI: Int = 125
  @State private var developer: String = "Ilford ID-11 (1+1)"
  @State private var temperatureC: Double = 20.0
  @State private var agitation: AgitationProtocol = .ilfordStandard
  @State private var wedgeMode: WedgeStepMode = .elevenStep
  @State private var enlargerTarget: EnlargerTarget = .diffusion
  @State private var ilfordGBarTarget: IlfordGBarTarget = .diffusion

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }

  var body: some View {
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: filmStock,
      developer: developer,
      temperatureC: temperatureC,
      testedEI: testedEI
    )

    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image(systemName: selectedTask.systemImage)
          .font(.system(size: 26, weight: .medium))
          .foregroundColor(.accentColor)
          .frame(width: 36, height: 36)

        VStack(alignment: .leading, spacing: 2) {
          Text("New Project Assistant")
            .font(.title3.bold())
          Text("Choose the project type so the workspace shows only relevant tools and fields.")
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Spacer()
      }
      .padding(.horizontal, 18)
      .padding(.vertical, 14)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      Form {
        Section("1. Choose Project Type") {
          ForEach(CalibrationTask.allCases) { task in
            let isSelected = selectedTask == task
            HStack(spacing: 10) {
              Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundColor(isSelected ? .accentColor : .secondary)

              Image(systemName: task.systemImage)
                .foregroundColor(isSelected ? .accentColor : .secondary)
                .frame(width: 18)

              VStack(alignment: .leading, spacing: 2) {
                Text(task.menuTitle)
                  .font(.body.weight(isSelected ? .semibold : .regular))
                Text(task.subtitle)
                  .font(.caption)
                  .foregroundColor(.secondary)
              }

              Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
            .onTapGesture {
              selectedTask = task
              if !hasEditedName {
                projectName = task.defaultProjectName
              }
            }
          }
        }

        Section("2. Project & Initial Roll Details") {
          TextField("Project Name", text: Binding(
            get: { projectName },
            set: { newVal in
              projectName = newVal
              hasEditedName = true
            }
          ))

          LabeledContent("Film Stock") {
            FilmStockComboBox(selection: $filmStock) { preset in
              testedEI = preset.boxISO
            }
            .frame(width: 230)
          }

          TextField(
            selectedTask == .isoFilmSpeed ? "Metered Reference EI" : "Rated / Tested EI",
            value: $testedEI,
            format: .number
          )
          .monospacedDigit()

          LabeledContent("Developer") {
            DeveloperComboBox(selection: $developer)
              .frame(width: 230)
          }

          Picker("Solution Temperature", selection: $temperatureC) {
            ForEach(temperaturesC, id: \.self) { t in
              let cStr = t.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f°C", t)
                : String(format: "%.1f°C", t)
              Text(cStr).tag(t)
            }
          }

          Picker("Agitation", selection: $agitation) {
            ForEach(AgitationProtocol.allCases) { item in
              Text(item.rawValue).tag(item)
            }
          }

          LabeledContent("Starting Dev Time") {
            HStack(spacing: 6) {
              Text(recommendation.formattedTime)
                .font(.body.monospacedDigit().weight(.semibold))
              Text(recommendation.provenanceTag)
                .font(.caption)
                .foregroundColor(.secondary)
            }
          }
        }

        if selectedTask.isSensitometric {
          Section("3. Sensitometry Options") {
            Picker("Step Wedge", selection: $wedgeMode) {
              ForEach(WedgeStepMode.allCases) { mode in
                Text(mode.rawValue).tag(mode)
              }
            }

            if selectedTask == .kodakContrastIndex {
              Picker("Enlarger Target", selection: $enlargerTarget) {
                ForEach(EnlargerTarget.allCases) { target in
                  Text(target.rawValue).tag(target)
                }
              }
            } else if selectedTask == .ilfordAverageGradient {
              Picker("Ilford Ḡ Target", selection: $ilfordGBarTarget) {
                ForEach(IlfordGBarTarget.allCases) { target in
                  Text(target.rawValue).tag(target)
                }
              }
            }
          }
        }
      }
      .formStyle(.grouped)
      .controlSize(.regular)

      Divider()

      HStack(spacing: 10) {
        Button("Cancel") {
          dismiss()
        }
        .keyboardShortcut(.cancelAction)

        Spacer()

        #if DEBUG
        if selectedTask.isSensitometric {
          Button("Create with Sample Data") {
            store.createSampleProject(for: selectedTask)
            dismiss()
          }
        }
        #endif

        Button("Create Project") {
          let trimmedName = projectName.trimmingCharacters(in: .whitespacesAndNewlines)
          let config = NewProjectConfiguration(
            projectName: trimmedName.isEmpty ? selectedTask.defaultProjectName : trimmedName,
            task: selectedTask,
            filmStock: filmStock,
            testedEI: testedEI,
            developer: developer,
            temperatureC: temperatureC,
            agitation: agitation,
            wedgeMode: wedgeMode,
            enlargerTarget: enlargerTarget,
            ilfordGBarTarget: ilfordGBarTarget
          )
          store.createProject(from: config)
          dismiss()
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(width: 560, height: selectedTask.isSensitometric ? 690 : 590)
    .onAppear {
      let remembered = UserDefaultsTemplate.load()
      selectedTask = remembered.calibrationTask
      projectName = remembered.calibrationTask.defaultProjectName
      filmStock = remembered.filmStock
      testedEI = remembered.testedEI
      developer = remembered.developer
      temperatureC = remembered.temperatureC
      agitation = remembered.agitation
      wedgeMode = remembered.wedgeMode
      enlargerTarget = remembered.enlargerTarget
      ilfordGBarTarget = remembered.ilfordGBarTarget
    }
  }
}
