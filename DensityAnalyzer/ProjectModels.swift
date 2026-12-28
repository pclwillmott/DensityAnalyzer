// -----------------------------------------------------------------------------
// ProjectModels.swift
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
//   24/12/2026  Paul Willmott - ProjectModels.swift created
//   27/12/2026  Paul Willmott - Added CalibrationTask, IlfordGBarTarget, fixed
//                               empty parseMinutes & 2-space indentation
//   28/12/2026  Paul Willmott - Added UserDefaultsTemplate.save(fromWorkflow:)
//                               for .filmworkflow persistence
// -----------------------------------------------------------------------------

import Foundation
import UniformTypeIdentifiers

extension UTType {
  static let densityProject = UTType(exportedAs: "com.densityanalyzer.project", conformingTo: .json)
}

enum DevTimeFormatter {
  static func parseMinutes(from text: String) -> Double? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed.contains(":") else { return nil }
    let (mins, secs) = components(from: trimmed)
    let totalSeconds = (mins * 60) + secs
    guard totalSeconds > 0 else { return nil }
    return Double(totalSeconds) / 60.0
  }

  static func components(from text: String) -> (minutes: Int, seconds: Int) {
    let parts = text
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)

    guard parts.count == 2,
          let mins = Int(parts[0].trimmingCharacters(in: .whitespaces)),
          let secs = Int(parts[1].trimmingCharacters(in: .whitespaces)) else {
      return (11, 0)
    }
    return (min(59, max(0, mins)), min(59, max(0, secs)))
  }

  static func format(minutes: Int, seconds: Int) -> String {
    let m = min(59, max(0, minutes))
    var s = min(59, max(0, seconds))
    if m == 0 && s == 0 { s = 1 }
    return String(format: "%d:%02d", m, s)
  }

  static func formatMMSS(minutes: Double, roundToFiveSeconds: Bool = true) -> String {
    guard minutes.isFinite, minutes > 0 else { return "0:00" }
    var totalSeconds = Int((minutes * 60.0).rounded())
    if roundToFiveSeconds {
      totalSeconds = Int((Double(totalSeconds) / 5.0).rounded() * 5.0)
    }
    totalSeconds = min(3599, max(1, totalSeconds))
    return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
  }
}

enum WedgeStepMode: String, CaseIterable, Identifiable, Codable {
  case elevenStep = "11-Step (1 Stop / 0.30 log E)"
  case twentyOneStep = "21-Step (1/2 Stop / 0.15 log E)"

  var id: String { rawValue }
  var stepIncrement: Double { self == .elevenStep ? 0.30 : 0.15 }
  var stepCount: Int { self == .elevenStep ? 11 : 21 }
}

enum EnlargerTarget: String, CaseIterable, Identifiable, Codable {
  case diffusion = "Diffusion (Target C.I. 0.56)"
  case condenser = "Condenser (Target C.I. 0.45)"

  var id: String { rawValue }
  var targetCI: Double { self == .diffusion ? 0.56 : 0.45 }
  var shortName: String { self == .diffusion ? "Diffusion" : "Condenser" }
}

enum AgitationProtocol: String, CaseIterable, Identifiable, Codable {
  case ilfordStandard = "Ilford Standard (4 inv / 10s every min)"
  case kodakStandard  = "Kodak Standard (5 inv / 5s every 30s)"
  case kodakTMax      = "Kodak T-Max (7 inv / 5s start, then 5 inv every 30s)"
  case continuous     = "Continuous / Rotary Agitation"
  case semiStand      = "Semi-Stand (30s initial, 1 inv at midpoint)"

  var id: String { rawValue }

  var fullDescription: String {
    switch self {
    case .ilfordStandard:
      return "Ilford Standard — 4 inversions in 10s at start, then 4 inversions in 10s every minute thereafter"
    case .kodakStandard:
      return "Kodak Standard — 5 inversions in 5s every 30 seconds"
    case .kodakTMax:
      return "Kodak T-Max — 7 inversions in 5s at start, then 5 inversions in 5s every 30 seconds thereafter"
    case .continuous:
      return "Continuous / Rotary — Constant gentle agitation throughout development"
    case .semiStand:
      return "Semi-Stand — 30s gentle inversions at start, then 1 gentle inversion at halfway mark"
    }
  }
}

