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
//   30/12/2026  Paul Willmott - Renamed RollMetadata to FilmStripMetadata and
//                               updated default strip title to "Strip 01"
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
  case diffusion = "Diffusion (C.I. 0.56 / Ḡ 0.62)"
  case condenser = "Condenser (C.I. 0.45 / Ḡ 0.55)"

  var id: String { rawValue }
  var targetCI: Double { self == .diffusion ? 0.56 : 0.45 }
  var targetGBar: Double { self == .diffusion ? 0.62 : 0.55 }
  var shortName: String { self == .diffusion ? "Diffusion" : "Condenser" }
}

enum AgitationProtocol: String, CaseIterable, Identifiable, Codable {
  case ilfordStandard          = "Ilford Standard (4 inv / 10s every min)"
  case ilfordGentle            = "Ilford Gentle (4 inv start, 2 inv / 5s every min)"
  case kodakStandard           = "Kodak Standard (5 inv / 5s every 30s)"
  case kodakTMax               = "Kodak T-Max (7 inv / 5s start, then 5 inv every 30s)"
  case kodakInitial30Then30s   = "Kodak 30s Initial + 5 inv / 5s every 30s"
  case kodakInitial30Then60s   = "Kodak / Fuji / Foma (30s initial + 5 inv / 5s every min)"
  case pmkPyro15s              = "PMK / Pyro Staining (30s initial + 2 inv every 15s)"
  case continuous              = "Continuous / Rotary Agitation"
  case gentleEveryMinute       = "Gentle Acutance (1 inv / 5s every min)"
  case minimalEveryThreeMin    = "Minimal Agitation (30s initial + 2 inv every 3 min)"
  case semiStand               = "Semi-Stand (30s initial, 1 inv at midpoint)"
  case semiStandTwoCycle       = "Semi-Stand 2-Cycle (60s initial + 2 inv at 1/3 & 2/3)"
  case trueStand               = "True Stand (60s initial, then undisturbed)"

  var id: String { rawValue }

  var fullDescription: String {
    switch self {
    case .ilfordStandard:
      return "Ilford Standard — 4 inversions in 10s at start, then 4 inversions in 10s every minute thereafter"
    case .ilfordGentle:
      return "Ilford Gentle — 4 inversions in 10s at start, then 2 gentle inversions in 5s every minute"
    case .kodakStandard:
      return "Kodak Standard — 5 inversions in 5s every 30 seconds"
    case .kodakTMax:
      return "Kodak T-Max — 7 inversions in 5s at start, then 5 inversions in 5s every 30 seconds thereafter"
    case .kodakInitial30Then30s:
      return "Kodak J-78 / F-4017 — 30s continuous agitation at start, then 5 inversions in 5s every 30 seconds"
    case .kodakInitial30Then60s:
      return "Kodak / Fuji / Foma — 30s continuous agitation at start, then 5 inversions in 5s every minute"
    case .pmkPyro15s:
      return "PMK / Pyro Staining — 30s continuous agitation at start, then 2 gentle inversions every 15 seconds"
    case .continuous:
      return "Continuous / Rotary — Constant gentle agitation throughout development"
    case .gentleEveryMinute:
      return "Gentle Acutance — 1 gentle inversion in 5s at start, then 1 gentle inversion in 5s every minute"
    case .minimalEveryThreeMin:
      return "Minimal Agitation — 30s gentle agitation at start, then 2 gentle inversions every 3 minutes"
    case .semiStand:
      return "Semi-Stand — 30s gentle inversions at start, then 1 gentle inversion at halfway mark"
    case .semiStandTwoCycle:
      return "Semi-Stand 2-Cycle — 60s gentle agitation at start, then 2 gentle inversions at 1/3 and 2/3 marks"
    case .trueStand:
      return "True Stand — 60s gentle agitation at start, then undisturbed for remainder of development"
    }
  }
}

struct RememberedDefaults: Codable {
  var calibrationTask: CalibrationTask
  var enlargerTarget: EnlargerTarget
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
      calibrationTask: .developmentTime,
      enlargerTarget: .diffusion,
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
  var widestAperture: LensApertureValue
  var narrowestAperture: LensApertureValue
  var supportsHalfStops: Bool
  var widestAllowedAperture: ApertureStop
  var narrowestAllowedAperture: ApertureStop
  var meteredAperture: ApertureStop
  var meteredShutter: ShutterSpeed
  var slowestShutter: ShutterSpeed
  var fastestShutter: ShutterSpeed
  var blankFrames: Int

  enum CodingKeys: String, CodingKey {
    case lensID
    case lensName
    case widestAperture
    case narrowestAperture
    case supportsHalfStops
    case widestAllowedAperture
    case narrowestAllowedAperture
    case meteredAperture
    case meteredShutter
    case slowestShutter
    case fastestShutter
    case blankFrames
  }

