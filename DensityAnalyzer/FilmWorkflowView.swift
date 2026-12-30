// -----------------------------------------------------------------------------
// FilmWorkflowView.swift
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
//   28/12/2026  Paul Willmott - FilmWorkflowView.swift created as dedicated
//                               editor for .filmworkflow documents with
//                               temperature profiles, Arrhenius time helper,
//                               base/per-temperature step editor & Timer launch
//   28/12/2026  Paul Willmott - Removed Duplicate button from sidebar footer,
//                               enabled reordering & editing of Developer step
//                               note & pour-out warning, and added Fixer
//                               Chemistry & Single/Two-Bath controls
//   30/12/2026  Paul Willmott - Removed Base Process Template picker (workflows
//                               are self-contained), added Number of Films &
//                               Stock Developer Volume (mL), and squared +/-
//                               sidebar footer buttons
//   30/12/2026  Paul Willmott - Standardized .headline sidebar typography,
//                               fixed wrapped TextField prompt labels, and
//                               aligned Darkroom Timer window ID & tooltip
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct FilmWorkflowView: View {
  @Bindable var store: ProjectStore
  let workflow: FilmWorkflowDocument

  @Environment(\.openWindow) private var openWindow
  @State private var showSidebar: Bool = true
  @State private var isEditingSteps: Bool = false

  private let temperaturesC: [Double] = stride(from: 15.0, through: 28.0, by: 0.5).map { $0 }

  var body: some View {
    let activeProfile = workflow.activeProfile ?? workflow.temperatureProfiles.first

    VStack(spacing: 0) {
      topActionBar(profile: activeProfile)
      Divider()

      HSplitView {
        if showSidebar {
          temperatureSidebar
            .frame(minWidth: 235, idealWidth: 265, maxWidth: 360)
        }

        if let profile = activeProfile {
          profileDetailForm(profile: profile)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
    }
  }

  private func topActionBar(profile: FilmTemperatureProfile?) -> some View {
    let grain = EmulsionGrainType.classify(filmStock: workflow.filmStock)

    return HStack(spacing: 10) {
      Button {
        withAnimation(.easeInOut(duration: 0.15)) { showSidebar.toggle() }
      } label: {
        Image(systemName: "sidebar.left")
      }
      .help("Toggle Temperature Sidebar")

      Label("Film Workflow", systemImage: "film.stack")
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.teal.opacity(0.16))
        .foregroundColor(.teal)
        .cornerRadius(5)

      Text(workflow.filmStock)
        .font(.headline)
        .lineLimit(1)

      if let profile {
        let effectiveEI = profile.effectiveEI(documentEI: workflow.defaultEI)
        Text("•  EI \(effectiveEI)  •  \(workflow.developer)  •  \(profile.devTime) @ \(profile.formattedTemp)")
          .font(.subheadline)
          .foregroundColor(.secondary)
          .lineLimit(1)
      } else {
        Text("•  \(grain.rawValue)")
          .font(.subheadline)
          .foregroundColor(.secondary)
          .lineLimit(1)
      }

      Spacer(minLength: 0)

      if let profile {
        Button {
          let context = workflow.makeLaunchContext(for: profile)
          store.launchDarkroomTimer(with: context)
          openWindow(id: "darkroom-timer")
        } label: {
          Label("Start Darkroom Timer…", systemImage: "timer")
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .help("Open Darkroom Timer with \(profile.formattedTemp) parameters and steps")
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
  }
  private var temperatureSidebar: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Film Workflow")
            .font(.headline)
          Spacer()
          if store.hasUnsavedChanges {
            Text("Edited")
              .font(.caption)
              .foregroundColor(.orange)
          }
        }

        TextField("Workflow Name", text: Binding(
          get: { workflow.name },
          set: { newVal in
            store.updateFilmWorkflow { $0.name = newVal }
          }
        ))
        .textFieldStyle(.roundedBorder)
        .font(.callout)

        Text(EmulsionGrainType.classify(filmStock: workflow.filmStock).rawValue)
          .font(.caption)
          .foregroundColor(.secondary)
      }
      .padding(12)

      Divider()

      HStack {
        Text("Temperatures (\(workflow.temperatureProfiles.count))")
          .font(.headline)
        Spacer()
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)

      List {
        ForEach(workflow.temperatureProfiles) { profile in
          let isSelected = profile.id == (workflow.activeProfile?.id ?? workflow.activeTemperatureID)
          let effectiveEI = profile.effectiveEI(documentEI: workflow.defaultEI)

          HStack(spacing: 8) {
            Image(systemName: "thermometer.medium")
              .foregroundColor(isSelected ? .teal : .secondary)

            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 5) {
                Text(profile.formattedTemp)
                  .font(.callout.monospacedDigit().weight(isSelected ? .semibold : .medium))
                Text("•  \(profile.devTime)")
                  .font(.callout.monospacedDigit().weight(isSelected ? .semibold : .regular))
                if profile.hasStepOverrides {
                  Image(systemName: "slider.horizontal.3")
                    .font(.caption)
                    .foregroundColor(.orange)
                    .help("Custom step overrides active for \(profile.formattedTemp)")
                }
              }
              Text("EI \(effectiveEI) • \(profile.agitation.rawValue)")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
          }
          .padding(.vertical, 4)
          .padding(.horizontal, 6)
          .background(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
          .cornerRadius(6)
          .contentShape(Rectangle())
          .onTapGesture {
            store.selectTemperatureProfile(profile.id)
          }
          .contextMenu {
            Button("Duplicate Temperature") {
              store.duplicateTemperatureProfile(profile)
            }
            Button("Delete Temperature", role: .destructive) {
              store.deleteTemperatureProfile(profile.id)
            }
            .disabled(workflow.temperatureProfiles.count <= 1)
          }
        }
      }
      .listStyle(.sidebar)

      Divider()

      HStack(spacing: 6) {
        Button {
          store.addTemperatureProfile()
        } label: {
          Image(systemName: "plus")
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 5))
        .controlSize(.small)
        .help("Add Temperature Profile (clones nearest temperature workflow)")

        Button {
          if let active = workflow.activeProfile {
            store.deleteTemperatureProfile(active.id)
          }
        } label: {
          Image(systemName: "minus")
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 5))
        .controlSize(.small)
        .disabled(workflow.temperatureProfiles.count <= 1)
        .help("Delete Selected Temperature Profile")

        Spacer()
      }
      .padding(8)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .background(Color(NSColor.controlBackgroundColor))
  }
  private func profileDetailForm(profile: FilmTemperatureProfile) -> some View {
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: workflow.filmStock,
      developer: workflow.developer,
      temperatureC: profile.temperatureC,
      testedEI: profile.effectiveEI(documentEI: workflow.defaultEI),
      numberOfFilms: workflow.numberOfFilms,
      stockVolumeML: workflow.stockDeveloperVolumeML
    )
    let resolvedSteps = workflow.resolvedSteps(for: profile)
    let totalProcessSeconds = resolvedSteps.reduce(0) { $0 + $1.durationSeconds }
    let grain = EmulsionGrainType.classify(filmStock: workflow.filmStock)

    return Form {
      Section("Temperature Profile (\(profile.formattedTemp))") {
        Picker("Solution Temperature", selection: Binding(
          get: { profile.temperatureC },
          set: { newTemp in
            updateProfile(profile.id) { $0.temperatureC = newTemp }
            store.updateFilmWorkflow { wf in
              wf.temperatureProfiles.sort { $0.temperatureC < $1.temperatureC }
            }
          }
        )) {
          ForEach(temperaturesC, id: \.self) { t in
            let cStr = t.truncatingRemainder(dividingBy: 1) == 0
              ? String(format: "%.0f°C", t)
              : String(format: "%.1f°C", t)
            Text(cStr).tag(t)
          }
        }

        LabeledContent("Development Time") {
          let current = DevTimeFormatter.components(from: profile.devTime)

          HStack(spacing: 6) {
            Picker("Minutes", selection: Binding(
              get: { current.minutes },
              set: { newMin in
                updateProfile(profile.id) {
                  $0.devTime = DevTimeFormatter.format(minutes: newMin, seconds: current.seconds)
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
                updateProfile(profile.id) {
                  $0.devTime = DevTimeFormatter.format(minutes: current.minutes, seconds: newSec)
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

        LabeledContent("Datasheet Starting Time") {
          HStack(spacing: 8) {
            Text(recommendation.formattedTime)
              .font(.body.monospacedDigit().weight(.semibold))
              .foregroundColor(recommendation.hasWarning ? .orange : .primary)

            if DevTimeFormatter.parseMinutes(from: recommendation.formattedTime) != nil,
               !recommendation.formattedTime.contains("+"),
               profile.devTime != recommendation.formattedTime {
              Button("Use Starting Time") {
                updateProfile(profile.id) {
                  $0.devTime = recommendation.formattedTime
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

        Picker("Agitation Protocol", selection: Binding(
          get: { profile.agitation },
          set: { newAg in
            updateProfile(profile.id) { $0.agitation = newAg }
          }
        )) {
          ForEach(AgitationProtocol.allCases) { ag in
            Text(ag.rawValue).tag(ag)
          }
        }

        LabeledContent("EI Override at \(profile.formattedTemp)") {
          HStack(spacing: 8) {
            TextField("", value: Binding(
              get: { profile.ratedEI },
              set: { newEI in
                updateProfile(profile.id) { $0.ratedEI = newEI }
              }
            ), format: .number, prompt: Text("\(workflow.defaultEI)"))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .monospacedDigit()
            .frame(width: 85)

            if profile.ratedEI != nil {
              Button("Use Default (\(workflow.defaultEI))") {
                updateProfile(profile.id) { $0.ratedEI = nil }
              }
              .controlSize(.small)
            } else {
              Text("Using workflow default EI \(workflow.defaultEI)")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize()
            }
          }
        }

        TextField("Temperature Notes", text: Binding(
          get: { profile.notes },
          set: { newNotes in
            updateProfile(profile.id) { $0.notes = newNotes }
          }
        ), prompt: Text("Optional push/pull or agitation notes for \(profile.formattedTemp)"))
      }
      Section("Film & Chemistry Defaults (Shared Across Workflow)") {
        LabeledContent("Film Stock") {
          FilmStockComboBox(selection: Binding(
            get: { workflow.filmStock },
            set: { newStock in
              store.updateFilmWorkflow { $0.filmStock = newStock }
            }
          )) { preset in
            store.updateFilmWorkflow { $0.defaultEI = preset.boxISO }
          }
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        LabeledContent("Default Calibrated EI") {
          TextField("", value: Binding(
            get: { workflow.defaultEI },
            set: { newEI in
              store.updateFilmWorkflow { $0.defaultEI = max(6, newEI) }
            }
          ), format: .number)
          .labelsHidden()
          .textFieldStyle(.roundedBorder)
          .monospacedDigit()
          .frame(width: 85)
        }

        LabeledContent("Developer & Dilution") {
          DeveloperComboBox(selection: Binding(
            get: { workflow.developer },
            set: { newDev in
              store.updateFilmWorkflow {
                $0.developer = newDev
                $0.thermalConstantK = FilmWorkflowDocument.defaultThermalConstant(for: newDev)
              }
            }
          ))
          .frame(minWidth: 220, maxWidth: .infinity)
        }

        LabeledContent("Number of Films") {
          HStack(spacing: 8) {
            TextField("", value: Binding(
              get: { workflow.numberOfFilms },
              set: { newVal in
                store.updateFilmWorkflow { $0.numberOfFilms = min(20, max(1, newVal)) }
              }
            ), format: .number)
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .monospacedDigit()
            .frame(width: 64)

            Stepper("", value: Binding(
              get: { workflow.numberOfFilms },
              set: { newVal in
                store.updateFilmWorkflow { $0.numberOfFilms = min(20, max(1, newVal)) }
              }
            ), in: 1...20)
            .labelsHidden()

            Text(workflow.numberOfFilms == 1 ? "1 roll / sheet batch" : "\(workflow.numberOfFilms) rolls (80 sq. in. each)")
              .font(.caption)
              .foregroundColor(.secondary)
              .fixedSize()
          }
        }

        LabeledContent("Stock Developer Volume") {
          VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
              TextField("", value: Binding(
                get: { workflow.stockDeveloperVolumeML },
                set: { newVal in
                  store.updateFilmWorkflow { $0.stockDeveloperVolumeML = min(10000, max(1, newVal)) }
                }
              ), format: .number)
              .labelsHidden()
              .textFieldStyle(.roundedBorder)
              .monospacedDigit()
              .frame(width: 82)

              Text("mL stock")
                .font(.callout)
                .foregroundColor(.secondary)
                .fixedSize()

              Text(String(format: "(%.0f mL / film)", workflow.stockVolumePerFilmML))
                .font(.caption.monospacedDigit().weight(.medium))
                .foregroundColor(.secondary)
                .fixedSize()
            }

            if let workingML = workflow.estimatedWorkingVolumeML {
              let waterML = max(0, workingML - workflow.stockDeveloperVolumeML)
              if waterML > 0.5 {
                Text(String(format: "Working solution: %.0f mL stock + %.0f mL water = %.0f mL total", workflow.stockDeveloperVolumeML, waterML, workingML))
                  .font(.caption)
                  .foregroundColor(.secondary)
              } else {
                Text(String(format: "Working solution: %.0f mL undiluted stock", workflow.stockDeveloperVolumeML))
                  .font(.caption)
                  .foregroundColor(.secondary)
              }
            }
          }
        }

        LabeledContent("Thermal Constant (k)") {
          HStack(spacing: 8) {
            TextField("", value: Binding(
              get: { workflow.thermalConstantK },
              set: { newK in
                store.updateFilmWorkflow { $0.thermalConstantK = max(0.01, min(0.25, newK)) }
              }
            ), format: .number.precision(.fractionLength(4)))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .monospacedDigit()
            .frame(width: 85)

            Text("°C⁻¹  (Q₁₀ = \(String(format: "%.2f", exp(10.0 * workflow.thermalConstantK)))×)")
              .font(.caption)
              .foregroundColor(.secondary)
              .fixedSize()
          }
        }

        TextField("Workflow Notes", text: Binding(
          get: { workflow.notes },
          set: { newNotes in
            store.updateFilmWorkflow { $0.notes = newNotes }
          }
        ), prompt: Text("General film/developer handling notes"))
      }
      Section("Fixer Chemistry & Bath Configuration") {
        Picker("Fixer Chemistry", selection: Binding(
          get: { workflow.fixerPresetID },
          set: { newID in
            store.updateFilmWorkflow { wf in
              wf.fixerPresetID = newID
              wf.syncFixerSteps()
            }
          }
        )) {
          ForEach(FixerCatalog.catalog) { preset in
            Text(preset.name).tag(preset.id)
          }
        }

        Toggle("Two-Bath Archival Fixing", isOn: Binding(
          get: { workflow.isTwoBathFixing },
          set: { isTwoBath in
            store.updateFilmWorkflow { wf in
              wf.isTwoBathFixing = isTwoBath
              wf.syncFixerSteps()
            }
          }
        ))

        let fixer = workflow.fixerPreset
        let singleSecs = grain == .tabularGrain ? fixer.tabularSingleBathSeconds : fixer.cubicSingleBathSeconds
        let twoBathSecs = grain == .tabularGrain ? fixer.tabularTwoBathSecondsPerBath : fixer.cubicTwoBathSecondsPerBath
        Text(
          workflow.isTwoBathFixing
            ? "\(fixer.chemistryClass.rawValue) • \(formatMMSS(twoBathSecs)) Bath 1 + \(formatMMSS(twoBathSecs)) Bath 2 for \(grain.rawValue)."
            : "\(fixer.chemistryClass.rawValue) • \(formatMMSS(singleSecs)) single bath for \(grain.rawValue)."
        )
        .font(.caption)
        .foregroundColor(.secondary)
      }

      Section {
        HStack {
          VStack(alignment: .leading, spacing: 2) {
            Text(
              profile.hasStepOverrides
                ? "Custom Step Sequence for \(profile.formattedTemp)"
                : "Shared Workflow Step Sequence (Applied at \(profile.formattedTemp))"
            )
            .font(.callout.weight(.medium))

            Text("Total process time: \(formatMMSS(totalProcessSeconds)) across \(resolvedSteps.count) stages")
              .font(.caption)
              .foregroundColor(.secondary)
          }

          Spacer()

          if profile.hasStepOverrides {
            Button("Revert to Shared Steps") {
              updateProfile(profile.id) { $0.customSteps = nil }
            }
            .controlSize(.small)
          } else {
            Button("Customize Steps for \(profile.formattedTemp)") {
              let cloned = workflow.baseSteps.map { step in
                var s = step
                s.id = UUID()
                return s
              }
              updateProfile(profile.id) { $0.customSteps = cloned }
              isEditingSteps = true
            }
            .controlSize(.small)
          }

          Button(isEditingSteps ? "Done Editing" : "Edit Steps…") {
            isEditingSteps.toggle()
          }
          .controlSize(.small)
        }

        ForEach(Array(resolvedSteps.enumerated()), id: \.element.id) { idx, step in
          HStack(spacing: 10) {
            Text("\(idx + 1).")
              .font(.caption.monospacedDigit())
              .foregroundColor(.secondary)
              .frame(width: 22, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 6) {
                Text(step.title)
                  .font(.callout.weight(.medium))
                if step.isEmulsionAdjusted {
                  Text(grain.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.orange.opacity(0.15))
                    .foregroundColor(.orange)
                    .cornerRadius(4)
                }
              }
              Text(step.cadence.rawValue)
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Spacer()

            Text(formatMMSS(step.durationSeconds))
              .font(.callout.monospacedDigit().weight(.semibold))
          }
          .padding(.vertical, 2)
        }

        if isEditingSteps {
          Divider()
          stepListEditor(profile: profile)
        }
      } header: {
        Text("Darkroom Processing Steps")
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
  }
  @ViewBuilder
  private func stepListEditor(profile: FilmTemperatureProfile) -> some View {
    let stepsBinding: Binding<[WorkflowStep]> = Binding(
      get: {
        profile.customSteps ?? workflow.baseSteps
      },
      set: { updatedSteps in
        if profile.customSteps != nil {
          updateProfile(profile.id) { $0.customSteps = updatedSteps }
        } else {
          store.updateFilmWorkflow { $0.baseSteps = updatedSteps }
        }
      }
    )

    let currentSteps = stepsBinding.wrappedValue
    let isTwoBathDev = currentSteps.contains { $0.category == .developerBathB }

    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(
          profile.hasStepOverrides
            ? "Editing steps exclusively for \(profile.formattedTemp):"
            : "Editing shared base steps for all temperatures:"
        )
        .font(.caption.weight(.semibold))
        .foregroundColor(.accentColor)

        Spacer()

        Button {
          var updated = stepsBinding.wrappedValue
          updated.append(WorkflowStep(
            id: UUID(),
            category: .interimRinse,
            customTitle: "Water Rinse",
            durationSeconds: 60,
            tabularGrainDurationSeconds: nil,
            cadence: .continuous,
            pourOutWarningSeconds: workflow.defaultPourOutWarningSeconds,
            note: ""
          ))
          stepsBinding.wrappedValue = updated
        } label: {
          Label("Add Step", systemImage: "plus")
            .font(.caption)
        }
        .controlSize(.small)
      }

      ForEach(Array(currentSteps.enumerated()), id: \.element.id) { idx, step in
        let isSyncedDev = (step.category == .developerBathA && !isTwoBathDev)

        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            Text("\(idx + 1).")
              .font(.caption.monospacedDigit().bold())
              .foregroundColor(.secondary)

            Picker("Stage", selection: Binding(
              get: { step.category },
              set: { newCat in
                var list = stepsBinding.wrappedValue
                guard list.indices.contains(idx) else { return }
                list[idx].category = newCat
                list[idx].customTitle = newCat.rawValue
                list[idx].durationSeconds = newCat.defaultDurationSeconds
                list[idx].tabularGrainDurationSeconds = newCat.defaultTabularDurationSeconds
                list[idx].cadence = newCat.defaultCadence
                stepsBinding.wrappedValue = list
              }
            )) {
              ForEach(WorkflowStepCategory.allCases) { cat in
                Text(cat.rawValue).tag(cat)
              }
            }
            .labelsHidden()
            .frame(width: 175)
            .disabled(isSyncedDev)

            if isSyncedDev {
              Text("\(workflow.developer) (Synced with \(profile.formattedTemp))")
                .font(.caption.weight(.medium))
                .foregroundColor(.secondary)
            } else {
              TextField("Step Title", text: Binding(
                get: { step.customTitle },
                set: { newTitle in
                  var list = stepsBinding.wrappedValue
                  guard list.indices.contains(idx) else { return }
                  list[idx].customTitle = newTitle
                  stepsBinding.wrappedValue = list
                }
              ))
              .textFieldStyle(.roundedBorder)
            }

            Spacer()

            Button {
              var list = stepsBinding.wrappedValue
              guard idx > 0, list.indices.contains(idx) else { return }
              list.swapAt(idx, idx - 1)
              stepsBinding.wrappedValue = list
            } label: {
              Image(systemName: "arrow.up")
            }
            .buttonStyle(.borderless)
            .disabled(idx == 0)

            Button {
              var list = stepsBinding.wrappedValue
              guard idx + 1 < list.count else { return }
              list.swapAt(idx, idx + 1)
              stepsBinding.wrappedValue = list
            } label: {
              Image(systemName: "arrow.down")
            }
            .buttonStyle(.borderless)
            .disabled(idx + 1 >= currentSteps.count)

            Button(role: .destructive) {
              var list = stepsBinding.wrappedValue
              guard list.count > 1, list.indices.contains(idx) else { return }
              list.remove(at: idx)
              stepsBinding.wrappedValue = list
            } label: {
              Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .disabled(isSyncedDev || currentSteps.count <= 1)
          }

          HStack(spacing: 12) {
            if isSyncedDev {
              Text("Duration & Agitation synced to \(profile.formattedTemp) (\(profile.devTime))")
                .font(.caption)
                .foregroundColor(.secondary)
            } else {
              HStack(spacing: 4) {
                Text("Duration:")
                  .font(.caption)
                  .foregroundColor(.secondary)
                Picker("Min", selection: Binding(
                  get: { step.durationSeconds / 60 },
                  set: { newM in
                    var list = stepsBinding.wrappedValue
                    guard list.indices.contains(idx) else { return }
                    let s = list[idx].durationSeconds % 60
                    list[idx].durationSeconds = max(5, newM * 60 + s)
                    stepsBinding.wrappedValue = list
                  }
                )) {
                  ForEach(0..<60, id: \.self) { m in
                    Text(String(format: "%02dm", m)).tag(m)
                  }
                }
                .labelsHidden()
                .frame(width: 68)

                Picker("Sec", selection: Binding(
                  get: { step.durationSeconds % 60 },
                  set: { newS in
                    var list = stepsBinding.wrappedValue
                    guard list.indices.contains(idx) else { return }
                    let m = list[idx].durationSeconds / 60
                    list[idx].durationSeconds = max(5, m * 60 + newS)
                    stepsBinding.wrappedValue = list
                  }
                )) {
                  ForEach(0..<60, id: \.self) { s in
                    Text(String(format: "%02ds", s)).tag(s)
                  }
                }
                .labelsHidden()
                .frame(width: 68)
              }

              Picker("Cadence", selection: Binding(
                get: { step.cadence },
                set: { newCad in
                  var list = stepsBinding.wrappedValue
                  guard list.indices.contains(idx) else { return }
                  list[idx].cadence = newCad
                  stepsBinding.wrappedValue = list
                }
              )) {
                ForEach(StepAgitationCadence.allCases) { cad in
                  Text(cad.rawValue).tag(cad)
                }
              }
              .labelsHidden()
              .frame(maxWidth: 230)
            }

            Spacer()

            HStack(spacing: 4) {
              Text("Warn:")
                .font(.caption)
                .foregroundColor(.secondary)
              Picker("Warn", selection: Binding(
                get: { step.pourOutWarningSeconds },
                set: { newWarn in
                  var list = stepsBinding.wrappedValue
                  guard list.indices.contains(idx) else { return }
                  list[idx].pourOutWarningSeconds = newWarn
                  stepsBinding.wrappedValue = list
                }
              )) {
                ForEach([0, 5, 10, 15, 20, 30, 45, 60], id: \.self) { sec in
                  Text("\(sec)s").tag(sec)
                }
              }
              .labelsHidden()
              .frame(width: 66)
            }
          }

          TextField("Darkroom Note", text: Binding(
            get: { step.note },
            set: { newNote in
              var list = stepsBinding.wrappedValue
              guard list.indices.contains(idx) else { return }
              list[idx].note = newNote
              stepsBinding.wrappedValue = list
            }
          ), prompt: Text("Optional spoken/displayed step note"))
          .textFieldStyle(.roundedBorder)
          .font(.caption)
        }
        .padding(8)
        .background(
          RoundedRectangle(cornerRadius: 6)
            .fill(Color(NSColor.controlBackgroundColor))
        )
      }
    }
  }

  private func updateProfile(_ id: UUID, _ transform: (inout FilmTemperatureProfile) -> Void) {
    store.updateFilmWorkflow { wf in
      guard let idx = wf.temperatureProfiles.firstIndex(where: { $0.id == id }) else { return }
      transform(&wf.temperatureProfiles[idx])
    }
  }

  private func formatMMSS(_ seconds: Int) -> String {
    let clamped = max(0, seconds)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
  }
}