struct RememberedDefaults: Codable {
  var calibrationTask: CalibrationTask
  var enlargerTarget: EnlargerTarget
  var ilfordGBarTarget: IlfordGBarTarget
  var referenceTempC: Double
  var wedgeMode: WedgeStepMode
  var filmStock: String
  var testedEI: Int
  var developer: String
  var devTime: String
  var temperatureC: Double
  var agitation: AgitationProtocol
  var exposureSettings: CameraExposureSettings
  var basePlusFog: String

  static var initial: RememberedDefaults {
    RememberedDefaults(
      calibrationTask: .kodakContrastIndex,
      enlargerTarget: .diffusion,
      ilfordGBarTarget: .diffusion,
      referenceTempC: 20.0,
      wedgeMode: .elevenStep,
      filmStock: "Ilford FP4 Plus 125",
      testedEI: 125,
      developer: "Ilford ID-11 (1+1)",
      devTime: "11:00",
      temperatureC: 20.0,
      agitation: .ilfordStandard,
      exposureSettings: .default,
      basePlusFog: "0.11"
    )
  }
}

enum UserDefaultsTemplate {
  private static let storageKey = "com.densityanalyzer.rememberedDefaults.v2"

  static func load() -> RememberedDefaults {
    guard let data = UserDefaults.standard.data(forKey: storageKey),
          let decoded = try? JSONDecoder().decode(RememberedDefaults.self, from: data) else {
      return .initial
    }
    return decoded
  }

  static func save(from project: DensityProject, activeDataset: DensityDataset?) {
    var current = load()
    current.calibrationTask = project.calibrationTask
    current.enlargerTarget = project.enlargerTarget
    current.ilfordGBarTarget = project.ilfordGBarTarget
    current.referenceTempC = project.referenceTempC

    if let ds = activeDataset {
      current.wedgeMode = ds.wedgeMode
      current.filmStock = ds.metadata.filmStock
      current.testedEI = ds.metadata.testedEI
      current.developer = ds.metadata.developer
      current.devTime = ds.metadata.devTime
      current.temperatureC = ds.metadata.temperatureC
      current.agitation = ds.metadata.agitation
      current.exposureSettings = ds.exposureSettings
      let trimmedFog = ds.basePlusFog.trimmingCharacters(in: .whitespaces)
      if !trimmedFog.isEmpty {
        current.basePlusFog = trimmedFog
      }
    }
    if let encoded = try? JSONEncoder().encode(current) {
      UserDefaults.standard.set(encoded, forKey: storageKey)
    }
  }

  static func save(fromWorkflow wf: FilmWorkflowDocument) {
    var current = load()
    current.filmStock = wf.filmStock
    current.testedEI = wf.defaultEI
    current.developer = wf.developer
    if let active = wf.activeProfile {
      current.devTime = active.devTime
      current.temperatureC = active.temperatureC
      current.agitation = active.agitation
    }
    if let encoded = try? JSONEncoder().encode(current) {
      UserDefaults.standard.set(encoded, forKey: storageKey)
    }
  }
}

struct CameraExposureSettings: Codable, Equatable {
  var lensID: UUID?
  var lensName: String
  var widestAperture: ApertureStop
  var narrowestAperture: ApertureStop
  var supportsHalfStops: Bool
  var meteredAperture: ApertureStop
  var meteredShutter: ShutterSpeed
  var slowestShutter: ShutterSpeed
  var fastestShutter: ShutterSpeed
  var blankFrames: Int

  var effectiveLensProfile: LensProfile {
    LensProfile(
      id: lensID ?? UUID(),
      name: lensName,
      widestAperture: widestAperture,
      narrowestAperture: narrowestAperture,
      supportsHalfStops: supportsHalfStops
    )
  }

  var validShutters: [ShutterSpeed] {
    let low = min(slowestShutter.rawValue, fastestShutter.rawValue)
    let high = max(slowestShutter.rawValue, fastestShutter.rawValue)
    return ShutterSpeed.allCases.filter { $0.rawValue >= low && $0.rawValue <= high }
  }

  mutating func clampMeteredAperture(for wedgeMode: WedgeStepMode) {
    let validStops = effectiveLensProfile.availableApertures(allowHalfStops: wedgeMode == .twentyOneStep)
    if !validStops.contains(meteredAperture), let nearest = validStops.min(by: {
      abs($0.rawValue - meteredAperture.rawValue) < abs($1.rawValue - meteredAperture.rawValue)
    }) {
      meteredAperture = nearest
    }
  }

