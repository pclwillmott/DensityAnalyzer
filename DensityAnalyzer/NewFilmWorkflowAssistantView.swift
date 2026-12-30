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
//                               gather Film Stock, Rated EI, Developer,
//                               Temperature, Time, Agitation & Process
//                               Template before saving a .filmworkflow file
//   30/12/2026  Paul Willmott - Standardized ProcessTemplateStore &
//                               ProcessTemplate type names
// -----------------------------------------------------------------------------

import SwiftUI

struct NewFilmWorkflowConfiguration {
  var filmStock: String
  var ratedEI: Int
  var developer: String
  var temperatureC: Double
  var devTime: String
  var agitation: AgitationProtocol
  var templateSnapshot: ProcessTemplate
}

struct NewFilmWorkflowAssistantView: View {
  @Bindable var store: ProjectStore
  @Bindable var workflowStore: ProcessTemplateStore
  @Environment(\.dismiss) private var dismiss

  @State private var filmStock: String = "Ilford FP4 Plus 125"
  @State private var ratedEI: Int = 125
  @State private var developer: String = "Ilford ID-11 (1+1)"
  @State private var temperatureC: Double = 20.0
  @State private var devTime: String = "11:00"
  @State private var agitation: AgitationProtocol = .ilfordStandard
  @State private var selectedTemplateID: UUID = UUID()
  @State private var didSeedFromDefaults: Bool = false

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }

  private var resolvedTemplate: ProcessTemplate {
    workflowStore.templates.first(where: { $0.id == selectedTemplateID })
      ?? workflowStore.recommendedTemplate(forDeveloper: developer)
  }

  var body: some View {
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: filmStock,
      developer: developer,
      temperatureC: temperatureC,
      testedEI: ratedEI
    )

    VStack(spacing: 0) {
      VStack(spacing: 6) {
        Image(systemName: "film.stack")
          .font(.system(size: 32))
          .foregroundColor(.teal)

        Text("Create New Film Workflow")
          .font(.title2.bold())

        Text("Configure your film stock, chemistry, and starting development parameters.")
          .font(.callout)
          .foregroundColor(.secondary)
          .multilineTextAlignment(.center)
      }
      .padding(.top, 20)
      .padding(.bottom, 12)
      .padding(.horizontal, 24)

      Divider()

      Form {
        Section("Film Stock & Speed") {
          LabeledContent("Film Stock") {
            FilmStockComboBox(selection: $filmStock) { preset in
              ratedEI = preset.boxISO
              refreshRecommendedTime(forStock: preset.name, dev: developer, temp: temperatureC, ei: preset.boxISO)
            }
            .frame(minWidth: 230, maxWidth: .infinity)
          }

          LabeledContent("Rated EI (ISO)") {
            TextField("EI", value: $ratedEI, format: .number)
              .labelsHidden()
              .textFieldStyle(.roundedBorder)
              .monospacedDigit()
              .frame(width: 90)
          }

          LabeledContent("Emulsion Classification") {
            Text(grain.rawValue)
              .font(.callout)
              .foregroundColor(.secondary)
          }
        }
        Section("Developer & Initial Profile") {
          LabeledContent("Developer & Dilution") {
            DeveloperComboBox(selection: $developer)
              .frame(minWidth: 230, maxWidth: .infinity)
              .onChange(of: developer) {
                selectedTemplateID = workflowStore.recommendedTemplate(forDeveloper: developer).id
                refreshRecommendedTime(forStock: filmStock, dev: developer, temp: temperatureC, ei: ratedEI)
              }
          }

          Picker("Solution Temperature", selection: $temperatureC) {
            ForEach(temperaturesC, id: \.self) { t in
              let cStr = t.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f°C", t)
                : String(format: "%.1f°C", t)
              Text(cStr).tag(t)
            }
          }
          .onChange(of: temperatureC) {
            refreshRecommendedTime(forStock: filmStock, dev: developer, temp: temperatureC, ei: ratedEI)
          }

          LabeledContent("Development Time") {
            let current = DevTimeFormatter.components(from: devTime)

            HStack(spacing: 6) {
              Picker("Minutes", selection: Binding(
                get: { current.minutes },
                set: { newMin in
                  devTime = DevTimeFormatter.format(minutes: newMin, seconds: current.seconds)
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
                  devTime = DevTimeFormatter.format(minutes: current.minutes, seconds: newSec)
                }
              )) {
                ForEach(0..<60, id: \.self) { s in
                  Text(String(format: "%02d sec", s)).tag(s)
                }
              }
              .labelsHidden()
              .frame(width: 88)

              if DevTimeFormatter.parseMinutes(from: recommendation.formattedTime) != nil,
                 !recommendation.formattedTime.contains("+"),
                 devTime != recommendation.formattedTime {
                Button("Datasheet (\(recommendation.formattedTime))") {
                  devTime = recommendation.formattedTime
                }
                .controlSize(.small)
              }
            }
          }

          Picker("Agitation Protocol", selection: $agitation) {
            ForEach(AgitationProtocol.allCases) { ag in
              Text(ag.rawValue).tag(ag)
            }
          }
        }

        Section("Initial Process Template (Copied into Workflow)") {
          Picker("Process Template", selection: Binding(
            get: { resolvedTemplate.id },
            set: { newID in selectedTemplateID = newID }
          )) {
            ForEach(workflowStore.templates) { tpl in
              Text(tpl.name).tag(tpl.id)
            }
          }
        }
      }
      .formStyle(.grouped)
      .controlSize(.regular)

      Divider()

      HStack {
        Button("Cancel") {
          dismiss()
        }
        .keyboardShortcut(.cancelAction)

        Spacer()

        Button("Create Film Workflow…") {
          let config = NewFilmWorkflowConfiguration(
            filmStock: filmStock,
            ratedEI: max(6, ratedEI),
            developer: developer,
            temperatureC: temperatureC,
            devTime: devTime,
            agitation: agitation,
            templateSnapshot: resolvedTemplate
          )
          if store.createNewFilmWorkflow(from: config) {
            dismiss()
          }
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
      .padding(16)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(width: 580, height: 610)
    .onAppear {
      if !didSeedFromDefaults {
        let remembered = UserDefaultsTemplate.load()
        filmStock = remembered.filmStock
        ratedEI = remembered.testedEI
        developer = remembered.developer
        temperatureC = remembered.temperatureC
        devTime = remembered.devTime
        agitation = remembered.agitation
        selectedTemplateID = workflowStore.recommendedTemplate(forDeveloper: remembered.developer).id
        didSeedFromDefaults = true
      }
    }
  }

  private func refreshRecommendedTime(forStock stock: String, dev: String, temp: Double, ei: Int) {
    let rec = DevelopmentTimeCatalog.recommend(
      filmStock: stock,
      developer: dev,
      temperatureC: temp,
      testedEI: ei
    )
    if DevTimeFormatter.parseMinutes(from: rec.formattedTime) != nil,
       !rec.formattedTime.contains("+") {
      devTime = rec.formattedTime
    }
  }
}
