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
//   27/12/2026  Paul Willmott - DevelopmentWorkflowEditorView.swift created for
//                               building & maintaining darkroom workflows
//   27/12/2026  Paul Willmott - Added workflow-level & per-step Pour-Out
//                               Warning pickers for large-tank drain times
//   28/12/2026  Paul Willmott - Removed "(Fresh)" from Bath 2 title and
//                               removed Two-Bath Rolls Processed section
//   28/12/2026  Paul Willmott - Added optional sheet header & Done button when
//                               presented inside DevelopmentAssistantView
// -----------------------------------------------------------------------------

import SwiftUI

struct DevelopmentWorkflowEditorView: View {
  @Bindable var workflowStore: DevelopmentWorkflowStore
  @Bindable var projectStore: ProjectStore
  var isPresentedAsSheet: Bool = false

  @Environment(\.dismiss) private var dismiss
  @State private var selectedWorkflowID: UUID?

  private let pourOutWarningOptions: [Int] = [0, 5, 10, 15, 20, 25, 30]

  private var selectedIndex: Int? {
    guard let id = selectedWorkflowID else {
      return workflowStore.workflows.isEmpty ? nil : 0
    }
    return workflowStore.workflows.firstIndex(where: { $0.id == id })
  }

  var body: some View {
    VStack(spacing: 0) {
      if isPresentedAsSheet {
        HStack {
          Text("Development Workflow Assistant")
            .font(.headline)
          Spacer()
          Button("Done") {
            dismiss()
          }
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(NSColor.controlBackgroundColor))

        Divider()
      }

      HSplitView {
        VStack(spacing: 0) {
          List(selection: $selectedWorkflowID) {
            ForEach(workflowStore.workflows) { wf in
              VStack(alignment: .leading, spacing: 2) {
                Text(wf.name)
                  .font(.body.weight(.medium))
                  .lineLimit(1)
                Text("\(wf.steps.count) steps • \(wf.fixerPreset.name)")
                  .font(.caption)
                  .foregroundColor(.secondary)
                  .lineLimit(1)
              }
              .tag(wf.id)
              .padding(.vertical, 2)
              .contextMenu {
                Button("Duplicate") {
                  let copy = workflowStore.duplicateWorkflow(wf)
                  selectedWorkflowID = copy.id
                }
                Button("Delete", role: .destructive) {
                  workflowStore.deleteWorkflow(wf.id)
                  selectedWorkflowID = workflowStore.workflows.first?.id
                }
                .disabled(workflowStore.workflows.count <= 1)
              }
            }
          }
          .listStyle(.sidebar)

          Divider()

          HStack(spacing: 8) {
            Button {
              let added = workflowStore.addWorkflow()
              selectedWorkflowID = added.id
            } label: {
              Image(systemName: "plus")
            }
            .help("New Workflow")

            Button {
              if let id = selectedWorkflowID {
                workflowStore.deleteWorkflow(id)
                selectedWorkflowID = workflowStore.workflows.first?.id
              }
            } label: {
              Image(systemName: "minus")
            }
            .disabled(workflowStore.workflows.count <= 1 || selectedWorkflowID == nil)
            .help("Delete Selected Workflow")

            Spacer()

            Button("Reset Defaults") {
              workflowStore.resetToDefaults()
              selectedWorkflowID = workflowStore.workflows.first?.id
            }
            .font(.caption)
          }
          .padding(8)
          .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(minWidth: 250, idealWidth: 275, maxWidth: 340)

        Group {
          if let idx = selectedIndex, workflowStore.workflows.indices.contains(idx) {
            workflowDetailForm(index: idx)
          } else {
            Text("Select or create a development workflow")
              .foregroundColor(.secondary)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
        }
        .frame(minWidth: 560, idealWidth: 640)
      }
    }
    .frame(minWidth: 840, idealWidth: 920, minHeight: 640, idealHeight: 700)
    .onAppear {
      if selectedWorkflowID == nil {
        selectedWorkflowID = workflowStore.recommendedWorkflow(for: projectStore.activeDataset).id
      }
    }
  }
  @ViewBuilder
  private func workflowDetailForm(index idx: Int) -> some View {
    let wf = workflowStore.workflows[idx]
    let activeDataset = projectStore.activeDataset
    let activeFilm = activeDataset?.metadata.filmStock ?? "Ilford FP4 Plus 125"
    let activeGrain = EmulsionGrainType.classify(filmStock: activeFilm)
    let activeDev = activeDataset?.metadata.developer ?? "Ilford ID-11 (1+1)"

    Form {
      Section("Active Dataset Context (Auto-Synced at Runtime)") {
        if let ds = activeDataset {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              Text("\(ds.metadata.filmStock) (\(activeGrain.rawValue))")
                .font(.callout.weight(.semibold))
              Text("\(ds.metadata.developer) • \(ds.metadata.devTime) @ \(ds.metadata.formattedTemp) • \(ds.metadata.agitation.rawValue)")
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer()
          }
        } else {
          Text("No active project open — Developer step will use default time until a roll is active.")
            .font(.caption)
            .foregroundColor(.secondary)
        }
      }

      Section("Workflow Identity & Chemistry") {
        TextField("Workflow Name", text: $workflowStore.workflows[idx].name)
        TextField("Darkroom Notes", text: $workflowStore.workflows[idx].notes)

        Toggle("Sync Developer Name, Time & Agitation from Active Dataset", isOn: $workflowStore.workflows[idx].syncDeveloperFromActiveDataset)

        Picker("Pour-Out Warning", selection: $workflowStore.workflows[idx].defaultPourOutWarningSeconds) {
          ForEach(pourOutWarningOptions, id: \.self) { secs in
            Text(secs == 0 ? "Off" : "\(secs) seconds before end").tag(secs)
          }
        }
        .onChange(of: workflowStore.workflows[idx].defaultPourOutWarningSeconds) {
          let newWarn = workflowStore.workflows[idx].defaultPourOutWarningSeconds
          for sIdx in workflowStore.workflows[idx].steps.indices {
            workflowStore.workflows[idx].steps[sIdx].pourOutWarningSeconds = newWarn
          }
        }

        Picker("Fixer Chemistry", selection: $workflowStore.workflows[idx].fixerPresetID) {
          ForEach(FixerCatalogGroup.allCases, id: \.self) { group in
            Section(group.rawValue) {
              ForEach(FixerPreset.catalog.filter { $0.group == group }) { preset in
                Text(preset.name).tag(preset.id)
              }
            }
          }
        }
        .onChange(of: workflowStore.workflows[idx].fixerPresetID) {
          applyFixerDurations(index: idx)
        }

        Toggle("Two-Bath Archival Fixing (Bath 1 + Bath 2)", isOn: $workflowStore.workflows[idx].isTwoBathFixing)
          .onChange(of: workflowStore.workflows[idx].isTwoBathFixing) {
            rebuildFixingSteps(index: idx)
          }

        if activeDev.lowercased().contains("pyro") && wf.fixerPreset.chemistryClass.isAcidic {
          Label("Advisory: Acidic fixer can strip Pyro image stain. Alkaline/Neutral TF-4, TF-5, TF-2, or TF-3 is recommended.", systemImage: "exclamationmark.triangle.fill")
            .font(.caption)
            .foregroundColor(.orange)
        } else {
          Text(wf.fixerPreset.notes)
            .font(.caption)
            .foregroundColor(.secondary)
        }
      }

      Section("Quick Stage Setup") {
        let hasPreSoak = wf.steps.contains { $0.category == .preSoak }
        let usesWaterStop = wf.steps.contains { $0.category == .waterRinseStop }
        let hasHypoClear = wf.steps.contains { $0.category == .hypoClear }
        let usesModifiedIlfordWash = wf.steps.contains {
          $0.category == .finalWash && $0.cadence.isModifiedIlfordWashStage
        }

        Toggle("Include Tempered Water Pre-Soak (1:30)", isOn: Binding(
          get: { hasPreSoak },
          set: { enabled in togglePreSoak(index: idx, enabled: enabled) }
        ))

        Picker("Stop Stage", selection: Binding(
          get: { usesWaterStop ? 1 : 0 },
          set: { mode in setStopStage(index: idx, useWaterRinse: mode == 1) }
        )) {
          Text("Acid Stop Bath (1:00)").tag(0)
          Text("Water Rinse / Flush (1:30 — Pyro / Carbonate)").tag(1)
        }

        Toggle("Include Hypo Clearing Agent (2:00)", isOn: Binding(
          get: { hasHypoClear },
          set: { enabled in toggleHypoClear(index: idx, enabled: enabled) }
        ))

        Picker("Final Wash Method", selection: Binding(
          get: { usesModifiedIlfordWash ? 0 : 1 },
          set: { mode in setWashMethod(index: idx, modifiedIlford: mode == 0) }
        )) {
          Text("Modified Ilford 3-Stage (Three 5:00 Spacebar-gated stand stages)").tag(0)
          Text("Continuous Running Water Wash").tag(1)
        }
      }

      Section("Ordered Processing Steps (\(wf.steps.count))") {
        ForEach(Array(wf.steps.enumerated()), id: \.element.id) { stepIdx, step in
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              Text("\(stepIdx + 1).")
                .font(.callout.monospacedDigit().bold())
                .foregroundColor(.secondary)

              TextField("Step Title", text: $workflowStore.workflows[idx].steps[stepIdx].customTitle)
                .textFieldStyle(.roundedBorder)

              Spacer()

              Button {
                moveStep(workflowIndex: idx, from: stepIdx, direction: -1)
              } label: {
                Image(systemName: "arrow.up")
              }
              .buttonStyle(.borderless)
              .disabled(stepIdx == 0)

              Button {
                moveStep(workflowIndex: idx, from: stepIdx, direction: 1)
              } label: {
                Image(systemName: "arrow.down")
              }
              .buttonStyle(.borderless)
              .disabled(stepIdx >= wf.steps.count - 1)

              Button(role: .destructive) {
                workflowStore.workflows[idx].steps.remove(at: stepIdx)
              } label: {
                Image(systemName: "trash")
              }
              .buttonStyle(.borderless)
              .disabled(wf.steps.count <= 1)
            }

            if step.category == .developerBathA && wf.syncDeveloperFromActiveDataset {
              Text("Duration & Agitation synced automatically from active dataset's Developer settings.")
                .font(.caption)
                .foregroundColor(.accentColor)
            } else {
              HStack(spacing: 12) {
                LabeledContent("Cubic-Grain") {
                  durationPicker(seconds: $workflowStore.workflows[idx].steps[stepIdx].durationSeconds)
                }

                if step.category == .fixerBath1 || step.category == .fixerBath2 || step.category == .finalWash {
                  LabeledContent("T-Max / Delta") {
                    durationPicker(seconds: Binding(
                      get: { step.tabularGrainDurationSeconds ?? step.durationSeconds },
                      set: { workflowStore.workflows[idx].steps[stepIdx].tabularGrainDurationSeconds = $0 }
                    ))
                  }
                }
              }

              Picker("Agitation", selection: $workflowStore.workflows[idx].steps[stepIdx].cadence) {
                ForEach(StepAgitationCadence.allCases) { cadence in
                  Text(cadence.rawValue).tag(cadence)
                }
              }
            }

            Picker("Pour-Out Warning", selection: $workflowStore.workflows[idx].steps[stepIdx].pourOutWarningSeconds) {
              ForEach(pourOutWarningOptions, id: \.self) { secs in
                Text(secs == 0 ? "Off" : "\(secs)s before end").tag(secs)
              }
            }

            TextField("Step Note / Voice Cue", text: $workflowStore.workflows[idx].steps[stepIdx].note)
              .font(.caption)
              .textFieldStyle(.roundedBorder)
          }
          .padding(.vertical, 4)
        }

        Menu {
          ForEach(WorkflowStepCategory.allCases) { cat in
            Button(cat.rawValue) {
              let newStep = WorkflowStep(
                id: UUID(),
                category: cat,
                customTitle: cat.rawValue,
                durationSeconds: cat.defaultDurationSeconds,
                tabularGrainDurationSeconds: cat.defaultTabularDurationSeconds,
                cadence: cat.defaultCadence,
                pourOutWarningSeconds: wf.defaultPourOutWarningSeconds,
                note: cat.defaultNote
              )
              workflowStore.workflows[idx].steps.append(newStep)
            }
          }
        } label: {
          Label("Add Processing Step…", systemImage: "plus.circle")
        }
      }
    }
    .formStyle(.grouped)
    .controlSize(.regular)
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

