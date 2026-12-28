// -----------------------------------------------------------------------------
// FilmWorkflowModels.swift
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
//   28/12/2026  Paul Willmott - FilmWorkflowModels.swift created for standalone
//                               .filmworkflow documents combining film/dev
//                               identity, temperature overrides & darkroom steps
//   28/12/2026  Paul Willmott - Added baseTemplate tracking & applyFixerChemistry
//                               for single/two-bath & tabular-grain fixer timing
//   28/12/2026  Paul Willmott - Added NewFilmWorkflowConfiguration & make(from:)
//                               for NewFilmWorkflowAssistantView
// -----------------------------------------------------------------------------

import Foundation
import UniformTypeIdentifiers

extension UTType {
  static let filmWorkflow = UTType(exportedAs: "com.densityanalyzer.filmworkflow", conformingTo: .json)
}

enum FilmWorkflowPresetTemplate: String, CaseIterable, Identifiable, Codable {
  case standardIlford = "Standard B&W Tank (Acid Stop & Modified Ilford Wash)"
  case archivalTwoBath = "Archival B&W (Two-Bath Fixer + Hypo Clear)"
  case pyroStaining = "Staining / Pyro Process (Water Rinse + Alkaline TF-4)"
  case twoBathDeveloper = "Two-Bath Developer (Diafine Bath A + Bath B)"

  var id: String { rawValue }

  var shortLabel: String {
    switch self {
    case .standardIlford:
      return "Standard B&W Tank"
    case .archivalTwoBath:
      return "Archival Two-Bath"
    case .pyroStaining:
      return "Staining / Pyro Process"
    case .twoBathDeveloper:
      return "Two-Bath Developer"
    }
  }

  func buildSteps(pourOutWarningSeconds: Int = 10) -> (
    fixerPresetID: String,
    isTwoBathFixing: Bool,
    steps: [WorkflowStep]
  ) {
    let ilfordRapid = FixerCatalog.preset(for: "ilford_rapid")
    let tf4 = FixerCatalog.preset(for: "tf4_alkaline_rapid")

    switch self {
    case .standardIlford:
      return (
        ilfordRapid.id,
        false,
        DevelopmentWorkflowStore.standardSteps(
          includePreSoak: false,
          useWaterStop: false,
          fixer: ilfordRapid,
          twoBathFix: false,
          includeHypoClear: false,
          useModifiedIlfordWash: true,
          pourOutWarningSeconds: pourOutWarningSeconds
        )
      )

    case .archivalTwoBath:
      return (
        ilfordRapid.id,
        true,
        DevelopmentWorkflowStore.standardSteps(
          includePreSoak: false,
          useWaterStop: false,
          fixer: ilfordRapid,
          twoBathFix: true,
          includeHypoClear: true,
          useModifiedIlfordWash: false,
          pourOutWarningSeconds: pourOutWarningSeconds
        )
      )

    case .pyroStaining:
      return (
        tf4.id,
        false,
        DevelopmentWorkflowStore.standardSteps(
          includePreSoak: true,
          useWaterStop: true,
          fixer: tf4,
          twoBathFix: false,
          includeHypoClear: false,
          useModifiedIlfordWash: true,
          pourOutWarningSeconds: pourOutWarningSeconds
        )
      )

    case .twoBathDeveloper:
      var steps = DevelopmentWorkflowStore.standardSteps(
        includePreSoak: false,
        useWaterStop: true,
        fixer: ilfordRapid,
        twoBathFix: false,
        includeHypoClear: false,
        useModifiedIlfordWash: true,
        pourOutWarningSeconds: pourOutWarningSeconds
      )
      if let devIdx = steps.firstIndex(where: { $0.category == .developerBathA }) {
        steps[devIdx].customTitle = "Diafine Bath A"
        steps[devIdx].durationSeconds = 180
        steps[devIdx].cadence = .gentleEveryMinute
        steps.insert(
          WorkflowStep(
            id: UUID(),
            category: .developerBathB,
            customTitle: "Diafine Bath B",
            durationSeconds: 180,
            tabularGrainDurationSeconds: nil,
            cadence: .gentleEveryMinute,
            pourOutWarningSeconds: pourOutWarningSeconds,
            note: "Do NOT water-rinse between Bath A and Bath B."
          ),
          at: devIdx + 1
        )
      }
      return (ilfordRapid.id, false, steps)
    }
  }
}

struct FilmTemperatureProfile: Identifiable, Codable, Equatable {
  var id: UUID
  var temperatureC: Double
  var ratedEI: Int?
  var devTime: String
  var agitation: AgitationProtocol
  var notes: String
  var customSteps: [WorkflowStep]?

