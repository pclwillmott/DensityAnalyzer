// -----------------------------------------------------------------------------
// DensityAnalyzerEngine+MultiCurve.swift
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
//   27/12/2026  Paul Willmott - Multi-curve solvers for Kodak C.I., Ilford Ḡ,
//                               Arrhenius Temperature Constant k & ISO 6:1993
// -----------------------------------------------------------------------------

import Foundation

struct ContrastTimeFitResult {
  let recommendedMinutes: Double
  let targetValue: Double
  let sampleCount: Int
  let formattedRecommendation: String
  let detailText: String
}

extension DensityAnalyzerEngine {
  static func fitTimeForTargetCI(
    curves: [PinnedCurveTest],
    targetCI: Double
  ) -> ContrastTimeFitResult? {
    let valid = curves.filter { $0.devTimeMinutes > 0 && $0.contrastIndex > 0 }
    guard valid.count >= 2 else { return nil }

    // Fit C.I. = a + b * ln(t)
    let xs = valid.map { log($0.devTimeMinutes) }
    let ys = valid.map { $0.contrastIndex }
    guard let (a, b) = linearRegression(xs: xs, ys: ys), abs(b) > 1e-6 else { return nil }

    let rawMinutes = exp((targetCI - a) / b)
    let clampedMinutes = min(60.0, max(1.0, rawMinutes))
    let formattedTime = DevTimeFormatter.formatMMSS(minutes: clampedMinutes, roundToFiveSeconds: true)

    return ContrastTimeFitResult(
      recommendedMinutes: clampedMinutes,
      targetValue: targetCI,
      sampleCount: valid.count,
      formattedRecommendation: "Target C.I. \(String(format: "%.2f", targetCI)) → \(formattedTime) (from \(valid.count) strips)",
      detailText: "Logarithmic Time / C.I. regression across \(valid.count) checked test strips."
    )
  }

  static func fitTimeForTargetIlfordGBar(
    curves: [PinnedCurveTest],
    targetGBar: Double
  ) -> ContrastTimeFitResult? {
    let valid = curves.compactMap { curve -> (time: Double, gBar: Double)? in
      guard curve.devTimeMinutes > 0, let g = curve.ilfordGBar, g > 0 else { return nil }
      return (curve.devTimeMinutes, g)
    }
    guard valid.count >= 2 else { return nil }

    // Fit Ḡ = a + b * ln(t)
    let xs = valid.map { log($0.time) }
    let ys = valid.map { $0.gBar }
    guard let (a, b) = linearRegression(xs: xs, ys: ys), abs(b) > 1e-6 else { return nil }

    let rawMinutes = exp((targetGBar - a) / b)
    let clampedMinutes = min(60.0, max(1.0, rawMinutes))
    let formattedTime = DevTimeFormatter.formatMMSS(minutes: clampedMinutes, roundToFiveSeconds: true)

    return ContrastTimeFitResult(
      recommendedMinutes: clampedMinutes,
      targetValue: targetGBar,
      sampleCount: valid.count,
      formattedRecommendation: "Target Ilford Ḡ \(String(format: "%.2f", targetGBar)) → \(formattedTime) (from \(valid.count) strips)",
      detailText: "Logarithmic Time / Ḡ regression across \(valid.count) checked test strips."
    )
  }

