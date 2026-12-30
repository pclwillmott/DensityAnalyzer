// -----------------------------------------------------------------------------
// DevelopmentWorkflowModels.swift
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
//   27/12/2026  Paul Willmott - DevelopmentWorkflowModels.swift created with 12
//                               B&W stages, emulsion-aware timing & dataset sync
//   27/12/2026  Paul Willmott - Added configurable defaultPourOutWarningSeconds
//                               on ProcessTemplate for large-tank drains
//   28/12/2026  Paul Willmott - Classified Fujifilm Acros II and Fomapan 200
//                               as tabular/hybrid-grain emulsions; added
//                               StepAgitationCadence.fullDescription; removed
//                               twoBathRollCount from ProcessTemplate
//   28/12/2026  Paul Willmott - Added Equatable conformance to ResolvedWorkflowStep
//   30/12/2026  Paul Willmott - Expanded StepAgitationCadence with multi-bath
//                               datasheet protocols & renamed DevelopmentWorkflow
//                               to ProcessTemplate to match UI terminology
// -----------------------------------------------------------------------------

import Foundation

enum EmulsionGrainType: String, Codable {
  case conventional = "Cubic-Grain Emulsion"
  case tabularGrain = "Tabular-Grain (T-Max / Delta)"

  static func classify(filmStock: String) -> EmulsionGrainType {
    let lower = filmStock.lowercased()
    if lower.contains("t-max") || lower.contains("tmax") || lower.contains("p3200")
      || lower.contains("delta") || lower.contains("acros")
      || lower.contains("fomapan 200") || lower.contains("foma 200") {
      return .tabularGrain
    }
    return .conventional
  }
}

enum WorkflowStepCategory: String, CaseIterable, Identifiable, Codable {
  case preSoak = "Pre-Soak"
  case developerBathA = "Developer"
  case developerBathB = "Developer Bath B"
  case acidStopBath = "Acid Stop Bath"
  case waterRinseStop = "Water Rinse / Flush"
  case fixerBath1 = "Fixer (Bath 1)"
  case fixerBath2 = "Fixer (Bath 2)"
  case interimRinse = "Interim Water Rinse"
  case hypoClear = "Hypo Clearing Agent"
  case hardener = "Hardener Bath"
  case archivalToner = "Archival Selenium Toner"
  case finalWash = "Final Wash"
  case wettingAgent = "Wetting Agent"

  var id: String { rawValue }

  var defaultDurationSeconds: Int {
    switch self {
    case .preSoak:         return 90
    case .developerBathA:  return 660
    case .developerBathB:  return 180
    case .acidStopBath:    return 60
    case .waterRinseStop:  return 90
    case .fixerBath1:      return 180
    case .fixerBath2:      return 120
    case .interimRinse:    return 60
    case .hypoClear:       return 120
    case .hardener:        return 180
    case .archivalToner:   return 180
    case .finalWash:       return 600
    case .wettingAgent:    return 60
    }
  }

  var defaultTabularDurationSeconds: Int? {
    switch self {
    case .fixerBath1: return 270
    case .fixerBath2: return 150
    case .finalWash:  return 900
    default:          return nil
    }
  }

  var defaultCadence: StepAgitationCadence {
    switch self {
    case .preSoak:         return .initialContinuousThenRest
    case .developerBathA:  return .ilfordStandard
    case .developerBathB:  return .gentleEveryMinute
    case .acidStopBath:    return .continuous
    case .waterRinseStop:  return .waterRinseFillDump
    case .fixerBath1:      return .ilfordStandard
    case .fixerBath2:      return .ilfordStandard
    case .interimRinse:    return .continuous
    case .hypoClear:       return .kodakFixerHCA
    case .hardener:        return .gentleEveryMinute
    case .archivalToner:   return .pmkPyro15s
    case .finalWash:       return .runningWater
    case .wettingAgent:    return .gentleSwirlNoInversion
    }
  }

