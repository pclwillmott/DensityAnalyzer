// -----------------------------------------------------------------------------
// CalibrationTask.swift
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
//   27/12/2026  Paul Willmott - CalibrationTask.swift created
//   27/12/2026  Paul Willmott - Added developNegative project type,
//                               isSensitometric flag & defaultProjectName
// -----------------------------------------------------------------------------

import Foundation

enum CalibrationTask: String, CaseIterable, Identifiable, Codable {
  case developNegative = "develop_negative"
  case kodakContrastIndex = "kodak_ci"
  case ilfordAverageGradient = "ilford_gbar"
  case temperatureConstantK = "temp_k"
  case isoFilmSpeed = "iso_speed"

  var id: String { rawValue }

  var isSensitometric: Bool {
    self != .developNegative
  }

  var shortTitle: String {
    switch self {
    case .developNegative:
      return "Develop Negative"
    case .kodakContrastIndex:
      return "Kodak C.I. Time"
    case .ilfordAverageGradient:
      return "Ilford Ḡ Time"
    case .temperatureConstantK:
      return "Temp Constant (k)"
    case .isoFilmSpeed:
      return "ISO 6:1993 Speed"
    }
  }

  var menuTitle: String {
    switch self {
    case .developNegative:
      return "Develop Regular Negative"
    case .kodakContrastIndex:
      return "Kodak Contrast Index (C.I.) Time"
    case .ilfordAverageGradient:
      return "Ilford Average Gradient (Ḡ) Time"
    case .temperatureConstantK:
      return "Temperature Decay Constant (k)"
    case .isoFilmSpeed:
      return "Official ISO 6:1993 Film Speed"
    }
  }

  var subtitle: String {
    switch self {
    case .developNegative:
      return "Log regular film parameters and run the darkroom Development Assistant"
    case .kodakContrastIndex:
      return "Calculate development time for target Kodak Contrast Index"
    case .ilfordAverageGradient:
      return "Calculate development time for target Ilford Average Gradient (Ḡ)"
    case .temperatureConstantK:
      return "Solve Arrhenius thermal decay constant (k) & Q₁₀ factor"
    case .isoFilmSpeed:
      return "Determine ISO 6:1993 speed (ΔD = 0.80 across 1.30 log E)"
    }
  }

  var systemImage: String {
    switch self {
    case .developNegative:
      return "film"
    case .kodakContrastIndex:
      return "chart.line.uptrend.xyaxis"
    case .ilfordAverageGradient:
      return "ruler"
    case .temperatureConstantK:
      return "thermometer.medium"
    case .isoFilmSpeed:
      return "gauge.with.dots.needle.67percent"
    }
  }

  var defaultProjectName: String {
    switch self {
    case .developNegative:
      return "Film Development Session"
    case .kodakContrastIndex:
      return "Kodak C.I. Calibration"
    case .ilfordAverageGradient:
      return "Ilford Ḡ Calibration"
    case .temperatureConstantK:
      return "Temperature Constant (k) Test"
    case .isoFilmSpeed:
      return "ISO 6:1993 Speed Test"
    }
  }
}

enum IlfordGBarTarget: String, CaseIterable, Identifiable, Codable {
  case diffusion = "Diffusion (Target Ḡ 0.62)"
  case condenser = "Condenser (Target Ḡ 0.55)"

  var id: String { rawValue }
  var targetGBar: Double { self == .diffusion ? 0.62 : 0.55 }
  var shortName: String { self == .diffusion ? "Diffusion" : "Condenser" }
}

struct TemperatureConstantResult {
  let k: Double
  let q10: Double
  let percentChangePerDegreeC: Double
  let sampleCount: Int
  let referenceMatch: String
  let headline: String
  let detail: String
}

struct ISOSpeedResult {
  let log10Hm: Double
  let arithmeticSpeed: Int
  let logarithmicSpeed: Int
  let isAnnexAInterpolated: Bool
  let sampleCount: Int
  let headline: String
  let detail: String

  var formattedISO: String {
    "ISO \(arithmeticSpeed)/\(logarithmicSpeed)°"
  }
}

enum ISO6SpeedTable {
  private struct Entry {
    let minLogHm: Double
    let maxLogHm: Double
    let arithmetic: Int
    let logarithmic: Int
  }