  private func moveStep(workflowIndex: Int, from index: Int, direction: Int) {
    let target = index + direction
    guard workflowStore.workflows[workflowIndex].steps.indices.contains(index),
          workflowStore.workflows[workflowIndex].steps.indices.contains(target) else { return }
    let item = workflowStore.workflows[workflowIndex].steps.remove(at: index)
    workflowStore.workflows[workflowIndex].steps.insert(item, at: target)
  }

  private func applyFixerDurations(index idx: Int) {
    let wf = workflowStore.workflows[idx]
    let preset = wf.fixerPreset
    for sIdx in workflowStore.workflows[idx].steps.indices {
      let cat = workflowStore.workflows[idx].steps[sIdx].category
      if cat == .fixerBath1 {
        workflowStore.workflows[idx].steps[sIdx].customTitle = wf.isTwoBathFixing
          ? "\(preset.name) — Bath 1"
          : preset.name
        workflowStore.workflows[idx].steps[sIdx].durationSeconds = wf.isTwoBathFixing
          ? preset.cubicTwoBathSecondsPerBath
          : preset.cubicSingleBathSeconds
        workflowStore.workflows[idx].steps[sIdx].tabularGrainDurationSeconds = wf.isTwoBathFixing
          ? preset.tabularTwoBathSecondsPerBath
          : preset.tabularSingleBathSeconds
      } else if cat == .fixerBath2 {
        workflowStore.workflows[idx].steps[sIdx].customTitle = "\(preset.name) — Bath 2"
        workflowStore.workflows[idx].steps[sIdx].durationSeconds = preset.cubicTwoBathSecondsPerBath
        workflowStore.workflows[idx].steps[sIdx].tabularGrainDurationSeconds = preset.tabularTwoBathSecondsPerBath
      }
    }
  }

