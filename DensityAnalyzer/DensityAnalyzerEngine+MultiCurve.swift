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
//   30/12/2026  Paul Willmott - Added target-convergence confidence (100% on
//                               exact match, 95–99% within ±0.015 darkroom
//                               tolerance), local bracket regression & explicit
//                               diagnostics for identical or inverted strips
// -----------------------------------------------------------------------------

import Foundation

struct ContrastTimeFitResult {
  let recommendedMinutes: Double
  let targetValue: Double
  let sampleCount: Int
  let confidencePercent: Int
  let isExtrapolated: Bool
  let isTargetConverged: Bool
  let rSquared: Double?
  let confidenceSummary: String
  let formattedRecommendation: String
  let detailText: String
}

enum ContrastTimeEvaluation {
  case solved(ContrastTimeFitResult)
  case invalidData(String)
  case insufficientSamples
}

extension DensityAnalyzerEngine {
  static func fitTimeForTargetCI(
    curves: [PinnedCurveTest],
    targetCI: Double
  ) -> ContrastTimeFitResult? {
    if case .solved(let res) = evaluateTimeForTargetCI(curves: curves, targetCI: targetCI) {
      return res
    }
    return nil
  }

  static func fitTimeForTargetIlfordGBar(
    curves: [PinnedCurveTest],
    targetGBar: Double
  ) -> ContrastTimeFitResult? {
    if case .solved(let res) = evaluateTimeForTargetIlfordGBar(curves: curves, targetGBar: targetGBar) {
      return res
    }
    return nil
  }

  static func evaluateTimeForTargetCI(
    curves: [PinnedCurveTest],
    targetCI: Double
  ) -> ContrastTimeEvaluation {
    let samples = curves.compactMap { curve -> (time: Double, contrast: Double)? in
      guard curve.devTimeMinutes > 0, curve.contrastIndex > 0 else { return nil }
      return (curve.devTimeMinutes, curve.contrastIndex)
    }
    return evaluateContrastFit(
      samples: samples,
      targetValue: targetCI,
      metricLabel: "C.I."
    )
  }

  static func evaluateTimeForTargetIlfordGBar(
    curves: [PinnedCurveTest],
    targetGBar: Double
  ) -> ContrastTimeEvaluation {
    let samples = curves.compactMap { curve -> (time: Double, contrast: Double)? in
      guard curve.devTimeMinutes > 0, let g = curve.ilfordGBar, g > 0 else { return nil }
      return (curve.devTimeMinutes, g)
    }
    return evaluateContrastFit(
      samples: samples,
      targetValue: targetGBar,
      metricLabel: "Ilford Ḡ"
    )
  }

  private static func evaluateContrastFit(
    samples: [(time: Double, contrast: Double)],
    targetValue: Double,
    metricLabel: String
  ) -> ContrastTimeEvaluation {
    guard samples.count >= 2 else { return .insufficientSamples }

    let activeSamples: [(time: Double, contrast: Double)]
    if samples.count >= 4 {
      activeSamples = Array(
        samples
          .sorted { abs($0.contrast - targetValue) < abs($1.contrast - targetValue) }
          .prefix(3)
      )
    } else {
      activeSamples = samples
    }

    let xs = activeSamples.map { log($0.time) }
    let ys = activeSamples.map { $0.contrast }

    guard let (a, b) = linearRegression(xs: xs, ys: ys) else {
      return .invalidData("Selected strips have identical development times—use strips with different times.")
    }
    guard b > 1e-6 else {
      return .invalidData("Selected strips show inverted contrast vs. time (longer time has lower \(metricLabel)). Verify each strip's development time.")
    }

    let rawMinutes = exp((targetValue - a) / b)
    let clampedMinutes = min(60.0, max(1.0, rawMinutes))
    let formattedTime = DevTimeFormatter.formatMMSS(minutes: clampedMinutes, roundToFiveSeconds: true)

    let minY = ys.min() ?? targetValue
    let maxY = ys.max() ?? targetValue
    let spanY = max(0.02, maxY - minY)
    let closestDelta = ys.map { abs($0 - targetValue) }.min() ?? 1.0
    let isTargetConverged = closestDelta <= 0.015
    let isExtrapolated = !isTargetConverged && ((targetValue < minY - 0.005) || (targetValue > maxY + 0.005))

    var rSquared: Double? = nil
    if activeSamples.count >= 3 {
      let meanY = ys.reduce(0, +) / Double(ys.count)
      let ssTot = ys.reduce(0) { $0 + pow($1 - meanY, 2) }
      let ssRes = zip(xs, ys).reduce(0) { acc, pair in
        let predicted = a + b * pair.0
        return acc + pow(pair.1 - predicted, 2)
      }
      if ssTot > 1e-9 {
        rSquared = max(0.0, min(1.0, 1.0 - (ssRes / ssTot)))
      }
    }

    let confidencePercent: Int
    if closestDelta <= 0.005 {
      confidencePercent = 100
    } else if closestDelta <= 0.015 {
      let fraction = (0.015 - closestDelta) / 0.010
      confidencePercent = Int((95.0 + fraction * 4.0).rounded())
    } else {
      var score: Double
      if let r2 = rSquared {
        score = 72.0 + (r2 * 22.0)
      } else {
        let minT = activeSamples.map(\.time).min() ?? 1.0
        let maxT = activeSamples.map(\.time).max() ?? 1.0
        let ratio = maxT / max(0.1, minT)
        score = ratio >= 1.25 ? 82.0 : 74.0
      }

      if isExtrapolated {
        let overshoot = targetValue < minY ? (minY - targetValue) : (targetValue - maxY)
        let relativeOvershoot = overshoot / spanY
        score -= min(28.0, 12.0 + relativeOvershoot * 16.0)
      }

      confidencePercent = Int(max(25.0, min(94.0, score.rounded())))
    }

    var summaryParts: [String] = []
    if closestDelta <= 0.005 {
      summaryParts.append("Target verified")
    } else if closestDelta <= 0.015 {
      summaryParts.append("Within darkroom tolerance (±0.015)")
    } else {
      summaryParts.append("\(activeSamples.count)-strip fit")
      if let r2 = rSquared {
        summaryParts.append(String(format: "R² = %.3f", r2))
      }
      summaryParts.append(isExtrapolated ? "Extrapolated" : "Interpolated")
    }
    let confidenceSummary = summaryParts.joined(separator: " • ")

    return .solved(ContrastTimeFitResult(
      recommendedMinutes: clampedMinutes,
      targetValue: targetValue,
      sampleCount: activeSamples.count,
      confidencePercent: confidencePercent,
      isExtrapolated: isExtrapolated,
      isTargetConverged: isTargetConverged,
      rSquared: rSquared,
      confidenceSummary: confidenceSummary,
      formattedRecommendation: "Target \(metricLabel) \(String(format: "%.2f", targetValue)) → \(formattedTime) (\(confidencePercent)% confidence)",
      detailText: "Logarithmic Time / \(metricLabel) regression (\(confidenceSummary))."
    ))
  }
  static func fitTemperatureConstantK(
    curves: [PinnedCurveTest]
  ) -> TemperatureConstantResult? {
    let valid = curves.filter { $0.devTimeMinutes > 0 }
    guard valid.count >= 2 else { return nil }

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