  var formattedTemp: String {
    temperatureC.truncatingRemainder(dividingBy: 1) == 0
      ? String(format: "%.0f°C", temperatureC)
      : String(format: "%.1f°C", temperatureC)
  }

  var hasStepOverrides: Bool {
    customSteps != nil
  }

  func effectiveEI(documentEI: Int) -> Int {
    ratedEI ?? documentEI
  }

  func effectiveSteps(documentSteps: [WorkflowStep]) -> [WorkflowStep] {
    customSteps ?? documentSteps
  }
}
struct FilmWorkflowDocument: Identifiable, Codable, Equatable {
  var id: UUID
  var name: String
  var filmStock: String
  var defaultEI: Int
  var developer: String
  var thermalConstantK: Double
  var notes: String
  var baseTemplate: FilmWorkflowPresetTemplate
  var fixerPresetID: String
  var isTwoBathFixing: Bool
  var defaultPourOutWarningSeconds: Int
  var baseSteps: [WorkflowStep]
  var activeTemperatureID: UUID
  var temperatureProfiles: [FilmTemperatureProfile]

  var fixerPreset: FixerPreset {
    FixerCatalog.preset(for: fixerPresetID)
  }

  var activeProfileIndex: Int? {
    temperatureProfiles.firstIndex(where: { $0.id == activeTemperatureID })
      ?? (temperatureProfiles.isEmpty ? nil : 0)
  }

  var activeProfile: FilmTemperatureProfile? {
    guard let idx = activeProfileIndex else { return nil }
    return temperatureProfiles[idx]
  }

  mutating func syncFixerSteps() {
    let preset = fixerPreset
    let warnSecs = defaultPourOutWarningSeconds
    let insertAt = baseSteps.firstIndex { $0.category == .fixerBath1 } ?? baseSteps.count
    baseSteps.removeAll { $0.category == .fixerBath1 || $0.category == .fixerBath2 }

    let replacement: [WorkflowStep]
    if isTwoBathFixing {
      replacement = [
        WorkflowStep(
          id: UUID(),
          category: .fixerBath1,
          customTitle: "\(preset.name) — Bath 1",
          durationSeconds: preset.cubicTwoBathSecondsPerBath,
          tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
          cadence: .ilfordStandard,
          pourOutWarningSeconds: warnSecs,
          note: "First fixing bath removes ~95% of silver complexes."
        ),
        WorkflowStep(
          id: UUID(),
          category: .fixerBath2,
          customTitle: "\(preset.name) — Bath 2",
          durationSeconds: preset.cubicTwoBathSecondsPerBath,
          tabularGrainDurationSeconds: preset.tabularTwoBathSecondsPerBath,
          cadence: .ilfordStandard,
          pourOutWarningSeconds: warnSecs,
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
          cadence: .ilfordStandard,
          pourOutWarningSeconds: warnSecs,
          note: preset.notes
        )
      ]
    }

    let safeIdx = min(insertAt, baseSteps.count)
    baseSteps.insert(contentsOf: replacement, at: safeIdx)
  }

