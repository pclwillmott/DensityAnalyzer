// -----------------------------------------------------------------------------
// DevelopmentWorkflowEditorView.swift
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
//   27/12/2026  Paul Willmott - DevelopmentWorkflowEditorView.swift created with
//                               commercial/cookbook fixer catalog, single vs.
//                               two-bath fixing, tabular-grain timing & step
//                               builder
//   27/12/2026  Paul Willmott - Added configurable defaultPourOutWarningSeconds
//                               for large-tank drain times & synced per-step
//                               warnings
//   28/12/2026  Paul Willmott - Removed Two-Bath Fixer Roll Counter & Duplicate
//                               button, enabled Developer step note & warning
//                               editing, and tightened right panel width
//   30/12/2026  Paul Willmott - Renamed DevelopmentWorkflowDetailForm to
//                               ProcessTemplateDetailForm & aligned labels to
//                               Film Strip terminology
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct ProcessTemplateDetailForm: View {
  @Binding var template: ProcessTemplate

  var body: some View {
    let tpl = template
    let fixer = tpl.fixerPreset

    Form {
      Section {
        SettingsHeaderCard(
          systemImage: "timer",
          tint: .orange,
          title: "Process Templates",
          subtitle: "Configure reusable darkroom chemical sequences, fixer baths, agitation cadences, and pour-out warnings."
        )
      }

      Section("Template Details") {
        TextField("Template Name", text: Binding(
          get: { template.name },
          set: { template.name = $0 }
        ))

        TextField("Notes", text: Binding(
          get: { template.notes },
          set: { template.notes = $0 }
        ), prompt: Text("Optional darkroom notes"))

        Toggle("Sync Developer Time & Agitation from Active Film Strip", isOn: Binding(
          get: { template.syncDeveloperFromActiveDataset },
          set: { template.syncDeveloperFromActiveDataset = $0 }
        ))

        Picker("Default Pour-Out Warning", selection: Binding(
          get: { template.defaultPourOutWarningSeconds },
          set: { newSec in
            let previousDefault = template.defaultPourOutWarningSeconds
            template.defaultPourOutWarningSeconds = newSec
            for i in template.steps.indices {
              if template.steps[i].pourOutWarningSeconds == previousDefault {
                template.steps[i].pourOutWarningSeconds = newSec
              }
            }
          }
        )) {
          ForEach([0, 5, 10, 15, 20, 30, 45, 60], id: \Int.self) { sec in
            Text(sec == 0 ? "Off (0s)" : "\(sec) seconds before end").tag(sec)
          }
        }
      }

      Section("Fixer Chemistry & Bath Configuration") {
        Picker("Fixer Chemistry", selection: Binding(
          get: { template.fixerPresetID },
          set: { newID in
            template.fixerPresetID = newID
            applyFixerChemistry()
          }
        )) {
          ForEach(FixerCatalog.catalog) { preset in
            Text(preset.name).tag(preset.id)
          }
        }

        Toggle("Two-Bath Archival Fixing", isOn: Binding(
          get: { template.isTwoBathFixing },
          set: { newVal in
            template.isTwoBathFixing = newVal
            applyFixerChemistry()
          }
        ))

        VStack(alignment: .leading, spacing: 4) {
          Text("Chemistry Class: \(fixer.chemistryClass.rawValue)")
            .font(.caption.weight(.medium))

          if tpl.isTwoBathFixing {
            Text("Two-Bath Timing: \(formatMMSS(fixer.cubicTwoBathSecondsPerBath)) Bath 1 + \(formatMMSS(fixer.cubicTwoBathSecondsPerBath)) Bath 2 (Tabular-Grain T-Max/Delta: \(formatMMSS(fixer.tabularTwoBathSecondsPerBath)) each)")
              .font(.caption)
              .foregroundColor(.secondary)
          } else {
            Text("Single-Bath Timing: \(formatMMSS(fixer.cubicSingleBathSeconds)) Cubic-Grain  •  \(formatMMSS(fixer.tabularSingleBathSeconds)) Tabular-Grain (T-Max / Delta)")
              .font(.caption)
              .foregroundColor(.secondary)
          }

          Text(fixer.notes)
            .font(.caption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
      }

      Section {
        ForEach(Array(tpl.steps.enumerated()), id: \.element.id) { idx, step in
          let isSyncedDev = (step.category == .developerBathA && tpl.syncDeveloperFromActiveDataset)

          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
              Text("\(idx + 1).")
                .font(.caption.monospacedDigit().bold())
                .foregroundColor(.secondary)

              Picker("Stage", selection: Binding(
                get: { template.steps[idx].category },
                set: { newCat in
                  template.steps[idx].category = newCat
                  template.steps[idx].customTitle = newCat.rawValue
                  template.steps[idx].durationSeconds = newCat.defaultDurationSeconds
                  template.steps[idx].tabularGrainDurationSeconds = newCat.defaultTabularDurationSeconds
                  template.steps[idx].cadence = newCat.defaultCadence
                  template.steps[idx].note = newCat.defaultNote
                }
              )) {
                ForEach(WorkflowStepCategory.allCases) { cat in
                  Text(cat.rawValue).tag(cat)
                }
              }
              .labelsHidden()
              .frame(width: 195)
              .disabled(isSyncedDev)

              if isSyncedDev {
                Text("Synced with Film Strip")
                  .font(.caption.weight(.medium))
                  .foregroundColor(.secondary)
              }

              Spacer(minLength: 4)

              Button {
                guard idx > 0 else { return }
                template.steps.swapAt(idx, idx - 1)
              } label: {
                Image(systemName: "arrow.up")
              }
              .buttonStyle(.borderless)
              .disabled(idx == 0)

              Button {
                guard idx + 1 < template.steps.count else { return }
                template.steps.swapAt(idx, idx + 1)
              } label: {
                Image(systemName: "arrow.down")
              }
              .buttonStyle(.borderless)
              .disabled(idx + 1 >= template.steps.count)

              Button(role: .destructive) {
                guard template.steps.count > 1 else { return }
                template.steps.remove(at: idx)
              } label: {
                Image(systemName: "trash")
              }
              .buttonStyle(.borderless)
              .disabled(isSyncedDev || template.steps.count <= 1)
            }

            if !isSyncedDev {
              TextField("Step Title", text: Binding(
                get: { template.steps[idx].customTitle },
                set: { template.steps[idx].customTitle = $0 }
              ))
              .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 10) {
              if isSyncedDev {
                Text("Time & Agitation synced from film strip")
                  .font(.caption)
                  .foregroundColor(.secondary)
              } else {
                HStack(spacing: 4) {
                  Text("Time:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                  Picker("Minutes", selection: Binding(
                    get: { template.steps[idx].durationSeconds / 60 },
                    set: { newMin in
                      let s = template.steps[idx].durationSeconds % 60
                      template.steps[idx].durationSeconds = max(5, newMin * 60 + s)
                    }
                  )) {
                    ForEach(0..<60, id: \Int.self) { m in
                      Text(String(format: "%02dm", m)).tag(m)
                    }
                  }
                  .labelsHidden()
                  .frame(width: 68)

                  Picker("Seconds", selection: Binding(
                    get: { template.steps[idx].durationSeconds % 60 },
                    set: { newSec in
                      let m = template.steps[idx].durationSeconds / 60
                      template.steps[idx].durationSeconds = max(5, m * 60 + newSec)
                    }
                  )) {
                    ForEach(0..<60, id: \Int.self) { s in
                      Text(String(format: "%02ds", s)).tag(s)
                    }
                  }
                  .labelsHidden()
                  .frame(width: 68)
                }

                Picker("Agitation", selection: Binding(
                  get: { template.steps[idx].cadence },
                  set: { newCad in
                    template.steps[idx].cadence = newCad
                  }
                )) {
                  ForEach(StepAgitationCadence.allCases) { cad in
                    Text(cad.rawValue).tag(cad)
                  }
                }
                .labelsHidden()
                .frame(minWidth: 160, maxWidth: 240)
              }

              Spacer(minLength: 4)

              HStack(spacing: 4) {
                Text("Warn:")
                  .font(.caption)
                  .foregroundColor(.secondary)
                Picker("Warn", selection: Binding(
                  get: { template.steps[idx].pourOutWarningSeconds },
                  set: { template.steps[idx].pourOutWarningSeconds = $0 }
                )) {
                  ForEach([0, 5, 10, 15, 20, 30, 45, 60], id: \Int.self) { sec in
                    Text("\(sec)s").tag(sec)
                  }
                }
                .labelsHidden()
                .frame(width: 68)
              }
            }

            TextField("Step Note", text: Binding(
              get: { template.steps[idx].note },
              set: { template.steps[idx].note = $0 }
            ), prompt: Text("Optional step note"))
            .textFieldStyle(.roundedBorder)
            .font(.caption)
          }
          .padding(.vertical, 4)
        }

        Button {
          let warnSec = template.defaultPourOutWarningSeconds
          template.steps.append(WorkflowStep(
            id: UUID(),
            category: .interimRinse,
            customTitle: "Water Rinse",
            durationSeconds: 60,
            tabularGrainDurationSeconds: nil,
            cadence: .continuous,
            pourOutWarningSeconds: warnSec,
            note: ""
          ))
        } label: {
          Label("Add Processing Step", systemImage: "plus.circle")
        }
      } header: {
        Text("Processing Sequence (\(tpl.steps.count) Steps)")
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
  }

  private func applyFixerChemistry() {
    let preset = template.fixerPreset
    let twoBath = template.isTwoBathFixing
    let warnSec = template.defaultPourOutWarningSeconds
    let chosenFixerCadence = ProcessTemplateStore.fixerCadence(for: preset)

    var steps = template.steps
    let insertIndex = steps.firstIndex(where: { $0.category == .fixerBath1 }) ?? steps.count
    steps.removeAll { $0.category == .fixerBath1 || $0.category == .fixerBath2 }

    let replacement: [WorkflowStep]
    if twoBath {
      replacement = [
        WorkflowStep(
          id: UUID(),
          category: .fixerBath1,
          customTitle: "\(preset.name) — Bath 1",
          durationSeconds: preset.cubicTwoBathSecondsPerBath,
          tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
          cadence: chosenFixerCadence,
          pourOutWarningSeconds: warnSec,
          note: "First fixing bath removes ~95% of silver complexes."
        ),
        WorkflowStep(
          id: UUID(),
          category: .fixerBath2,
          customTitle: "\(preset.name) — Bath 2",
          durationSeconds: preset.cubicTwoBathSecondsPerBath,
          tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
          cadence: chosenFixerCadence,
          pourOutWarningSeconds: warnSec,
          note: "Second fresh archival fixing bath."
        )
      ]
    } else {
      replacement = [
        WorkflowStep(
          id: UUID(),
          category: .fixerBath1,
          customTitle: preset.name,
          durationSeconds: preset.cubicSingleBathSeconds,
          tabularGrainDurationSeconds: preset.tabularSingleBathSeconds,
          cadence: chosenFixerCadence,
          pourOutWarningSeconds: warnSec,
          note: preset.notes
        )
      ]
    }

    let safeIndex = min(insertIndex, steps.count)
    steps.insert(contentsOf: replacement, at: safeIndex)
    template.steps = steps
  }

  private func formatMMSS(_ seconds: Int) -> String {
    let clamped = max(0, seconds)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
  }
}