  var defaultNote: String {
    switch self {
    case .preSoak:
      return "Temper tank to solution temperature. (Note: Ilford recommends omitting pre-soak on Ilford/Kentmere films.)"
    case .developerBathA:
      return "Synced from active film strip parameters."
    case .developerBathB:
      return "Second alkaline activator bath (Diafine / Divided D-23)."
    case .acidStopBath:
      return "Agitate continuously in dilute acetic/citric stop bath."
    case .waterRinseStop:
      return "Fill and dump 2–3 changes of tempered water (preserves Pyro/catechol stain)."
    case .fixerBath1:
      return "Primary fixing bath; agitation clears silver halides."
    case .fixerBath2:
      return "Second fresh archival fixing bath for zero retained silver complexes."
    case .interimRinse:
      return "Quick water fill-and-dump before Hypo Clearing Agent or Toner."
    case .hypoClear:
      return "Displaces thiosulfate ions to shorten archival wash time."
    case .hardener:
      return "Optional alum hardener bath for soft emulsions or warm climates."
    case .archivalToner:
      return "Dilute selenium toner (1+19 to 1+29) for archival permanence."
    case .finalWash:
      return "Archival running water wash or Modified Ilford 3-Stage 5-minute diffusion stands."
    case .wettingAgent:
      return "Mix with distilled water; swirl gently—do NOT invert vigorously to avoid foam."
    }
  }
}
enum StepAgitationCadence: String, CaseIterable, Identifiable, Codable {
  case continuous                 = "Continuous Inversion"
  case initialContinuousThenRest  = "30s Initial, Then Rest"
  case initial15sThenRest         = "15s Initial, Then Rest (Delicate Stop)"
  case ilfordStandard             = "Ilford Standard (10s every min)"
  case ilfordGentle               = "Ilford Gentle (4 inv start, 2 inv / 5s every min)"
  case kodakStandard              = "Kodak Standard (5 inv / 5s every 30s)"
  case kodakTMax                  = "Kodak T-Max (7 inv start, 5 inv / 5s every 30s)"
  case kodakFixerHCA              = "Kodak Fixer / HCA (30s initial + 5s every 30s)"
  case kodakInitial30Then60s      = "Kodak / Fuji / Foma (30s initial + 5s every min)"
  case alkalineFixerGentle        = "Alkaline Fixer TF-4/TF-5 (30s initial + 5s every min)"
  case pmkPyro15s                 = "PMK / Pyro / Toner (30s initial + 2 inv every 15s)"
  case gentleEveryMinute          = "Gentle Acutance / HCA (1 inv / 5s every min)"
  case minimalEveryThreeMin       = "Minimal Agitation (30s initial + 2 inv every 3 min)"
  case semiStand                  = "Semi-Stand (30s start + midpoint)"
  case semiStandTwoCycle          = "Semi-Stand 2-Cycle (60s start + 1/3 & 2/3 marks)"
  case trueStand                  = "True Stand (60s start, then undisturbed)"
  case waterRinseFillDump         = "Water Rinse Fill & Dump (Continuous)"
  case modifiedIlfordWashStage1   = "Ilford Wash Stage 1 (5 inv before 5m stand)"
  case modifiedIlfordWashStage2   = "Ilford Wash Stage 2 (10 inv before 5m stand)"
  case modifiedIlfordWashStage3   = "Ilford Wash Stage 3 (20 inv before 5m stand)"
  case kodakFillDumpWash          = "Kodak Fill & Dump Wash (Drain & refill every min)"
  case runningWater               = "Running Water Flow"
  case gentleSwirlNoInversion     = "Gentle Swirl Only (No Inversion)"
  case wettingAgentSwirlThenSoak  = "Wetting Agent (10s gentle swirl, then soak)"

  var id: String { rawValue }