  private func rebuildFixingSteps(index idx: Int) {
    let wf = workflowStore.workflows[idx]
    let preset = wf.fixerPreset
    let warnSecs = wf.defaultPourOutWarningSeconds
    let insertAt = workflowStore.workflows[idx].steps.firstIndex { $0.category == .fixerBath1 }
      ?? workflowStore.workflows[idx].steps.count
    workflowStore.workflows[idx].steps.removeAll { $0.category == .fixerBath1 || $0.category == .fixerBath2 }

    if wf.isTwoBathFixing {
      let bath1 = WorkflowStep(
        id: UUID(),
        category: .fixerBath1,
        customTitle: "\(preset.name) — Bath 1",
        durationSeconds: preset.cubicTwoBathSecondsPerBath,
        tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
        cadence: .ilfordStandard,
        pourOutWarningSeconds: warnSecs,
        note: "First fixing bath removes ~95% of silver complexes."
      )
      let bath2 = WorkflowStep(
        id: UUID(),
        category: .fixerBath2,
        customTitle: "\(preset.name) — Bath 2",
        durationSeconds: preset.cubicTwoBathSecondsPerBath,
        tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
        cadence: .ilfordStandard,
        pourOutWarningSeconds: warnSecs,
        note: "Second fresh archival fixing bath."
      )
      let safeIdx = min(insertAt, workflowStore.workflows[idx].steps.count)
      workflowStore.workflows[idx].steps.insert(contentsOf: [bath1, bath2], at: safeIdx)
    } else {
      let single = WorkflowStep(
        id: UUID(),
        category: .fixerBath1,
        customTitle: preset.name,
        durationSeconds: preset.cubicSingleBathSeconds,
        tabularGrainDurationSeconds: preset.tabularSingleBathSeconds,
        cadence: .ilfordStandard,
        pourOutWarningSeconds: warnSecs,
        note: preset.notes
      )
      let safeIdx = min(insertAt, workflowStore.workflows[idx].steps.count)
      workflowStore.workflows[idx].steps.insert(single, at: safeIdx)
    }
  }

