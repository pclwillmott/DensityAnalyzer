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
//   28/12/2026  Paul Willmott - FilmWorkflowView.swift created for editing
//                               .filmworkflow files (temperature sidebar,
//                               per-temperature overrides & timer launch)
//   28/12/2026  Paul Willmott - Bound Base Process Template picker, added
//                               Fixer Chemistry catalog, Two-Bath Fixing toggle,
//                               Pour-Out Warning & Cubic/Tabular step durations
//   28/12/2026  Paul Willmott - Replaced large Add Temperature button with
//                               compact + / - footer buttons & separated
//                               Default EI and Arrhenius k onto separate rows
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
  private let pourOutWarningOptions: [Int] = [0, 5, 10, 15, 20, 25, 30]

  var body: some View {
    VStack(spacing: 0) {
      topHeaderBar
      Divider()

      HSplitView {
        if showSidebar {
          temperatureSidebar
            .frame(minWidth: 235, idealWidth: 265, maxWidth: 360)
        }

        if let pIdx = workflow.activeProfileIndex,
           workflow.temperatureProfiles.indices.contains(pIdx) {
          temperatureDetailPane(profileIndex: pIdx)
            .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
        } else {
          Text("Add a temperature profile to configure this Film Workflow.")
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
    }
  }

  private var topHeaderBar: some View {
    let activeProfile = workflow.activeProfile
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
        .background(Color.accentColor.opacity(0.14))
        .foregroundColor(.accentColor)
        .cornerRadius(5)

      Text(workflow.filmStock)
        .font(.headline)
        .lineLimit(1)

      if let profile = activeProfile {
        Text("•  \(workflow.developer)  •  \(profile.formattedTemp) (\(profile.devTime))")
          .font(.subheadline)
          .foregroundColor(.secondary)
          .lineLimit(1)
      }

      Spacer(minLength: 0)

      if let profile = activeProfile {
        Button {
          store.launchDarkroomTimer(with: workflow.makeLaunchContext(for: profile))
          openWindow(id: "dev-assistant")
        } label: {
          Label("Run Darkroom Timer…", systemImage: "timer")
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .help("Open Darkroom Development Assistant with \(profile.formattedTemp) settings")
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
  }

  private var temperatureSidebar: some View {
    let sortedProfiles = workflow.temperatureProfiles.sorted { $0.temperatureC < $1.temperatureC }

    return VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("FILM WORKFLOW")
            .font(.caption2.bold())
            .foregroundColor(.secondary)
          Spacer()
          if store.hasUnsavedChanges {
            Text("Edited")
              .font(.caption2)
              .foregroundColor(.orange)
          }
        }

        TextField("Workflow Name", text: Binding(
          get: { workflow.name },
          set: { newVal in store.updateFilmWorkflow { $0.name = newVal } }
        ))
        .textFieldStyle(.roundedBorder)
        .font(.subheadline.weight(.semibold))

        Text("\(workflow.filmStock) • EI \(workflow.defaultEI)")
          .font(.caption)
          .foregroundColor(.secondary)
          .lineLimit(1)

        Text(workflow.developer)
          .font(.caption2)
          .foregroundColor(.secondary)
          .lineLimit(1)
      }
      .padding(10)

      Divider()

      HStack {
        Text("TEMPERATURES (\(sortedProfiles.count))")
          .font(.caption2.bold())
          .foregroundColor(.secondary)
        Spacer()
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 6)

      List {
        ForEach(sortedProfiles) { profile in
          let isSelected = profile.id == workflow.activeTemperatureID
          HStack(spacing: 8) {
            Image(systemName: "thermometer.medium")
              .font(.caption)
              .foregroundColor(isSelected ? .accentColor : .secondary)

            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 6) {
                Text(profile.formattedTemp)
                  .font(.callout.monospacedDigit().weight(isSelected ? .bold : .semibold))
                Text("—  \(profile.devTime)")
                  .font(.callout.monospacedDigit())
                  .foregroundColor(.secondary)
                if profile.hasStepOverrides || profile.ratedEI != nil {
                  Image(systemName: "slider.horizontal.3")
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .help("Contains temperature-specific overrides")
                }
              }
              Text(profile.agitation.rawValue)
                .font(.caption2)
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

      HStack(spacing: 8) {
        Button {
          store.addTemperatureProfile()
        } label: {
          Image(systemName: "plus")
        }
        .help("Add Temperature Profile")

        Button {
          store.deleteTemperatureProfile(workflow.activeTemperatureID)
        } label: {
          Image(systemName: "minus")
        }
        .disabled(workflow.temperatureProfiles.count <= 1)
        .help("Remove Selected Temperature Profile")

        Spacer()
      }
      .padding(8)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .background(Color(NSColor.controlBackgroundColor))
  }
  @ViewBuilder
  private func temperatureDetailPane(profileIndex pIdx: Int) -> some View {
    let profile = workflow.temperatureProfiles[pIdx]
    let effectiveEI = profile.effectiveEI(documentEI: workflow.defaultEI)
    let grain = EmulsionGrainType.classify(filmStock: workflow.filmStock)
    let recommendation = DevelopmentTimeCatalog.recommend(
      filmStock: workflow.filmStock,
      developer: workflow.developer,
      temperatureC: profile.temperatureC,
      testedEI: effectiveEI
    )
    let canApplyRecommendation = DevTimeFormatter.parseMinutes(from: recommendation.formattedTime) != nil
      && !recommendation.formattedTime.contains("+")
      && profile.devTime != recommendation.formattedTime
    let resolvedSteps = workflow.resolvedSteps(for: profile)

    Form {
      Section("Film & Chemistry Defaults (Shared Across Workflow)") {
        LabeledContent("Film Stock") {
          FilmStockComboBox(selection: Binding(
            get: { workflow.filmStock },
            set: { val in
              store.updateFilmWorkflow { $0.filmStock = val }
            }
          )) { preset in
            store.updateFilmWorkflow { $0.defaultEI = preset.boxISO }
          }
          .frame(minWidth: 240, maxWidth: .infinity)
        }

        HStack(spacing: 6) {
          Text("Emulsion Classification:")
            .font(.caption)
            .foregroundColor(.secondary)
          Text(grain.rawValue)
            .font(.caption.weight(.medium))
            .foregroundColor(grain == .tabularGrain ? .orange : .secondary)
        }

        LabeledContent("Developer & Dilution") {
          DeveloperComboBox(selection: Binding(
            get: { workflow.developer },
            set: { val in
              store.updateFilmWorkflow {
                $0.developer = val
                $0.thermalConstantK = FilmWorkflowDocument.defaultThermalConstant(for: val)
              }
            }
          ))
          .frame(minWidth: 240, maxWidth: .infinity)
        }

        LabeledContent("Default EI") {
          TextField("EI", value: Binding(
            get: { workflow.defaultEI },
            set: { val in store.updateFilmWorkflow { $0.defaultEI = max(6, val) } }
          ), format: .number)
          .textFieldStyle(.roundedBorder)
          .monospacedDigit()
          .frame(width: 82)
        }

        LabeledContent("Arrhenius k (°C⁻¹)") {
          TextField("k", value: Binding(
            get: { workflow.thermalConstantK },
            set: { val in store.updateFilmWorkflow { $0.thermalConstantK = val } }
          ), format: .number.precision(.fractionLength(4)))
          .textFieldStyle(.roundedBorder)
          .monospacedDigit()
          .frame(width: 82)
        }

        Picker("Base Process Template", selection: Binding(
          get: { workflow.baseTemplate },
          set: { template in
            store.updateFilmWorkflow { wf in
              wf.baseTemplate = template
              let built = template.buildSteps(pourOutWarningSeconds: wf.defaultPourOutWarningSeconds)
              wf.fixerPresetID = built.fixerPresetID
              wf.isTwoBathFixing = built.isTwoBathFixing
              wf.baseSteps = built.steps
            }
          }
        )) {
          ForEach(FilmWorkflowPresetTemplate.allCases) { tpl in
            Text(tpl.rawValue).tag(tpl)
          }
        }

        Picker("Fixer Chemistry", selection: Binding(
          get: { workflow.fixerPresetID },
          set: { newFixerID in
            store.updateFilmWorkflow { wf in
              wf.fixerPresetID = newFixerID
              wf.syncFixerSteps()
            }
          }
        )) {
          ForEach(FixerCatalogGroup.allCases, id: \.self) { group in
            Section(group.rawValue) {
              ForEach(FixerPreset.catalog.filter { $0.group == group }) { preset in
                Text(preset.name).tag(preset.id)
              }
            }
          }
        }

        Toggle("Two-Bath Archival Fixing (Bath 1 + Bath 2)", isOn: Binding(
          get: { workflow.isTwoBathFixing },
          set: { isTwoBath in
            store.updateFilmWorkflow { wf in
              wf.isTwoBathFixing = isTwoBath
              wf.syncFixerSteps()
            }
          }
        ))

        if workflow.developer.lowercased().contains("pyro") && workflow.fixerPreset.chemistryClass.isAcidic {
          Label("Advisory: Acidic fixer can strip Pyro image stain. Alkaline/Neutral TF-4, TF-5, TF-2, or TF-3 is recommended.", systemImage: "exclamationmark.triangle.fill")
            .font(.caption)
            .foregroundColor(.orange)
        } else {
          Text(workflow.fixerPreset.notes)
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Picker("Default Pour-Out Warning", selection: Binding(
          get: { workflow.defaultPourOutWarningSeconds },
          set: { newWarn in
            store.updateFilmWorkflow { wf in
              wf.defaultPourOutWarningSeconds = newWarn
              for idx in wf.baseSteps.indices {
                wf.baseSteps[idx].pourOutWarningSeconds = newWarn
              }
            }
          }
        )) {
          ForEach(pourOutWarningOptions, id: \.self) { secs in
            Text(secs == 0 ? "Off" : "\(secs) seconds before end").tag(secs)
          }
        }
      }
      Section("Settings at \(profile.formattedTemp) (Temperature-Specific Overrides)") {
        Picker("Solution Temperature", selection: Binding(
          get: { profile.temperatureC },
          set: { newTemp in
            store.updateFilmWorkflow { wf in
              guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
              wf.temperatureProfiles[pIdx].temperatureC = newTemp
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

        LabeledContent("Rated / Calibrated EI") {
          HStack(spacing: 8) {
            TextField("EI", value: Binding(
              get: { effectiveEI },
              set: { newEI in
                store.updateFilmWorkflow { wf in
                  guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                  wf.temperatureProfiles[pIdx].ratedEI = (newEI == wf.defaultEI) ? nil : max(6, newEI)
                }
              }
            ), format: .number)
            .textFieldStyle(.roundedBorder)
            .monospacedDigit()
            .frame(width: 76)

            if profile.ratedEI != nil {
              Text("(Overrides default EI \(workflow.defaultEI))")
                .font(.caption)
                .foregroundColor(.orange)

              Button("Reset") {
                store.updateFilmWorkflow { wf in
                  guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                  wf.temperatureProfiles[pIdx].ratedEI = nil
                }
              }
              .controlSize(.small)
            } else {
              Text("(Inherits default EI \(workflow.defaultEI))")
                .font(.caption)
                .foregroundColor(.secondary)
            }
          }
        }

        LabeledContent("Development Time") {
          let current = DevTimeFormatter.components(from: profile.devTime)

          HStack(spacing: 6) {
            Picker("Minutes", selection: Binding(
              get: { current.minutes },
              set: { newMin in
                store.updateFilmWorkflow { wf in
                  guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                  wf.temperatureProfiles[pIdx].devTime = DevTimeFormatter.format(minutes: newMin, seconds: current.seconds)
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
                store.updateFilmWorkflow { wf in
                  guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                  wf.temperatureProfiles[pIdx].devTime = DevTimeFormatter.format(minutes: current.minutes, seconds: newSec)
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

        LabeledContent("Datasheet / Arrhenius Reference") {
          HStack(spacing: 8) {
            Text(recommendation.formattedTime)
              .font(.body.monospacedDigit().weight(.semibold))
              .foregroundColor(recommendation.hasWarning ? .orange : .primary)

            if canApplyRecommendation {
              Button("Apply") {
                store.updateFilmWorkflow { wf in
                  guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                  wf.temperatureProfiles[pIdx].devTime = recommendation.formattedTime
                }
              }
              .controlSize(.small)
            }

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

        Picker("Agitation Protocol", selection: Binding(
          get: { profile.agitation },
          set: { newAg in
            store.updateFilmWorkflow { wf in
              guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
              wf.temperatureProfiles[pIdx].agitation = newAg
            }
          }
        )) {
          ForEach(AgitationProtocol.allCases) { protocolItem in
            Text(protocolItem.rawValue).tag(protocolItem)
          }
        }

        TextField("Temperature Notes", text: Binding(
          get: { profile.notes },
          set: { newNotes in
            store.updateFilmWorkflow { wf in
              guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
              wf.temperatureProfiles[pIdx].notes = newNotes
            }
          }
        ), prompt: Text("Optional darkroom notes for \(profile.formattedTemp)"))
      }
      Section {
        HStack {
          Text(profile.hasStepOverrides
               ? "Using custom processing steps overridden specifically for \(profile.formattedTemp)."
               : "Inheriting workflow base processing sequence (Developer step synced to \(profile.devTime)).")
            .font(.caption)
            .foregroundColor(profile.hasStepOverrides ? .orange : .secondary)

          Spacer()

          if profile.hasStepOverrides {
            Button("Reset to Base Steps") {
              store.updateFilmWorkflow { wf in
                guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
                wf.temperatureProfiles[pIdx].customSteps = nil
              }
            }
            .controlSize(.small)
          }

          Toggle(isOn: $isEditingSteps) {
            Text(isEditingSteps ? "Done Editing" : "Customize Steps")
          }
          .toggleStyle(.button)
          .controlSize(.small)
        }

        if isEditingSteps {
          editableStepsList(profileIndex: pIdx)
        } else {
          ForEach(Array(resolvedSteps.enumerated()), id: \.element.id) { idx, step in
            HStack(spacing: 8) {
              Text("\(idx + 1).")
                .font(.caption.monospacedDigit().bold())
                .foregroundColor(.secondary)
                .frame(width: 18, alignment: .trailing)

              VStack(alignment: .leading, spacing: 1) {
                Text(step.title)
                  .font(.callout.weight(.medium))
                Text(step.cadence.rawValue)
                  .font(.caption2)
                  .foregroundColor(.secondary)
              }

              Spacer()

              if step.isEmulsionAdjusted {
                Text("Tabular-adjusted")
                  .font(.caption2)
                  .foregroundColor(.orange)
              }

              Text(formatMMSS(step.durationSeconds))
                .font(.callout.monospacedDigit().weight(.semibold))
            }
            .padding(.vertical, 2)
          }
        }
      } header: {
        HStack {
          Text("Darkroom Processing Sequence at \(profile.formattedTemp)")
          if profile.hasStepOverrides {
            Text("• Overridden")
              .foregroundColor(.orange)
          }
        }
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
  }
  @ViewBuilder
  private func editableStepsList(profileIndex pIdx: Int) -> some View {
    let steps = workflow.temperatureProfiles[pIdx].customSteps ?? workflow.baseSteps

    ForEach(Array(steps.enumerated()), id: \.element.id) { stepIdx, step in
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 8) {
          Text("\(stepIdx + 1).")
            .font(.callout.monospacedDigit().bold())
            .foregroundColor(.secondary)

          TextField("Step Title", text: Binding(
            get: { step.customTitle },
            set: { newTitle in
              mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].customTitle = newTitle }
            }
          ))
          .textFieldStyle(.roundedBorder)

          Spacer()

          Button {
            mutateTemperatureSteps(profileIndex: pIdx) { list in
              guard stepIdx > 0 else { return }
              let item = list.remove(at: stepIdx)
              list.insert(item, at: stepIdx - 1)
            }
          } label: {
            Image(systemName: "arrow.up")
          }
          .buttonStyle(.borderless)
          .disabled(stepIdx == 0)

          Button {
            mutateTemperatureSteps(profileIndex: pIdx) { list in
              guard stepIdx < list.count - 1 else { return }
              let item = list.remove(at: stepIdx)
              list.insert(item, at: stepIdx + 1)
            }
          } label: {
            Image(systemName: "arrow.down")
          }
          .buttonStyle(.borderless)
          .disabled(stepIdx >= steps.count - 1)

          Button(role: .destructive) {
            mutateTemperatureSteps(profileIndex: pIdx) { list in
              guard list.count > 1 else { return }
              list.remove(at: stepIdx)
            }
          } label: {
            Image(systemName: "trash")
          }
          .buttonStyle(.borderless)
          .disabled(steps.count <= 1)
        }

        let isTwoBathDev = steps.contains { $0.category == .developerBathB }
        if step.category == .developerBathA && !isTwoBathDev {
          Text("Developer duration & agitation automatically follow this temperature's Development Time and Agitation settings.")
            .font(.caption)
            .foregroundColor(.accentColor)
        } else {
          HStack(spacing: 12) {
            LabeledContent("Cubic-Grain") {
              durationPicker(seconds: Binding(
                get: { step.durationSeconds },
                set: { newSec in
                  mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].durationSeconds = newSec }
                }
              ))
            }

            if step.category == .fixerBath1 || step.category == .fixerBath2 || step.category == .finalWash {
              LabeledContent("T-Max / Delta") {
                durationPicker(seconds: Binding(
                  get: { step.tabularGrainDurationSeconds ?? step.durationSeconds },
                  set: { newTabSec in
                    mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].tabularGrainDurationSeconds = newTabSec }
                  }
                ))
              }
            }
          }

          Picker("Agitation", selection: Binding(
            get: { step.cadence },
            set: { newCadence in
              mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].cadence = newCadence }
            }
          )) {
            ForEach(StepAgitationCadence.allCases) { cadence in
              Text(cadence.rawValue).tag(cadence)
            }
          }
        }

        Picker("Pour-Out Warning", selection: Binding(
          get: { step.pourOutWarningSeconds },
          set: { newWarn in
            mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].pourOutWarningSeconds = newWarn }
          }
        )) {
          ForEach(pourOutWarningOptions, id: \.self) { secs in
            Text(secs == 0 ? "Off" : "\(secs)s before end").tag(secs)
          }
        }

        TextField("Step Note / Voice Cue", text: Binding(
          get: { step.note },
          set: { newNote in
            mutateTemperatureSteps(profileIndex: pIdx) { $0[stepIdx].note = newNote }
          }
        ))
        .font(.caption)
        .textFieldStyle(.roundedBorder)
      }
      .padding(.vertical, 4)
    }

    Menu {
      ForEach(WorkflowStepCategory.allCases) { cat in
        Button(cat.rawValue) {
          mutateTemperatureSteps(profileIndex: pIdx) { list in
            list.append(WorkflowStep(
              id: UUID(),
              category: cat,
              customTitle: cat.rawValue,
              durationSeconds: cat.defaultDurationSeconds,
              tabularGrainDurationSeconds: cat.defaultTabularDurationSeconds,
              cadence: cat.defaultCadence,
              pourOutWarningSeconds: workflow.defaultPourOutWarningSeconds,
              note: cat.defaultNote
            ))
          }
        }
      }
    } label: {
      Label("Add Step for \(workflow.temperatureProfiles[pIdx].formattedTemp)…", systemImage: "plus.circle")
    }
  }

  private func mutateTemperatureSteps(profileIndex pIdx: Int, _ transform: (inout [WorkflowStep]) -> Void) {
    store.updateFilmWorkflow { wf in
      guard wf.temperatureProfiles.indices.contains(pIdx) else { return }
      var current = wf.temperatureProfiles[pIdx].customSteps ?? wf.baseSteps.map { step in
        var copy = step
        copy.id = UUID()
        return copy
      }
      transform(&current)
      wf.temperatureProfiles[pIdx].customSteps = current
    }
  }

  private func durationPicker(seconds: Binding<Int>) -> some View {
    let mins = seconds.wrappedValue / 60
    let secs = seconds.wrappedValue % 60
    return HStack(spacing: 4) {
      Picker("Min", selection: Binding(
        get: { mins },
        set: { newM in seconds.wrappedValue = max(5, (newM * 60) + secs) }
      )) {
        ForEach(0..<60, id: \.self) { m in
          Text(String(format: "%02dm", m)).tag(m)
        }
      }
      .labelsHidden()
      .frame(width: 68)

      Picker("Sec", selection: Binding(
        get: { secs },
        set: { newS in seconds.wrappedValue = max(5, (mins * 60) + newS) }
      )) {
        ForEach(stride(from: 0, to: 60, by: 5).map { $0 }, id: \.self) { s in
          Text(String(format: "%02ds", s)).tag(s)
        }
      }
      .labelsHidden()
      .frame(width: 68)
    }
  }

  private func formatMMSS(_ seconds: Int) -> String {
    let clamped = max(0, seconds)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
  }
}