  var fullDescription: String {
    switch self {
    case .continuous:
      return "Continuous Inversion — Constant gentle inversion throughout the stage"
    case .initialContinuousThenRest:
      return "30s Initial, Then Rest — 30 seconds continuous gentle agitation at start, then rest"
    case .initial15sThenRest:
      return "15s Initial, Then Rest — 15 seconds continuous gentle agitation at start, then rest"
    case .ilfordStandard:
      return "Ilford Standard — 4 inversions in 10s at start, then 4 inversions in 10s every minute thereafter"
    case .ilfordGentle:
      return "Ilford Gentle — 4 inversions in 10s at start, then 2 gentle inversions in 5s every minute"
    case .kodakStandard:
      return "Kodak Standard — 5 inversions in 5s at start, then 5 inversions in 5s every 30 seconds thereafter"
    case .kodakTMax:
      return "Kodak T-Max — 7 inversions in 5s at start, then 5 inversions in 5s every 30 seconds thereafter"
    case .kodakFixerHCA:
      return "Kodak Fixer / HCA — 30s continuous agitation at start, then 5 inversions in 5s every 30 seconds"
    case .kodakInitial30Then60s:
      return "Kodak / Fuji / Foma — 30s continuous agitation at start, then 5 inversions in 5s every minute"
    case .alkalineFixerGentle:
      return "Alkaline Fixer (TF-4 / TF-5) — 30s gentle agitation at start, then 5 gentle inversions every minute"
    case .pmkPyro15s:
      return "PMK / Pyro / Toner — 30s continuous agitation at start, then 2 gentle inversions every 15 seconds"
    case .gentleEveryMinute:
      return "Gentle — 1 gentle inversion in 5s at start, then 1 gentle inversion in 5s every minute thereafter"
    case .minimalEveryThreeMin:
      return "Minimal Agitation — 30s gentle agitation at start, then 2 gentle inversions every 3 minutes"
    case .semiStand:
      return "Semi-Stand — 30s gentle agitation at start, then 1 gentle inversion at the halfway mark"
    case .semiStandTwoCycle:
      return "Semi-Stand 2-Cycle — 60s gentle agitation at start, then 2 gentle inversions at 1/3 and 2/3 marks"
    case .trueStand:
      return "True Stand — 60s gentle agitation at start, then leave tank undisturbed"
    case .waterRinseFillDump:
      return "Water Rinse Fill & Dump — Agitate continuously and exchange fresh tempered water"
    case .modifiedIlfordWashStage1:
      return "Modified Ilford Wash Stage 1 — 5 inversions before a 5-minute undisturbed diffusion stand"
    case .modifiedIlfordWashStage2:
      return "Modified Ilford Wash Stage 2 — 10 inversions before a 5-minute undisturbed diffusion stand"
    case .modifiedIlfordWashStage3:
      return "Modified Ilford Wash Stage 3 — 20 inversions before a 5-minute undisturbed diffusion stand"
    case .kodakFillDumpWash:
      return "Kodak Fill & Dump Wash — Invert continuously; drain and refill with fresh water every minute"
    case .runningWater:
      return "Running Water Flow — Maintain a steady, tempered water exchange throughout"
    case .gentleSwirlNoInversion:
      return "Gentle Swirl Only — Swirl reel gently; do not invert tank to avoid foaming"
    case .wettingAgentSwirlThenSoak:
      return "Wetting Agent Swirl & Soak — 10s gentle reel swirl at start, then let film soak undisturbed"
    }
  }

  var isModifiedIlfordWashStage: Bool {
    self == .modifiedIlfordWashStage1 ||
    self == .modifiedIlfordWashStage2 ||
    self == .modifiedIlfordWashStage3
  }