  func resolvedSteps(for profile: FilmTemperatureProfile) -> [ResolvedWorkflowStep] {
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    let devSecs: Int = {
      if let mins = DevTimeFormatter.parseMinutes(from: profile.devTime) {
        return max(10, Int((mins * 60.0).rounded()))
      }
      return 660
    }()
    let devCadence = StepAgitationCadence.from(protocolItem: profile.agitation)
    let sourceSteps = profile.effectiveSteps(documentSteps: baseSteps)
    let isTwoBathDev = sourceSteps.contains { $0.category == .developerBathB }

    return sourceSteps.map { step in
      if step.category == .developerBathA && !isTwoBathDev {
        return ResolvedWorkflowStep(
          id: step.id,
          category: step.category,
          title: developer.isEmpty ? "Developer" : developer,
          durationSeconds: devSecs,
          cadence: devCadence,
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

  func makeLaunchContext(for profile: FilmTemperatureProfile) -> FilmWorkflowLaunchContext {
    let effectiveEI = profile.effectiveEI(documentEI: defaultEI)
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    return FilmWorkflowLaunchContext(
      workflowID: id,
      workflowName: name,
      filmStock: filmStock,
      ratedEI: effectiveEI,
      developer: developer,
      devTime: profile.devTime,
      formattedTemp: profile.formattedTemp,
      grainType: grain,
      notes: profile.notes.isEmpty ? notes : profile.notes,
      steps: resolvedSteps(for: profile)
    )
  }

  func predictedTime(at targetTempC: Double) -> String {
    let anchor = temperatureProfiles.min(by: {
      abs($0.temperatureC - 20.0) < abs($1.temperatureC - 20.0)
    }) ?? activeProfile

    if let anchor,
       let anchorMins = DevTimeFormatter.parseMinutes(from: anchor.devTime),
       anchorMins > 0,
       !anchor.devTime.contains("+") {
      let scaled = anchorMins * exp(-thermalConstantK * (targetTempC - anchor.temperatureC))
      return DevTimeFormatter.formatMMSS(minutes: scaled, roundToFiveSeconds: true)
    }

    let catalogRec = DevelopmentTimeCatalog.recommend(
      filmStock: filmStock,
      developer: developer,
      temperatureC: targetTempC,
      testedEI: defaultEI
    )
    if DevTimeFormatter.parseMinutes(from: catalogRec.formattedTime) != nil {
      return catalogRec.formattedTime
    }
    return "11:00"
  }

  static func defaultThermalConstant(for developer: String) -> Double {
    let lower = developer.lowercased()
    if lower.contains("hc-110") || lower.contains("hc110") {
      return 0.0810
    }
    if (lower.contains("d-76") || lower.contains("id-11")) && (lower.contains("1+1") || lower.contains("1+3")) {
      return 0.0940
    }
    if lower.contains("d-76") || lower.contains("id-11") {
      return 0.0916
    }
    return 0.0862
  }
  static func makeDefault(
    name: String = "Untitled Film Workflow",
    template: FilmWorkflowPresetTemplate = .standardIlford
  ) -> FilmWorkflowDocument {
    let remembered = UserDefaultsTemplate.load()
    let config = NewFilmWorkflowConfiguration(
      filmStock: remembered.filmStock,
      defaultEI: remembered.testedEI,
      developer: remembered.developer,
      baseTemplate: template
    )
    return make(from: config, name: name)
  }

  static func make(
    from config: NewFilmWorkflowConfiguration,
    name: String
  ) -> FilmWorkflowDocument {
    let remembered = UserDefaultsTemplate.load()
    let built = config.baseTemplate.buildSteps(pourOutWarningSeconds: 10)
    let k = defaultThermalConstant(for: config.developer)

    let catalog20 = DevelopmentTimeCatalog.recommend(
      filmStock: config.filmStock,
      developer: config.developer,
      temperatureC: 20.0,
      testedEI: config.defaultEI
    )
    let baseTime20 = DevTimeFormatter.parseMinutes(from: catalog20.formattedTime) != nil
      ? catalog20.formattedTime
      : remembered.devTime

    let p20 = FilmTemperatureProfile(
      id: UUID(),
      temperatureC: 20.0,
      ratedEI: nil,
      devTime: baseTime20,
      agitation: remembered.agitation,
      notes: "",
      customSteps: nil
    )

    return FilmWorkflowDocument(
      id: UUID(),
      name: name,
      filmStock: config.filmStock,
      defaultEI: config.defaultEI,
      developer: config.developer,
      thermalConstantK: k,
      notes: "",
      baseTemplate: config.baseTemplate,
      fixerPresetID: built.fixerPresetID,
      isTwoBathFixing: built.isTwoBathFixing,
      defaultPourOutWarningSeconds: 10,
      baseSteps: built.steps,
      activeTemperatureID: p20.id,
      temperatureProfiles: [p20]
    )
  }

  static func makeFromCalibration(
    project: DensityProject,
    activeDataset: DensityDataset,
    analysis: CurveAnalysisResult,
    overlayCurves: [PinnedCurveTest],
    name: String
  ) -> FilmWorkflowDocument {
    var allCurves: [PinnedCurveTest] = []
    if activeDataset.isOverlayed,
       let ci = analysis.contrastIndexData?.contrastIndex,
       let mins = DevTimeFormatter.parseMinutes(from: activeDataset.metadata.devTime),
       mins > 0 {
      allCurves.append(PinnedCurveTest(
        id: activeDataset.id,
        label: activeDataset.displayTitle,
        devTimeMinutes: mins,
        temperatureC: activeDataset.metadata.temperatureC,
        testedEI: activeDataset.metadata.testedEI,
        contrastIndex: ci,
        ilfordGBar: analysis.ilfordGBar,
        isoLogEm: analysis.isoPointData?.relativeLogEm,
        isoDeltaD: analysis.isoPointData?.deltaD,
        points: []
      ))
    }
    allCurves.append(contentsOf: overlayCurves)

    var calibratedEI = analysis.recommendedEI ?? activeDataset.metadata.testedEI
    if project.calibrationTask == .isoFilmSpeed,
       let isoRes = DensityAnalyzerEngine.solveISOSpeed(
         curves: allCurves,
         meteredReferenceEI: activeDataset.metadata.testedEI
       ) {
      calibratedEI = isoRes.arithmeticSpeed
    }

    var calibratedTime = activeDataset.metadata.devTime
    var calibratedTemp = activeDataset.metadata.temperatureC
    var solvedK = defaultThermalConstant(for: activeDataset.metadata.developer)

    switch project.calibrationTask {
    case .kodakContrastIndex:
      if let fit = DensityAnalyzerEngine.fitTimeForTargetCI(
        curves: allCurves,
        targetCI: project.enlargerTarget.targetCI
      ) {
        calibratedTime = DevTimeFormatter.formatMMSS(minutes: fit.recommendedMinutes, roundToFiveSeconds: true)
      }
    case .ilfordAverageGradient:
      if let fit = DensityAnalyzerEngine.fitTimeForTargetIlfordGBar(
        curves: allCurves,
        targetGBar: project.ilfordGBarTarget.targetGBar
      ) {
        calibratedTime = DevTimeFormatter.formatMMSS(minutes: fit.recommendedMinutes, roundToFiveSeconds: true)
      }
    case .temperatureConstantK:
      if let kFit = DensityAnalyzerEngine.fitTemperatureConstantK(curves: allCurves) {
        solvedK = kFit.k
        calibratedTemp = project.referenceTempC
        if let nearest = allCurves.min(by: {
          abs($0.temperatureC - project.referenceTempC) < abs($1.temperatureC - project.referenceTempC)
        }) {
          let scaledMins = nearest.devTimeMinutes * exp(-solvedK * (project.referenceTempC - nearest.temperatureC))
          calibratedTime = DevTimeFormatter.formatMMSS(minutes: scaledMins, roundToFiveSeconds: true)
        }
      }
    case .isoFilmSpeed:
      break
    }

    let devLower = activeDataset.metadata.developer.lowercased()
    let template: FilmWorkflowPresetTemplate
    if devLower.contains("diafine") {
      template = .twoBathDeveloper
    } else if devLower.contains("pmk") || devLower.contains("pyro") {
      template = .pyroStaining
    } else {
      template = .standardIlford
    }

    let built = template.buildSteps(pourOutWarningSeconds: 10)
    let anchorProfile = FilmTemperatureProfile(
      id: UUID(),
      temperatureC: calibratedTemp,
      ratedEI: nil,
      devTime: calibratedTime,
      agitation: activeDataset.metadata.agitation,
      notes: "Calibrated from \(project.name) (\(project.calibrationTask.shortTitle)).",
      customSteps: nil
    )

    var profiles: [FilmTemperatureProfile] = [anchorProfile]
    if let baseMins = DevTimeFormatter.parseMinutes(from: calibratedTime),
       baseMins > 0,
       !calibratedTime.contains("+") {
      let standardTemps: [Double] = [18.0, 20.0, 22.0, 24.0]
      for temp in standardTemps where abs(temp - calibratedTemp) >= 0.4 {
        let scaledMins = baseMins * exp(-solvedK * (temp - calibratedTemp))
        let formatted = DevTimeFormatter.formatMMSS(minutes: scaledMins, roundToFiveSeconds: true)
        profiles.append(FilmTemperatureProfile(
          id: UUID(),
          temperatureC: temp,
          ratedEI: nil,
          devTime: formatted,
          agitation: activeDataset.metadata.agitation,
          notes: String(format: "Scaled from %.1f°C via k = %.4f °C⁻¹", calibratedTemp, solvedK),
          customSteps: nil
        ))
      }
      profiles.sort { $0.temperatureC < $1.temperatureC }
    }

    return FilmWorkflowDocument(
      id: UUID(),
      name: name,
      filmStock: activeDataset.metadata.filmStock,
      defaultEI: calibratedEI,
      developer: activeDataset.metadata.developer,
      thermalConstantK: solvedK,
      notes: "Generated from \(project.name).",
      baseTemplate: template,
      fixerPresetID: built.fixerPresetID,
      isTwoBathFixing: built.isTwoBathFixing,
      defaultPourOutWarningSeconds: 10,
      baseSteps: built.steps,
      activeTemperatureID: anchorProfile.id,
      temperatureProfiles: profiles
    )
  }
}

struct NewFilmWorkflowConfiguration {
  let filmStock: String
  let defaultEI: Int
  let developer: String
  let baseTemplate: FilmWorkflowPresetTemplate
}

struct FilmWorkflowLaunchContext: Equatable {
  let workflowID: UUID
  let workflowName: String
  let filmStock: String
  let ratedEI: Int
  let developer: String
  let devTime: String
  let formattedTemp: String
  let grainType: EmulsionGrainType
  let notes: String
  let steps: [ResolvedWorkflowStep]
}