  private func togglePreSoak(index idx: Int, enabled: Bool) {
    let warnSecs = workflowStore.workflows[idx].defaultPourOutWarningSeconds
    if enabled {
      if !workflowStore.workflows[idx].steps.contains(where: { $0.category == .preSoak }) {
        let step = WorkflowStep(
          id: UUID(),
          category: .preSoak,
          customTitle: "Tempered Water Pre-Soak",
          durationSeconds: 90,
          tabularGrainDurationSeconds: nil,
          cadence: .initialContinuousThenRest,
          pourOutWarningSeconds: warnSecs,
          note: WorkflowStepCategory.preSoak.defaultNote
        )
        workflowStore.workflows[idx].steps.insert(step, at: 0)
      }
    } else {
      workflowStore.workflows[idx].steps.removeAll { $0.category == .preSoak }
    }
  }

  private func setStopStage(index idx: Int, useWaterRinse: Bool) {
    let warnSecs = workflowStore.workflows[idx].defaultPourOutWarningSeconds
    let insertAt = workflowStore.workflows[idx].steps.firstIndex {
      $0.category == .acidStopBath || $0.category == .waterRinseStop
    } ?? min(1, workflowStore.workflows[idx].steps.count)
    workflowStore.workflows[idx].steps.removeAll {
      $0.category == .acidStopBath || $0.category == .waterRinseStop
    }
    let replacement = WorkflowStep(
      id: UUID(),
      category: useWaterRinse ? .waterRinseStop : .acidStopBath,
      customTitle: useWaterRinse ? "Water Rinse Stop (3 Changes)" : "Acid Stop Bath",
      durationSeconds: useWaterRinse ? 90 : 60,
      tabularGrainDurationSeconds: nil,
      cadence: .continuous,
      pourOutWarningSeconds: warnSecs,
      note: useWaterRinse ? WorkflowStepCategory.waterRinseStop.defaultNote : WorkflowStepCategory.acidStopBath.defaultNote
    )
    let safeIdx = min(insertAt, workflowStore.workflows[idx].steps.count)
    workflowStore.workflows[idx].steps.insert(replacement, at: safeIdx)
  }