  static func from(protocolItem: AgitationProtocol) -> StepAgitationCadence {
    switch protocolItem {
    case .ilfordStandard:        return .ilfordStandard
    case .ilfordGentle:          return .ilfordGentle
    case .kodakStandard:         return .kodakStandard
    case .kodakTMax:             return .kodakTMax
    case .kodakInitial30Then30s: return .kodakFixerHCA
    case .kodakInitial30Then60s: return .kodakInitial30Then60s
    case .pmkPyro15s:            return .pmkPyro15s
    case .continuous:            return .continuous
    case .gentleEveryMinute:     return .gentleEveryMinute
    case .minimalEveryThreeMin:  return .minimalEveryThreeMin
    case .semiStand:             return .semiStand
    case .semiStandTwoCycle:     return .semiStandTwoCycle
    case .trueStand:             return .trueStand
    }
  }
}

struct WorkflowStep: Identifiable, Codable, Equatable {
  var id: UUID
  var category: WorkflowStepCategory
  var customTitle: String
  var durationSeconds: Int
  var tabularGrainDurationSeconds: Int?
  var cadence: StepAgitationCadence
  var pourOutWarningSeconds: Int
  var note: String

  var displayTitle: String {
    let trimmed = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? category.rawValue : trimmed
  }

  func effectiveDuration(for grain: EmulsionGrainType) -> Int {
    if grain == .tabularGrain, let tabSec = tabularGrainDurationSeconds {
      return tabSec
    }
    return durationSeconds
  }
}

struct ProcessTemplate: Identifiable, Codable, Equatable {
  var id: UUID
  var name: String
  var notes: String
  var fixerPresetID: String
  var isTwoBathFixing: Bool
  var syncDeveloperFromActiveDataset: Bool
  var defaultPourOutWarningSeconds: Int
  var steps: [WorkflowStep]

  enum CodingKeys: String, CodingKey {
    case id
    case name
    case notes
    case fixerPresetID
    case isTwoBathFixing
    case syncDeveloperFromActiveDataset
    case defaultPourOutWarningSeconds
    case steps
  }

  var fixerPreset: FixerPreset {
    FixerCatalog.preset(for: fixerPresetID)
  }

  func resolvedSteps(for dataset: DensityDataset?) -> [ResolvedWorkflowStep] {
    let filmStock = dataset?.metadata.filmStock ?? "Ilford FP4 Plus 125"
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    let datasetDevName = dataset?.metadata.developer ?? "Ilford ID-11 (1+1)"
    let datasetDevSecs: Int = {
      if let mins = DevTimeFormatter.parseMinutes(from: dataset?.metadata.devTime ?? "") {
        return max(10, Int((mins * 60.0).rounded()))
      }
      return 660
    }()
    let datasetCadence: StepAgitationCadence = {
      if let ag = dataset?.metadata.agitation {
        return StepAgitationCadence.from(protocolItem: ag)
      }
      return .ilfordStandard
    }()

    return steps.map { step in
      if step.category == .developerBathA && syncDeveloperFromActiveDataset {
        return ResolvedWorkflowStep(
          id: step.id,
          category: step.category,
          title: datasetDevName.isEmpty ? "Developer" : datasetDevName,
          durationSeconds: datasetDevSecs,
          cadence: datasetCadence,
          pourOutWarningSeconds: step.pourOutWarningSeconds,
          note: step.note,
          isEmulsionAdjusted: false
        )
      }

      let standardSec = step.durationSeconds
      let effectiveSec = step.effectiveDuration(for: grain)
      return ResolvedWorkflowStep(
        id: step.id,
        category: step.category,
        title: step.displayTitle,
        durationSeconds: effectiveSec,
        cadence: step.cadence,
        pourOutWarningSeconds: step.pourOutWarningSeconds,
        note: step.note,
        isEmulsionAdjusted: effectiveSec != standardSec
      )
    }
  }
}

struct ResolvedWorkflowStep: Identifiable, Equatable {
  let id: UUID
  let category: WorkflowStepCategory
  let title: String
  let durationSeconds: Int
  let cadence: StepAgitationCadence
  let pourOutWarningSeconds: Int
  let note: String
  let isEmulsionAdjusted: Bool
}