  // Official ISO 6:1993 Table 1 (1/3-stop increments)
  private static let entries: [Entry] = [
    Entry(minLogHm: -3.65, maxLogHm: -3.55, arithmetic: 3200, logarithmic: 36),
    Entry(minLogHm: -3.55, maxLogHm: -3.45, arithmetic: 2500, logarithmic: 35),
    Entry(minLogHm: -3.45, maxLogHm: -3.35, arithmetic: 2000, logarithmic: 34),
    Entry(minLogHm: -3.35, maxLogHm: -3.25, arithmetic: 1600, logarithmic: 33),
    Entry(minLogHm: -3.25, maxLogHm: -3.15, arithmetic: 1250, logarithmic: 32),
    Entry(minLogHm: -3.15, maxLogHm: -3.05, arithmetic: 1000, logarithmic: 31),
    Entry(minLogHm: -3.05, maxLogHm: -2.95, arithmetic: 800,  logarithmic: 30),
    Entry(minLogHm: -2.95, maxLogHm: -2.85, arithmetic: 640,  logarithmic: 29),
    Entry(minLogHm: -2.85, maxLogHm: -2.75, arithmetic: 500,  logarithmic: 28),
    Entry(minLogHm: -2.75, maxLogHm: -2.65, arithmetic: 400,  logarithmic: 27),
    Entry(minLogHm: -2.65, maxLogHm: -2.55, arithmetic: 320,  logarithmic: 26),
    Entry(minLogHm: -2.55, maxLogHm: -2.45, arithmetic: 250,  logarithmic: 25),
    Entry(minLogHm: -2.45, maxLogHm: -2.35, arithmetic: 200,  logarithmic: 24),
    Entry(minLogHm: -2.35, maxLogHm: -2.25, arithmetic: 160,  logarithmic: 23),
    Entry(minLogHm: -2.25, maxLogHm: -2.15, arithmetic: 125,  logarithmic: 22),
    Entry(minLogHm: -2.15, maxLogHm: -2.05, arithmetic: 100,  logarithmic: 21),
    Entry(minLogHm: -2.05, maxLogHm: -1.95, arithmetic: 80,   logarithmic: 20),
    Entry(minLogHm: -1.95, maxLogHm: -1.85, arithmetic: 64,   logarithmic: 19),
    Entry(minLogHm: -1.85, maxLogHm: -1.75, arithmetic: 50,   logarithmic: 18),
    Entry(minLogHm: -1.75, maxLogHm: -1.65, arithmetic: 40,   logarithmic: 17),
    Entry(minLogHm: -1.65, maxLogHm: -1.55, arithmetic: 32,   logarithmic: 16),
    Entry(minLogHm: -1.55, maxLogHm: -1.45, arithmetic: 25,   logarithmic: 15),
    Entry(minLogHm: -1.45, maxLogHm: -1.35, arithmetic: 20,   logarithmic: 14),
    Entry(minLogHm: -1.35, maxLogHm: -1.25, arithmetic: 16,   logarithmic: 13),
    Entry(minLogHm: -1.25, maxLogHm: -1.15, arithmetic: 12,   logarithmic: 12),
    Entry(minLogHm: -1.15, maxLogHm: -1.05, arithmetic: 10,   logarithmic: 11),
    Entry(minLogHm: -1.05, maxLogHm: -0.95, arithmetic: 8,    logarithmic: 10),
    Entry(minLogHm: -0.95, maxLogHm: -0.85, arithmetic: 6,    logarithmic: 9)
  ]

  static func lookup(log10Hm: Double) -> (arithmetic: Int, logarithmic: Int) {
    if let match = entries.first(where: { log10Hm >= $0.minLogHm && log10Hm < $0.maxLogHm }) {
      return (match.arithmetic, match.logarithmic)
    }
    if log10Hm < -3.65 {
      return (3200, 36)
    }
    if log10Hm >= -0.85 {
      return (6, 9)
    }
    let hm = pow(10.0, log10Hm)
    let rawS = 0.80 / hm
    let logDeg = Int((1.0 + 10.0 * log10(rawS)).rounded())
    return (max(6, Int(rawS.rounded())), logDeg)
  }
}