  mutating func apply(lens: LensProfile, wedgeMode: WedgeStepMode) {
    lensID = lens.id
    lensName = lens.name
    widestAperture = lens.widestAperture
    narrowestAperture = lens.narrowestAperture
    supportsHalfStops = lens.supportsHalfStops
    clampMeteredAperture(for: wedgeMode)
  }

  static var `default`: CameraExposureSettings {
    let preset = LensLibraryStore.defaultPresets[0]
    return CameraExposureSettings(
      lensID: preset.id,
      lensName: preset.name,
      widestAperture: preset.widestAperture,
      narrowestAperture: preset.narrowestAperture,
      supportsHalfStops: preset.supportsHalfStops,
      meteredAperture: .f8,
      meteredShutter: .s1_30,
      slowestShutter: .s1,
      fastestShutter: .s1_60,
      blankFrames: 2
    )
  }
}

struct RollMetadata: Equatable, Codable {
  var rollNumber: String
  var testDate: Date
  var filmStock: String
  var testedEI: Int
  var developer: String
  var devTime: String
  var temperatureC: Double
  var agitation: AgitationProtocol = .ilfordStandard

  var formattedDate: String {
    testDate.formatted(date: .abbreviated, time: .omitted)
  }

  var formattedTemp: String {
    temperatureC.truncatingRemainder(dividingBy: 1) == 0
      ? String(format: "%.0f°C", temperatureC)
      : String(format: "%.1f°C", temperatureC)
  }

  var formattedSummary: String {
    let trimmedTime = devTime.trimmingCharacters(in: .whitespaces)

    let parts = [
      rollNumber.isEmpty ? nil : "No. \(rollNumber)",
      filmStock.isEmpty ? nil : filmStock,
      "EI \(testedEI)",
      developer.isEmpty ? nil : developer,
      trimmedTime.isEmpty ? nil : trimmedTime,
      formattedTemp
    ].compactMap { $0 }

    return parts.joined(separator: " • ")
  }
}

struct DensityDataset: Identifiable, Codable, Equatable {
  var id: UUID
  var title: String
  var isOverlayed: Bool
  var wedgeMode: WedgeStepMode
  var metadata: RollMetadata
  var exposureSettings: CameraExposureSettings
  var basePlusFog: String
  var rawInputs: [Int: String]

  var displayTitle: String {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty { return trimmed }
    let no = metadata.rollNumber.isEmpty ? "Roll" : "No. \(metadata.rollNumber)"
    let time = metadata.devTime.isEmpty ? "" : " (\(metadata.devTime))"
    return "\(no) — \(metadata.filmStock)\(time)"
  }

  static func makeDefault(index: Int = 1) -> DensityDataset {
    let remembered = UserDefaultsTemplate.load()
    return DensityDataset(
      id: UUID(),
      title: String(format: "Test %02d", index),
      isOverlayed: false,
      wedgeMode: remembered.wedgeMode,
      metadata: RollMetadata(
        rollNumber: String(format: "%02d", index),
        testDate: Calendar.current.startOfDay(for: Date.now),
        filmStock: remembered.filmStock,
        testedEI: remembered.testedEI,
        developer: remembered.developer,
        devTime: remembered.devTime,
        temperatureC: remembered.temperatureC,
        agitation: remembered.agitation
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: remembered.basePlusFog,
      rawInputs: [:]
    )
  }
}

struct DensityProject: Identifiable, Codable, Equatable {
  var id: UUID
  var name: String
  var calibrationTask: CalibrationTask
  var enlargerTarget: EnlargerTarget
  var ilfordGBarTarget: IlfordGBarTarget
  var referenceTempC: Double
  var activeDatasetID: UUID
  var datasets: [DensityDataset]

  static func makeDefault(name: String = "Untitled Calibration Project") -> DensityProject {
    let remembered = UserDefaultsTemplate.load()
    let first = DensityDataset.makeDefault(index: 1)
    return DensityProject(
      id: UUID(),
      name: name,
      calibrationTask: remembered.calibrationTask,
      enlargerTarget: remembered.enlargerTarget,
      ilfordGBarTarget: remembered.ilfordGBarTarget,
      referenceTempC: remembered.referenceTempC,
      activeDatasetID: first.id,
      datasets: [first]
    )
  }
}

