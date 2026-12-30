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
//                               .filmworkflow files with per-temperature
//                               times, EI overrides, step sequences & Timer
//                               launch contexts
//   28/12/2026  Paul Willmott - Added fixerPresetID, isTwoBathFixing,
//                               syncFixerSteps(), defaultThermalConstant(for:)
//                               & FilmWorkflowDocument.make(from:name:)
//   30/12/2026  Paul Willmott - Made workflows self-contained (removed base
//                               template link), added numberOfFilms &
//                               stockDeveloperVolumeML with working volume
//                               calculation & capacity advisory integration
//   30/12/2026  Paul Willmott - Standardized ProcessTemplate naming & wired
//                               makeFromCalibration to DensityAnalyzerEngine
// -----------------------------------------------------------------------------

import Foundation
import UniformTypeIdentifiers

extension UTType {
  static let filmWorkflow = UTType(exportedAs: "com.densityanalyzer.filmworkflow", conformingTo: .json)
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
}

struct FilmWorkflowLaunchContext: Equatable {
  let workflowID: UUID
  let workflowName: String
  let profileID: UUID
  let filmStock: String
  let grainType: EmulsionGrainType
  let ratedEI: Int
  let developer: String
  let devTime: String
  let temperatureC: Double
  let agitation: AgitationProtocol
  let steps: [ResolvedWorkflowStep]

  var formattedTemp: String {
    temperatureC.truncatingRemainder(dividingBy: 1) == 0
      ? String(format: "%.0f°C", temperatureC)
      : String(format: "%.1f°C", temperatureC)
  }
}

struct FilmWorkflowDocument: Identifiable, Codable, Equatable {
  var id: UUID
  var name: String
  var filmStock: String
  var defaultEI: Int
  var developer: String
  var numberOfFilms: Int
  var stockDeveloperVolumeML: Double
  var thermalConstantK: Double
  var notes: String
  var fixerPresetID: String
  var isTwoBathFixing: Bool
  var defaultPourOutWarningSeconds: Int
  var baseSteps: [WorkflowStep]
  var activeTemperatureID: UUID
  var temperatureProfiles: [FilmTemperatureProfile]

  enum CodingKeys: String, CodingKey {
    case id
    case name
    case filmStock
    case defaultEI
    case developer
    case numberOfFilms
    case stockDeveloperVolumeML
    case thermalConstantK
    case notes
    case fixerPresetID
    case isTwoBathFixing
    case defaultPourOutWarningSeconds
    case baseSteps
    case activeTemperatureID
    case temperatureProfiles
  }
  init(
    id: UUID,
    name: String,
    filmStock: String,
    defaultEI: Int,
    developer: String,
    numberOfFilms: Int = 1,
    stockDeveloperVolumeML: Double = 250.0,
    thermalConstantK: Double,
    notes: String,
    fixerPresetID: String,
    isTwoBathFixing: Bool,
    defaultPourOutWarningSeconds: Int,
    baseSteps: [WorkflowStep],
    activeTemperatureID: UUID,
    temperatureProfiles: [FilmTemperatureProfile]
  ) {
    self.id = id
    self.name = name
    self.filmStock = filmStock
    self.defaultEI = defaultEI
    self.developer = developer
    self.numberOfFilms = numberOfFilms
    self.stockDeveloperVolumeML = stockDeveloperVolumeML
    self.thermalConstantK = thermalConstantK
    self.notes = notes
    self.fixerPresetID = fixerPresetID
    self.isTwoBathFixing = isTwoBathFixing
    self.defaultPourOutWarningSeconds = defaultPourOutWarningSeconds
    self.baseSteps = baseSteps
    self.activeTemperatureID = activeTemperatureID
    self.temperatureProfiles = temperatureProfiles
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    filmStock = try container.decode(String.self, forKey: .filmStock)
    defaultEI = try container.decode(Int.self, forKey: .defaultEI)
    developer = try container.decode(String.self, forKey: .developer)
    numberOfFilms = try container.decodeIfPresent(Int.self, forKey: .numberOfFilms) ?? 1
    stockDeveloperVolumeML = try container.decodeIfPresent(Double.self, forKey: .stockDeveloperVolumeML) ?? 250.0
    thermalConstantK = try container.decode(Double.self, forKey: .thermalConstantK)
    notes = try container.decode(String.self, forKey: .notes)
    fixerPresetID = try container.decode(String.self, forKey: .fixerPresetID)
    isTwoBathFixing = try container.decode(Bool.self, forKey: .isTwoBathFixing)
    defaultPourOutWarningSeconds = try container.decode(Int.self, forKey: .defaultPourOutWarningSeconds)
    baseSteps = try container.decode([WorkflowStep].self, forKey: .baseSteps)
    activeTemperatureID = try container.decode(UUID.self, forKey: .activeTemperatureID)
    temperatureProfiles = try container.decode([FilmTemperatureProfile].self, forKey: .temperatureProfiles)
  }

