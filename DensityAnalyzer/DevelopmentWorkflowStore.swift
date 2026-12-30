// -----------------------------------------------------------------------------
// DevelopmentWorkflowStore.swift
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
//   27/12/2026  Paul Willmott - DevelopmentWorkflowStore.swift created with
//                               JSON persistence, built-in presets & two-bath
//                               fixer roll tracking
//   27/12/2026  Paul Willmott - Passed configurable pourOutWarningSeconds into
//                               built-in & custom workflow step builders
//   28/12/2026  Paul Willmott - Removed "(Fresh)" from two-bath fixer Bath 2
//                               title & removed two-bath roll counter methods
//   30/12/2026  Paul Willmott - Renamed DevelopmentWorkflowStore to
//                               ProcessTemplateStore to match UI terminology
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI

@MainActor
@Observable
final class ProcessTemplateStore {
  var templates: [ProcessTemplate] = [] {
    didSet { save() }
  }

  private static let seededKey = "com.densityanalyzer.hasSeededWorkflowTemplates.v1"

  private static var storageURL: URL {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = appSupport.appendingPathComponent("DensityAnalyzer", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("Workflows.json")
  }

  init() {
    if let data = try? Data(contentsOf: Self.storageURL),
       let decoded = try? JSONDecoder().decode([ProcessTemplate].self, from: data),
       !decoded.isEmpty {
      self.templates = decoded
    } else if !UserDefaults.standard.bool(forKey: Self.seededKey) {
      self.templates = Self.defaultTemplates
      UserDefaults.standard.set(true, forKey: Self.seededKey)
      save()
    } else {
      self.templates = Self.defaultTemplates
      save()
    }
  }

  func recommendedTemplate(for dataset: DensityDataset?) -> ProcessTemplate {
    recommendedTemplate(forDeveloper: dataset?.metadata.developer ?? "")
  }

  func recommendedTemplate(forDeveloper developerName: String) -> ProcessTemplate {
    let devLower = developerName.lowercased()
    if devLower.contains("diafine"),
       let twoBathDev = templates.first(where: { $0.steps.contains(where: { $0.category == .developerBathB }) }) {
      return twoBathDev
    }
    if devLower.contains("pmk") || devLower.contains("pyro"),
       let pyroFlow = templates.first(where: { $0.steps.contains(where: { $0.category == .waterRinseStop }) }) {
      return pyroFlow
    }
    return templates.first ?? Self.defaultTemplates[0]
  }

  func addTemplate() -> ProcessTemplate {
    let fixer = FixerCatalog.preset(for: "ilford_rapid")
    let defaultPourOut = 10
    let created = ProcessTemplate(
      id: UUID(),
      name: "Custom Process Template \(templates.count + 1)",
      notes: "",
      fixerPresetID: fixer.id,
      isTwoBathFixing: false,
      syncDeveloperFromActiveDataset: true,
      defaultPourOutWarningSeconds: defaultPourOut,
      steps: Self.standardSteps(
        includePreSoak: false,
        useWaterStop: false,
        fixer: fixer,
        twoBathFix: false,
        includeHypoClear: false,
        useModifiedIlfordWash: true,
        pourOutWarningSeconds: defaultPourOut
      )
    )
    templates.append(created)
    return created
  }

  func duplicateTemplate(_ template: ProcessTemplate) -> ProcessTemplate {
    var copy = template
    copy.id = UUID()
    copy.name = "\(template.name) Copy"
    copy.steps = template.steps.map { step in
      var s = step
      s.id = UUID()
      return s
    }
    templates.append(copy)
    return copy
  }

  func deleteTemplate(_ id: UUID) {
    guard templates.count > 1 else { return }
    templates.removeAll { $0.id == id }
  }

  func resetToDefaults() {
    templates = Self.defaultTemplates
    UserDefaults.standard.set(true, forKey: Self.seededKey)
  }

  private func save() {
    guard let data = try? JSONEncoder().encode(templates) else { return }
    try? data.write(to: Self.storageURL, options: .atomic)
  }
  static func fixerCadence(for fixer: FixerPreset) -> StepAgitationCadence {
    if fixer.chemistryClass.isAlkalineOrNeutral {
      return .alkalineFixerGentle
    }
    if fixer.name.lowercased().contains("kodak") {
      return .kodakFixerHCA
    }
    return .ilfordStandard
  }

  static func modifiedIlfordWashSteps(pourOutWarningSeconds: Int = 10) -> [WorkflowStep] {
    [
      WorkflowStep(
        id: UUID(),
        category: .finalWash,
        customTitle: "Ilford Wash — Stage 1 (5 Inv + 5m Stand)",
        durationSeconds: 300,
        tabularGrainDurationSeconds: 300,
        cadence: .modifiedIlfordWashStage1,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: "Fill with fresh tempered water, perform 5 inversions, then press Spacebar for 5:00 diffusion stand."
      ),
      WorkflowStep(
        id: UUID(),
        category: .finalWash,
        customTitle: "Ilford Wash — Stage 2 (10 Inv + 5m Stand)",
        durationSeconds: 300,
        tabularGrainDurationSeconds: 300,
        cadence: .modifiedIlfordWashStage2,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: "Dump water, refill with fresh water, perform 10 inversions, then press Spacebar for 5:00 diffusion stand."
      ),
      WorkflowStep(
        id: UUID(),
        category: .finalWash,
        customTitle: "Ilford Wash — Stage 3 (20 Inv + 5m Stand)",
        durationSeconds: 300,
        tabularGrainDurationSeconds: 300,
        cadence: .modifiedIlfordWashStage3,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: "Dump water, refill with fresh water, perform 20 inversions, then press Spacebar for 5:00 diffusion stand."
      )
    ]
  }
  static func standardSteps(
    includePreSoak: Bool,
    useWaterStop: Bool,
    fixer: FixerPreset,
    twoBathFix: Bool,
    includeHypoClear: Bool,
    useModifiedIlfordWash: Bool,
    pourOutWarningSeconds: Int = 10
  ) -> [WorkflowStep] {
    var list: [WorkflowStep] = []
    let chosenFixerCadence = fixerCadence(for: fixer)

    if includePreSoak {
      list.append(WorkflowStep(
        id: UUID(),
        category: .preSoak,
        customTitle: "Tempered Water Pre-Soak",
        durationSeconds: 90,
        tabularGrainDurationSeconds: nil,
        cadence: .initialContinuousThenRest,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.preSoak.defaultNote
      ))
    }

    list.append(WorkflowStep(
      id: UUID(),
      category: .developerBathA,
      customTitle: "Developer",
      durationSeconds: 660,
      tabularGrainDurationSeconds: nil,
      cadence: .ilfordStandard,
      pourOutWarningSeconds: pourOutWarningSeconds,
      note: WorkflowStepCategory.developerBathA.defaultNote
    ))

    if useWaterStop {
      list.append(WorkflowStep(
        id: UUID(),
        category: .waterRinseStop,
        customTitle: "Water Rinse Stop (3 Changes)",
        durationSeconds: 90,
        tabularGrainDurationSeconds: nil,
        cadence: .waterRinseFillDump,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.waterRinseStop.defaultNote
      ))
    } else {
      list.append(WorkflowStep(
        id: UUID(),
        category: .acidStopBath,
        customTitle: "Acid Stop Bath",
        durationSeconds: 60,
        tabularGrainDurationSeconds: nil,
        cadence: .continuous,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.acidStopBath.defaultNote
      ))
    }

    if twoBathFix {
      list.append(WorkflowStep(
        id: UUID(),
        category: .fixerBath1,
        customTitle: "\(fixer.name) — Bath 1",
        durationSeconds: fixer.cubicTwoBathSecondsPerBath,
        tabularGrainDurationSeconds: fixer.tabularTwoBathSecondsPerBath,
        cadence: chosenFixerCadence,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: "First fixing bath removes ~95% of silver complexes."
      ))
      list.append(WorkflowStep(
        id: UUID(),
        category: .fixerBath2,
        customTitle: "\(fixer.name) — Bath 2",
        durationSeconds: fixer.cubicTwoBathSecondsPerBath,
        tabularGrainDurationSeconds: fixer.tabularTwoBathSecondsPerBath,
        cadence: chosenFixerCadence,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: "Second fresh archival fixing bath."
      ))
    } else {
      list.append(WorkflowStep(
        id: UUID(),
        category: .fixerBath1,
        customTitle: fixer.name,
        durationSeconds: fixer.cubicSingleBathSeconds,
        tabularGrainDurationSeconds: fixer.tabularSingleBathSeconds,
        cadence: chosenFixerCadence,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: fixer.notes
      ))
    }
    if includeHypoClear && !fixer.chemistryClass.isAlkalineOrNeutral {
      list.append(WorkflowStep(
        id: UUID(),
        category: .interimRinse,
        customTitle: "Interim Water Rinse",
        durationSeconds: 60,
        tabularGrainDurationSeconds: nil,
        cadence: .continuous,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.interimRinse.defaultNote
      ))
      list.append(WorkflowStep(
        id: UUID(),
        category: .hypoClear,
        customTitle: "Hypo Clearing Agent",
        durationSeconds: 120,
        tabularGrainDurationSeconds: nil,
        cadence: .kodakFixerHCA,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.hypoClear.defaultNote
      ))
    }

    if useModifiedIlfordWash {
      list.append(contentsOf: modifiedIlfordWashSteps(pourOutWarningSeconds: pourOutWarningSeconds))
    } else {
      let cubicWash = includeHypoClear ? 300 : (fixer.chemistryClass.containsHardener ? 1200 : 600)
      let tabWash = includeHypoClear ? 420 : (fixer.chemistryClass.containsHardener ? 1500 : 900)
      list.append(WorkflowStep(
        id: UUID(),
        category: .finalWash,
        customTitle: "Running Water Archival Wash",
        durationSeconds: cubicWash,
        tabularGrainDurationSeconds: tabWash,
        cadence: .runningWater,
        pourOutWarningSeconds: pourOutWarningSeconds,
        note: WorkflowStepCategory.finalWash.defaultNote
      ))
    }

    list.append(WorkflowStep(
      id: UUID(),
      category: .wettingAgent,
      customTitle: "Wetting Agent (Photo-Flo / Ilfotol)",
      durationSeconds: 60,
      tabularGrainDurationSeconds: nil,
      cadence: .gentleSwirlNoInversion,
      pourOutWarningSeconds: pourOutWarningSeconds,
      note: WorkflowStepCategory.wettingAgent.defaultNote
    ))

    return list
  }

  static let defaultTemplates: [ProcessTemplate] = {
    let ilfordRapid = FixerCatalog.preset(for: "ilford_rapid")
    let tf4 = FixerCatalog.preset(for: "tf4_alkaline_rapid")

    let standardIlford = ProcessTemplate(
      id: UUID(uuidString: "AAAAAAAA-1111-1111-1111-111111111111")!,
      name: "Standard B&W Tank (Acid Stop & Modified Ilford Wash)",
      notes: "Non-hardening rapid fixer + 3 discrete 5-minute Modified Ilford inversion & stand wash stages.",
      fixerPresetID: ilfordRapid.id,
      isTwoBathFixing: false,
      syncDeveloperFromActiveDataset: true,
      defaultPourOutWarningSeconds: 10,
      steps: standardSteps(
        includePreSoak: false,
        useWaterStop: false,
        fixer: ilfordRapid,
        twoBathFix: false,
        includeHypoClear: false,
        useModifiedIlfordWash: true,
        pourOutWarningSeconds: 10
      )
    )

    let archivalTwoBath = ProcessTemplate(
      id: UUID(uuidString: "BBBBBBBB-2222-2222-2222-222222222222")!,
      name: "Archival B&W (Two-Bath Fixer + Hypo Clear)",
      notes: "Two-bath rapid fixing for maximum permanence and fixer economy, followed by Hypo Clearing Agent and running wash.",
      fixerPresetID: ilfordRapid.id,
      isTwoBathFixing: true,
      syncDeveloperFromActiveDataset: true,
      defaultPourOutWarningSeconds: 10,
      steps: standardSteps(
        includePreSoak: false,
        useWaterStop: false,
        fixer: ilfordRapid,
        twoBathFix: true,
        includeHypoClear: true,
        useModifiedIlfordWash: false,
        pourOutWarningSeconds: 10
      )
    )
    let pyroStaining = ProcessTemplate(
      id: UUID(uuidString: "CCCCCCCC-3333-3333-3333-333333333333")!,
      name: "Staining / Pyro Process (Water Rinse + Alkaline TF-4)",
      notes: "Pre-soak, water rinse stop (no acid to preserve stain), and alkaline TF-4 rapid fixer.",
      fixerPresetID: tf4.id,
      isTwoBathFixing: false,
      syncDeveloperFromActiveDataset: true,
      defaultPourOutWarningSeconds: 10,
      steps: standardSteps(
        includePreSoak: true,
        useWaterStop: true,
        fixer: tf4,
        twoBathFix: false,
        includeHypoClear: false,
        useModifiedIlfordWash: true,
        pourOutWarningSeconds: 10
      )
    )

    var diafineSteps = standardSteps(
      includePreSoak: false,
      useWaterStop: true,
      fixer: ilfordRapid,
      twoBathFix: false,
      includeHypoClear: false,
      useModifiedIlfordWash: true,
      pourOutWarningSeconds: 10
    )
    if let devIdx = diafineSteps.firstIndex(where: { $0.category == .developerBathA }) {
      diafineSteps[devIdx].customTitle = "Diafine Bath A"
      diafineSteps[devIdx].durationSeconds = 180
      diafineSteps[devIdx].cadence = .gentleEveryMinute
      diafineSteps.insert(
        WorkflowStep(
          id: UUID(),
          category: .developerBathB,
          customTitle: "Diafine Bath B",
          durationSeconds: 180,
          tabularGrainDurationSeconds: nil,
          cadence: .gentleEveryMinute,
          pourOutWarningSeconds: 10,
          note: "Do NOT water-rinse between Bath A and Bath B."
        ),
        at: devIdx + 1
      )
    }

    let diafineTwoBath = ProcessTemplate(
      id: UUID(uuidString: "DDDDDDDD-4444-4444-4444-444444444444")!,
      name: "Two-Bath Developer (Diafine Bath A + Bath B)",
      notes: "3:00 Bath A + 3:00 Bath B compensating two-bath workflow (18°C–29°C).",
      fixerPresetID: ilfordRapid.id,
      isTwoBathFixing: false,
      syncDeveloperFromActiveDataset: false,
      defaultPourOutWarningSeconds: 10,
      steps: diafineSteps
    )

    return [standardIlford, archivalTwoBath, pyroStaining, diafineTwoBath]
  }()
}