  init(
    lensID: UUID?,
    lensName: String,
    widestAperture: LensApertureValue,
    narrowestAperture: LensApertureValue,
    supportsHalfStops: Bool,
    widestAllowedAperture: ApertureStop? = nil,
    narrowestAllowedAperture: ApertureStop? = nil,
    meteredAperture: ApertureStop,
    meteredShutter: ShutterSpeed,
    slowestShutter: ShutterSpeed,
    fastestShutter: ShutterSpeed,
    blankFrames: Int
  ) {
    self.lensID = lensID
    self.lensName = lensName
    self.widestAperture = widestAperture
    self.narrowestAperture = narrowestAperture
    self.supportsHalfStops = supportsHalfStops
    let lensStops = LensProfile(
      id: lensID ?? UUID(),
      name: lensName,
      widestAperture: widestAperture,
      narrowestAperture: narrowestAperture,
      supportsHalfStops: supportsHalfStops
    ).availableApertures(allowHalfStops: true)
    self.widestAllowedAperture = widestAllowedAperture ?? lensStops.first ?? .f2_8
    self.narrowestAllowedAperture = narrowestAllowedAperture ?? lensStops.last ?? .f22
    self.meteredAperture = meteredAperture
    self.meteredShutter = meteredShutter
    self.slowestShutter = slowestShutter
    self.fastestShutter = fastestShutter
    self.blankFrames = blankFrames
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    lensID = try container.decodeIfPresent(UUID.self, forKey: .lensID)
    lensName = try container.decode(String.self, forKey: .lensName)
    supportsHalfStops = try container.decode(Bool.self, forKey: .supportsHalfStops)

    if let val = try? container.decode(LensApertureValue.self, forKey: .widestAperture) {
      widestAperture = val
    } else if let legacy = try? container.decode(ApertureStop.self, forKey: .widestAperture) {
      widestAperture = LensApertureValue.fromLegacyStop(legacy)
    } else {
      widestAperture = .f2_8
    }

    if let val = try? container.decode(LensApertureValue.self, forKey: .narrowestAperture) {
      narrowestAperture = val
    } else if let legacy = try? container.decode(ApertureStop.self, forKey: .narrowestAperture) {
      narrowestAperture = LensApertureValue.fromLegacyStop(legacy)
    } else {
      narrowestAperture = .f22
    }

    let lensStops = LensProfile(
      id: lensID ?? UUID(),
      name: lensName,
      widestAperture: widestAperture,
      narrowestAperture: narrowestAperture,
      supportsHalfStops: supportsHalfStops
    ).availableApertures(allowHalfStops: true)

    widestAllowedAperture = try container.decodeIfPresent(ApertureStop.self, forKey: .widestAllowedAperture)
      ?? lensStops.first ?? .f2_8
    narrowestAllowedAperture = try container.decodeIfPresent(ApertureStop.self, forKey: .narrowestAllowedAperture)
      ?? lensStops.last ?? .f22
    meteredAperture = try container.decode(ApertureStop.self, forKey: .meteredAperture)
    meteredShutter = try container.decode(ShutterSpeed.self, forKey: .meteredShutter)
    slowestShutter = try container.decode(ShutterSpeed.self, forKey: .slowestShutter)
    fastestShutter = try container.decode(ShutterSpeed.self, forKey: .fastestShutter)
    blankFrames = try container.decode(Int.self, forKey: .blankFrames)
  }

  var effectiveLensProfile: LensProfile {
    LensProfile(
      id: lensID ?? UUID(),
      name: lensName,
      widestAperture: widestAperture,
      narrowestAperture: narrowestAperture,
      supportsHalfStops: supportsHalfStops
    )
  }

  func validApertures(for wedgeMode: WedgeStepMode) -> [ApertureStop] {
    let lensStops = effectiveLensProfile.availableApertures(allowHalfStops: wedgeMode == .twentyOneStep)
    let low = min(widestAllowedAperture.rawValue, narrowestAllowedAperture.rawValue)
    let high = max(widestAllowedAperture.rawValue, narrowestAllowedAperture.rawValue)
    let bounded = lensStops.filter { $0.rawValue >= low && $0.rawValue <= high }
    return bounded.isEmpty ? lensStops : bounded
  }

  var validShutters: [ShutterSpeed] {
    let low = min(slowestShutter.rawValue, fastestShutter.rawValue)
    let high = max(slowestShutter.rawValue, fastestShutter.rawValue)
    return ShutterSpeed.allCases.filter { $0.rawValue >= low && $0.rawValue <= high }
  }