  var stockVolumePerFilmML: Double {
    stockDeveloperVolumeML / Double(max(1, numberOfFilms))
  }

  var estimatedWorkingVolumeML: Double? {
    DevelopmentTimeCatalog.workingSolutionVolumeML(
      developer: developer,
      stockVolumeML: stockDeveloperVolumeML
    )
  }

  var fixerPreset: FixerPreset {
    FixerCatalog.preset(for: fixerPresetID)
  }

  var activeProfile: FilmTemperatureProfile? {
    temperatureProfiles.first(where: { $0.id == activeTemperatureID }) ?? temperatureProfiles.first
  }

  func predictedTime(at temperatureC: Double) -> String {
    let reference = temperatureProfiles.first(where: { abs($0.temperatureC - 20.0) < 0.05 })
      ?? activeProfile
      ?? temperatureProfiles.first

    if let ref = reference,
       let baseMins = DevTimeFormatter.parseMinutes(from: ref.devTime),
       baseMins > 0,
       !ref.devTime.contains("+") {
      let scaled = baseMins * exp(-thermalConstantK * (temperatureC - ref.temperatureC))
      return DevTimeFormatter.formatMMSS(minutes: scaled, roundToFiveSeconds: true)
    }

    return DevelopmentTimeCatalog.recommend(
      filmStock: filmStock,
      developer: developer,
      temperatureC: temperatureC,
      testedEI: defaultEI,
      numberOfFilms: numberOfFilms,
      stockVolumeML: stockDeveloperVolumeML
    ).formattedTime
  }
  mutating func syncFixerSteps() {
    let preset = fixerPreset
    let warnSec = defaultPourOutWarningSeconds
    let chosenFixerCadence = ProcessTemplateStore.fixerCadence(for: preset)

    func replaceFixer(in list: inout [WorkflowStep]) {
      let insertIndex = list.firstIndex(where: { $0.category == .fixerBath1 }) ?? list.count
      list.removeAll { $0.category == .fixerBath1 || $0.category == .fixerBath2 }

      let replacement: [WorkflowStep]
      if isTwoBathFixing {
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

      let safeIndex = min(insertIndex, list.count)
      list.insert(contentsOf: replacement, at: safeIndex)
    }

    replaceFixer(in: &baseSteps)
    for idx in temperatureProfiles.indices where temperatureProfiles[idx].customSteps != nil {
      replaceFixer(in: &temperatureProfiles[idx].customSteps!)
    }
  }

  func resolvedSteps(for profile: FilmTemperatureProfile) -> [ResolvedWorkflowStep] {
    let grain = EmulsionGrainType.classify(filmStock: filmStock)
    let rawSequence = profile.customSteps ?? baseSteps
    let isTwoBathDev = rawSequence.contains { $0.category == .developerBathB }

    let devSeconds: Int = {
      if let mins = DevTimeFormatter.parseMinutes(from: profile.devTime) {
        return max(10, Int((mins * 60.0).rounded()))
      }
      return 660
    }()
    let devCadence = StepAgitationCadence.from(protocolItem: profile.agitation)

    return rawSequence.map { step in
      if step.category == .developerBathA && !isTwoBathDev {
        return ResolvedWorkflowStep(
          id: step.id,
          category: step.category,
          title: developer.isEmpty ? "Developer" : developer,
          durationSeconds: devSeconds,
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
    FilmWorkflowLaunchContext(
      workflowID: id,
      workflowName: name,
      profileID: profile.id,
      filmStock: filmStock,
      grainType: EmulsionGrainType.classify(filmStock: filmStock),
      ratedEI: profile.effectiveEI(documentEI: defaultEI),
      developer: developer,
      devTime: profile.devTime,
      temperatureC: profile.temperatureC,
      agitation: profile.agitation,
      steps: resolvedSteps(for: profile)
    )
  }

  static func defaultThermalConstant(for developer: String) -> Double {
    let lower = developer.lowercased()
    if lower.contains("rodinal") || lower.contains("adonal") || lower.contains("r09") {
      return 0.088
    }
    if lower.contains("hc-110") || lower.contains("ilfotec hc") {
      return 0.098
    }
    if lower.contains("xtol") || lower.contains("mytol") || lower.contains("adotech") {
      return 0.092
    }
    if lower.contains("pmk") || lower.contains("pyrocat") || lower.contains("510-pyro") {
      return 0.095
    }
    return 0.094
  }

  static func make(from config: NewFilmWorkflowConfiguration, name: String) -> FilmWorkflowDocument {
    let clonedSteps = config.templateSnapshot.steps.map { step in
      var s = step
      s.id = UUID()
      return s
    }

    let initialProfile = FilmTemperatureProfile(
      id: UUID(),
      temperatureC: config.temperatureC,
      ratedEI: nil,
      devTime: config.devTime,
      agitation: config.agitation,
      notes: "",
      customSteps: nil
    )

    return FilmWorkflowDocument(
      id: UUID(),
      name: name,
      filmStock: config.filmStock,
      defaultEI: config.ratedEI,
      developer: config.developer,
      numberOfFilms: 1,
      stockDeveloperVolumeML: 250.0,
      thermalConstantK: defaultThermalConstant(for: config.developer),
      notes: "",
      fixerPresetID: config.templateSnapshot.fixerPresetID,
      isTwoBathFixing: config.templateSnapshot.isTwoBathFixing,
      defaultPourOutWarningSeconds: config.templateSnapshot.defaultPourOutWarningSeconds,
      baseSteps: clonedSteps,
      activeTemperatureID: initialProfile.id,
      temperatureProfiles: [initialProfile]
    )
  }
  static func makeFromCalibration(
    project: DensityProject,
    activeDataset: DensityDataset,
    analysis: CurveAnalysisResult,
    overlayCurves: [PinnedCurveTest],
    templateSnapshot: ProcessTemplate,
    name: String
  ) -> FilmWorkflowDocument {
    let allCurves = [
      PinnedCurveTest(
        id: activeDataset.id,
        label: activeDataset.displayTitle,
        devTimeMinutes: DevTimeFormatter.parseMinutes(from: activeDataset.metadata.devTime) ?? 10.0,
        temperatureC: activeDataset.metadata.temperatureC,
        testedEI: activeDataset.metadata.testedEI,
        contrastIndex: analysis.contrastIndexData?.contrastIndex ?? project.enlargerTarget.targetCI,
        ilfordGBar: analysis.ilfordGBar,
        isoLogEm: analysis.isoPointData?.relativeLogEm,
        isoDeltaD: analysis.isoPointData?.deltaD,
        points: []
      )
    ] + overlayCurves

    let ciFit = DensityAnalyzerEngine.fitTimeForTargetCI(
      curves: allCurves,
      targetCI: project.enlargerTarget.targetCI
    )
    let kFit = DensityAnalyzerEngine.fitTemperatureConstantK(curves: allCurves)
    let isoFit = DensityAnalyzerEngine.solveISOSpeed(
      curves: allCurves,
      meteredReferenceEI: activeDataset.metadata.testedEI
    )

    let solvedEI = isoFit?.arithmeticSpeed
      ?? analysis.recommendedEI
      ?? activeDataset.metadata.testedEI
    let solvedK = kFit?.k
      ?? defaultThermalConstant(for: activeDataset.metadata.developer)
    let solvedFormattedTime: String? = ciFit.map {
      DevTimeFormatter.formatMMSS(minutes: $0.recommendedMinutes, roundToFiveSeconds: true)
    }

    var groupedByTemp: [Double: [PinnedCurveTest]] = [:]
    for curve in allCurves {
      let roundedTemp = (curve.temperatureC * 2.0).rounded() / 2.0
      groupedByTemp[roundedTemp, default: []].append(curve)
    }

    var profiles: [FilmTemperatureProfile] = []
    let sortedTemps = groupedByTemp.keys.sorted()

    for temp in sortedTemps {
      let curvesAtTemp = groupedByTemp[temp] ?? []
      let targetCI = project.enlargerTarget.targetCI

      let chosenTime: String = {
        if project.calibrationTask == .developmentTime,
           abs(temp - activeDataset.metadata.temperatureC) < 0.05,
           let solvedTime = solvedFormattedTime {
          return solvedTime
        }
        if let best = curvesAtTemp.min(by: { abs($0.contrastIndex - targetCI) < abs($1.contrastIndex - targetCI) }),
           best.devTimeMinutes > 0 {
          return DevTimeFormatter.formatMMSS(minutes: best.devTimeMinutes, roundToFiveSeconds: true)
        }
        return activeDataset.metadata.devTime
      }()

      let matchingAgitation: AgitationProtocol = {
        if abs(temp - activeDataset.metadata.temperatureC) < 0.05 {
          return activeDataset.metadata.agitation
        }
        return activeDataset.metadata.agitation
      }()

      profiles.append(FilmTemperatureProfile(
        id: UUID(),
        temperatureC: temp,
        ratedEI: nil,
        devTime: chosenTime,
        agitation: matchingAgitation,
        notes: "",
        customSteps: nil
      ))
    }

    if profiles.isEmpty {
      profiles.append(FilmTemperatureProfile(
        id: UUID(),
        temperatureC: activeDataset.metadata.temperatureC,
        ratedEI: nil,
        devTime: solvedFormattedTime ?? activeDataset.metadata.devTime,
        agitation: activeDataset.metadata.agitation,
        notes: "",
        customSteps: nil
      ))
    }

    let clonedSteps = templateSnapshot.steps.map { step in
      var s = step
      s.id = UUID()
      return s
    }

    let activeID = profiles.first(where: { abs($0.temperatureC - activeDataset.metadata.temperatureC) < 0.05 })?.id
      ?? profiles[0].id

    return FilmWorkflowDocument(
      id: UUID(),
      name: name,
      filmStock: activeDataset.metadata.filmStock,
      defaultEI: solvedEI,
      developer: activeDataset.metadata.developer,
      numberOfFilms: 1,
      stockDeveloperVolumeML: 250.0,
      thermalConstantK: solvedK,
      notes: "Calibrated from \(project.name) (\(project.enlargerTarget.shortName) target).",
      fixerPresetID: templateSnapshot.fixerPresetID,
      isTwoBathFixing: templateSnapshot.isTwoBathFixing,
      defaultPourOutWarningSeconds: templateSnapshot.defaultPourOutWarningSeconds,
      baseSteps: clonedSteps,
      activeTemperatureID: activeID,
      temperatureProfiles: profiles
    )
  }
}