  private func toggleHypoClear(index idx: Int, enabled: Bool) {
    let warnSecs = workflowStore.workflows[idx].defaultPourOutWarningSeconds
    if enabled {
      guard !workflowStore.workflows[idx].steps.contains(where: { $0.category == .hypoClear }) else { return }
      let washIdx = workflowStore.workflows[idx].steps.firstIndex { $0.category == .finalWash }
        ?? workflowStore.workflows[idx].steps.count
      let rinse = WorkflowStep(
        id: UUID(),
        category: .interimRinse,
        customTitle: "Interim Water Rinse",
        durationSeconds: 60,
        tabularGrainDurationSeconds: nil,
        cadence: .continuous,
        pourOutWarningSeconds: warnSecs,
        note: WorkflowStepCategory.interimRinse.defaultNote
      )
      let hca = WorkflowStep(
        id: UUID(),
        category: .hypoClear,
        customTitle: "Hypo Clearing Agent",
        durationSeconds: 120,
        tabularGrainDurationSeconds: nil,
        cadence: .gentleEveryMinute,
        pourOutWarningSeconds: warnSecs,
        note: WorkflowStepCategory.hypoClear.defaultNote
      )
      workflowStore.workflows[idx].steps.insert(contentsOf: [rinse, hca], at: washIdx)
    } else {
      workflowStore.workflows[idx].steps.removeAll {
        $0.category == .interimRinse || $0.category == .hypoClear
      }
    }
  }

  private func setWashMethod(index idx: Int, modifiedIlford: Bool) {
    let wf = workflowStore.workflows[idx]
    let fixer = wf.fixerPreset
    let warnSecs = wf.defaultPourOutWarningSeconds
    let hasHCA = wf.steps.contains { $0.category == .hypoClear }
    let insertAt = workflowStore.workflows[idx].steps.firstIndex { $0.category == .finalWash }
      ?? workflowStore.workflows[idx].steps.count

    workflowStore.workflows[idx].steps.removeAll { $0.category == .finalWash }

    let replacementSteps: [WorkflowStep]
    if modifiedIlford {
      replacementSteps = DevelopmentWorkflowStore.modifiedIlfordWashSteps(pourOutWarningSeconds: warnSecs)
    } else {
      let cubicWash = hasHCA ? 300 : (fixer.chemistryClass.containsHardener ? 1200 : 600)
      let tabWash = hasHCA ? 420 : (fixer.chemistryClass.containsHardener ? 1500 : 900)
      replacementSteps = [
        WorkflowStep(
          id: UUID(),
          category: .finalWash,
          customTitle: "Running Water Archival Wash",
          durationSeconds: cubicWash,
          tabularGrainDurationSeconds: tabWash,
          cadence: .runningWater,
          pourOutWarningSeconds: warnSecs,
          note: WorkflowStepCategory.finalWash.defaultNote
        )
      ]
    }

    let safeIdx = min(insertAt, workflowStore.workflows[idx].steps.count)
    workflowStore.workflows[idx].steps.insert(contentsOf: replacementSteps, at: safeIdx)
  }
}
