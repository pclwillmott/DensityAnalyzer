// -----------------------------------------------------------------------------
// NewFilmWorkflowAssistantView.swift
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
//   28/12/2026  Paul Willmott - NewFilmWorkflowAssistantView.swift created to
//                               choose Film Stock, EI, Developer & Base
//                               Process Template before saving .filmworkflow
// -----------------------------------------------------------------------------

import SwiftUI

struct NewFilmWorkflowAssistantView: View {
  @Bindable var store: ProjectStore
  @Environment(\.dismiss) private var dismiss

  @State private var filmStock: String = "Ilford FP4 Plus 125"
  @State private var defaultEI: Int = 125
  @State private var developer: String = "Ilford ID-11 (1+1)"
  @State private var baseTemplate: FilmWorkflowPresetTemplate = .standardIlford
  @State private var didManuallySelectTemplate: Bool = false

  var body: some View {
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    let catalog20 = DevelopmentTimeCatalog.recommend(
      filmStock: filmStock,
      developer: developer,
      temperatureC: 20.0,
      testedEI: defaultEI
    )

    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image(systemName: "film.stack")
          .font(.system(size: 26, weight: .medium))
          .foregroundColor(.accentColor)
          .frame(width: 36, height: 36)

        VStack(alignment: .leading, spacing: 2) {
          Text("New Film Workflow")
            .font(.title3.bold())
          Text("Select the film stock, developer, and base processing template.")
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
        Section("Film & Developer Combination") {
          LabeledContent("Film Stock") {
            FilmStockComboBox(selection: $filmStock) { preset in
              defaultEI = preset.boxISO
            }
            .frame(minWidth: 240, maxWidth: .infinity)
          }

          HStack(spacing: 6) {
            Text("Emulsion Type:")
              .font(.caption)
              .foregroundColor(.secondary)
            Text(grain.rawValue)
              .font(.caption.weight(.medium))
              .foregroundColor(grain == .tabularGrain ? .orange : .secondary)
          }

          LabeledContent("Default EI") {
            TextField("EI", value: $defaultEI, format: .number)
              .textFieldStyle(.roundedBorder)
              .monospacedDigit()
              .frame(width: 82)
          }

          LabeledContent("Developer & Dilution") {
            DeveloperComboBox(selection: $developer)
              .frame(minWidth: 240, maxWidth: .infinity)
          }
          .onChange(of: developer) {
            guard !didManuallySelectTemplate else { return }
            baseTemplate = recommendedTemplate(for: developer)
          }

          LabeledContent("20°C Baseline Time") {
            HStack(spacing: 6) {
              Text(catalog20.formattedTime)
                .font(.body.monospacedDigit().weight(.semibold))
              Text(catalog20.provenanceTag)
                .font(.caption)
                .foregroundColor(.secondary)
            }
          }
        }

        Section("Base Process Template") {
          Picker("Process Template", selection: Binding(
            get: { baseTemplate },
            set: { newTpl in
              didManuallySelectTemplate = true
              baseTemplate = newTpl
            }
          )) {
            ForEach(FilmWorkflowPresetTemplate.allCases) { tpl in
              Text(tpl.rawValue).tag(tpl)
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

        Button("Create Film Workflow…") {
          let config = NewFilmWorkflowConfiguration(
            filmStock: filmStock.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              ? "Ilford FP4 Plus 125"
              : filmStock.trimmingCharacters(in: .whitespacesAndNewlines),
            defaultEI: max(6, defaultEI),
            developer: developer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              ? "Ilford ID-11 (1+1)"
              : developer.trimmingCharacters(in: .whitespacesAndNewlines),
            baseTemplate: baseTemplate
          )
          if store.createNewFilmWorkflow(from: config) {
            dismiss()
          }
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(width: 560, height: 460)
    .onAppear {
      let remembered = UserDefaultsTemplate.load()
      filmStock = remembered.filmStock
      defaultEI = remembered.testedEI
      developer = remembered.developer
      baseTemplate = recommendedTemplate(for: remembered.developer)
    }
  }

  private func recommendedTemplate(for developerName: String) -> FilmWorkflowPresetTemplate {
    let lower = developerName.lowercased()
    if lower.contains("diafine") {
      return .twoBathDeveloper
    }
    if lower.contains("pmk") || lower.contains("pyro") {
      return .pyroStaining
    }
    return .standardIlford
  }
}