  mutating func clampMeteredAperture(for wedgeMode: WedgeStepMode) {
    let lensStops = effectiveLensProfile.availableApertures(allowHalfStops: wedgeMode == .twentyOneStep)
    if !lensStops.contains(widestAllowedAperture), let first = lensStops.first {
      widestAllowedAperture = first
    }
    if !lensStops.contains(narrowestAllowedAperture), let last = lensStops.last {
      narrowestAllowedAperture = last
    }
    if widestAllowedAperture.rawValue > narrowestAllowedAperture.rawValue {
      narrowestAllowedAperture = widestAllowedAperture
    }

    let validStops = validApertures(for: wedgeMode)
    if !validStops.contains(meteredAperture), let nearest = validStops.min(by: {
      abs($0.rawValue - meteredAperture.rawValue) < abs($1.rawValue - meteredAperture.rawValue)
    }) {
      meteredAperture = nearest
    }
  }

  mutating func apply(lens: LensProfile, wedgeMode: WedgeStepMode) {
    let didChangeLens = (lensID != lens.id)
    lensID = lens.id
    lensName = lens.name
    widestAperture = lens.widestAperture
    narrowestAperture = lens.narrowestAperture
    supportsHalfStops = lens.supportsHalfStops

    let lensStops = lens.availableApertures(allowHalfStops: wedgeMode == .twentyOneStep)
    if didChangeLens {
      widestAllowedAperture = lensStops.first ?? .f2_8
      narrowestAllowedAperture = lensStops.last ?? .f22
    }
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
      widestAllowedAperture: .f2_8,
      narrowestAllowedAperture: .f22,
      meteredAperture: .f8,
      meteredShutter: .s1_30,
      slowestShutter: .s1,
      fastestShutter: .s1_60,
      blankFrames: 2
    )
  }
}

struct FilmStripMetadata: Equatable, Codable {
  var rollNumber: String
  var testDate: Date
  var filmStock: String
  var filmBatchNumber: String = ""
  var filmExpiryDate: String = ""
  var testedEI: Int
  var developer: String
  var devTime: String
  var temperatureC: Double
  var agitation: AgitationProtocol = .ilfordStandard

  enum CodingKeys: String, CodingKey {
    case rollNumber
    case testDate
    case filmStock
    case filmBatchNumber
    case filmExpiryDate
    case testedEI
    case developer
    case devTime
    case temperatureC
    case agitation
  }

  init(
    rollNumber: String,
    testDate: Date,
    filmStock: String,
    filmBatchNumber: String = "",
    filmExpiryDate: String = "",
    testedEI: Int,
    developer: String,
    devTime: String,
    temperatureC: Double,
    agitation: AgitationProtocol = .ilfordStandard
  ) {
    self.rollNumber = rollNumber
    self.testDate = testDate
    self.filmStock = filmStock
    self.filmBatchNumber = filmBatchNumber
    self.filmExpiryDate = filmExpiryDate
    self.testedEI = testedEI
    self.developer = developer
    self.devTime = devTime
    self.temperatureC = temperatureC
    self.agitation = agitation
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    rollNumber = try container.decode(String.self, forKey: .rollNumber)
    testDate = try container.decode(Date.self, forKey: .testDate)
    filmStock = try container.decode(String.self, forKey: .filmStock)
    filmBatchNumber = try container.decodeIfPresent(String.self, forKey: .filmBatchNumber) ?? ""
    filmExpiryDate = try container.decodeIfPresent(String.self, forKey: .filmExpiryDate) ?? ""
    testedEI = try container.decode(Int.self, forKey: .testedEI)
    developer = try container.decode(String.self, forKey: .developer)
    devTime = try container.decode(String.self, forKey: .devTime)
    temperatureC = try container.decode(Double.self, forKey: .temperatureC)
    agitation = try container.decodeIfPresent(AgitationProtocol.self, forKey: .agitation) ?? .ilfordStandard
  }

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
  var metadata: FilmStripMetadata
  var exposureSettings: CameraExposureSettings
  var basePlusFog: String
  var rawInputs: [Int: String]

  var displayTitle: String {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty { return trimmed }
    let no = metadata.rollNumber.isEmpty ? "Strip" : "No. \(metadata.rollNumber)"
    let time = metadata.devTime.isEmpty ? "" : " (\(metadata.devTime))"
    return "\(no) — \(metadata.filmStock)\(time)"
  }

  static func makeDefault(index: Int = 1) -> DensityDataset {
    let remembered = UserDefaultsTemplate.load()
    return DensityDataset(
      id: UUID(),
      title: String(format: "Strip %02d", index),
      isOverlayed: false,
      wedgeMode: remembered.wedgeMode,
      metadata: FilmStripMetadata(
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
      referenceTempC: remembered.referenceTempC,
      activeDatasetID: first.id,
      datasets: [first]
    )
  }
}