  static func fitTemperatureConstantK(
    curves: [PinnedCurveTest]
  ) -> TemperatureConstantResult? {
    let valid = curves.filter { $0.devTimeMinutes > 0 }
    guard valid.count >= 2 else { return nil }

    // Fit ln(t) = a - k * T
    let temps = valid.map { $0.temperatureC }
    let distinctTemps = Set(temps.map { ($0 * 10.0).rounded() })
    guard distinctTemps.count >= 2 else { return nil }

    let logTimes = valid.map { log($0.devTimeMinutes) }
    guard let (_, slope) = linearRegression(xs: temps, ys: logTimes) else { return nil }

    let k = -slope
    guard k > 0.01 && k < 0.25 else { return nil }

    let q10 = exp(k * 10.0)
    let pctPerDegree = (exp(-k) - 1.0) * 100.0

    let referenceMatch: String
    if abs(k - 0.0810) < 0.003 {
      referenceMatch = "Matches Kodak HC-110 (0.0810)"
    } else if abs(k - 0.0862) < 0.003 {
      referenceMatch = "Matches Ilford / 9% Rule (0.0862)"
    } else if abs(k - 0.0916) < 0.002 {
      referenceMatch = "Matches Stock D-76 / ID-11 (0.0916)"
    } else if abs(k - 0.0940) < 0.003 {
      referenceMatch = "Matches Dilute D-76 1+1 (0.0940)"
    } else {
      referenceMatch = "Empirical developer constant"
    }

    return TemperatureConstantResult(
      k: k,
      q10: q10,
      percentChangePerDegreeC: pctPerDegree,
      sampleCount: valid.count,
      referenceMatch: referenceMatch,
      headline: String(format: "k = %.4f °C⁻¹  (Q₁₀ = %.2f×, %.1f%% / +1°C)", k, q10, pctPerDegree),
      detail: "\(referenceMatch) — fitted across \(valid.count) strips."
    )
  }

  static func solveISOSpeed(
    curves: [PinnedCurveTest],
    meteredReferenceEI: Int
  ) -> ISOSpeedResult? {
    let valid = curves.compactMap { curve -> (relLogEm: Double, deltaD: Double)? in
      guard let em = curve.isoLogEm, let dd = curve.isoDeltaD else { return nil }
      return (em, dd)
    }
    guard !valid.isEmpty else { return nil }

    let refEI = max(6, meteredReferenceEI)
    let zoneVExposureLuxSec = 0.80 / Double(refEI)
    let log10ZoneV = log10(zoneVExposureLuxSec)

    var targetRelLogEm = valid[0].relLogEm
    var isInterpolated = false

    if valid.count >= 2 {
      let dds = valid.map { $0.deltaD }
      let ems = valid.map { $0.relLogEm }
      if let (a, b) = linearRegression(xs: dds, ys: ems), abs(b) < 2.0 {
        targetRelLogEm = a + b * 0.80
        isInterpolated = true
      }
    }

    // Relative log E is anchored at Zone V (0 EV = 1.50 on the 0.0–3.0 scale)
    let log10Hm = log10ZoneV + (targetRelLogEm - 1.50)
    let rounded = ISO6SpeedTable.lookup(log10Hm: log10Hm)
    let formattedISO = "ISO \(rounded.arithmetic)/\(rounded.logarithmic)°"

    let detailText = isInterpolated
      ? String(format: "Annex A interpolated at ΔD = 0.80 across %d strips (log₁₀ Hm = %.2f).", valid.count, log10Hm)
      : String(format: "Single-strip evaluation (ΔD = %.2f, log₁₀ Hm = %.2f) — check 2+ strips for Annex A ΔD = 0.80 fit.", valid[0].deltaD, log10Hm)

    return ISOSpeedResult(
      log10Hm: log10Hm,
      arithmeticSpeed: rounded.arithmetic,
      logarithmicSpeed: rounded.logarithmic,
      isAnnexAInterpolated: isInterpolated,
      sampleCount: valid.count,
      headline: "Official Film Speed: \(formattedISO)",
      detail: detailText
    )
  }

  private static func linearRegression(xs: [Double], ys: [Double]) -> (intercept: Double, slope: Double)? {
    guard xs.count == ys.count, xs.count >= 2 else { return nil }
    let n = Double(xs.count)
    let sumX = xs.reduce(0, +)
    let sumY = ys.reduce(0, +)
    let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
    let sumXX = xs.reduce(0) { $0 + $1 * $1 }
    let denom = n * sumXX - sumX * sumX
    guard abs(denom) > 1e-12 else { return nil }
    let slope = (n * sumXY - sumX * sumY) / denom
    let intercept = (sumY - slope * sumX) / n
    return (intercept, slope)
  }
}
