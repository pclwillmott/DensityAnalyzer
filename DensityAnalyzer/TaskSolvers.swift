// -----------------------------------------------------------------------------
// TaskSolvers.swift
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
//   27/12/2026  Paul Willmott - TaskSolvers.swift created for Ilford G-bar,
//                               Temperature k, and ISO 6 Film Speed tasks
//   30/12/2026  Paul Willmott - Updated solveIlfordDevelopmentTime to use
//                               EnlargerTarget after removing IlfordGBarTarget
// -----------------------------------------------------------------------------

import Foundation
import CoreGraphics

enum TaskSolvers {
  // MARK: - 1. Ilford Average Gradient (G-bar) Development Time Solver
  static func solveIlfordDevelopmentTime(
    currentTimeMMSS: String,
    currentGBar: Double?,
    pinnedTests: [PinnedCurveTest],
    target: EnlargerTarget
  ) -> DevTimeRecommendation? {
    let targetG = target.targetGBar
    var samples: [(time: Double, gBar: Double)] = pinnedTests.compactMap { test in
      guard let g = test.ilfordGBar else { return nil }
      return (test.devTimeMinutes, g)
    }

    if let tNow = DevTimeFormatter.parseMinutes(from: currentTimeMMSS), let gNow = currentGBar {
      if !samples.contains(where: { abs($0.time - tNow) < 0.02 }) {
        samples.append((tNow, gNow))
      }
    }

    let valid = samples.filter { $0.time > 0 && $0.gBar > 0.05 }.sorted { $0.time < $1.time }
    guard !valid.isEmpty else { return nil }

    if valid.count >= 2 {
      let n = Double(valid.count)
      let xs = valid.map { log($0.time) }
      let ys = valid.map { $0.gBar }

      let sumX = xs.reduce(0, +)
      let sumY = ys.reduce(0, +)
      let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
      let sumXX = xs.reduce(0) { $0 + $1 * $1 }

      let denom = (n * sumXX) - (sumX * sumX)
      if abs(denom) > 1e-6 {
        let b = ((n * sumXY) - (sumX * sumY)) / denom
        let a = (sumY - b * sumX) / n

        if b > 0.02 {
          let exactMinutes = exp((targetG - a) / b)
          let clamped = min(60.0, max(1.0, exactMinutes))
          let formattedTime = DevTimeFormatter.formatMMSS(minutes: clamped)
          let desc = String(
            format: "Exact %d-pt Time/Ḡ fit → Develop %@ for %@ (Ḡ %.2f)",
            valid.count, formattedTime, target.shortName, targetG
          )
          return DevTimeRecommendation(recommendedMinutes: clamped, isTwoPointExact: true, explanation: desc)
        }
      }
    }

    let single = valid.last!
    let estMinutes = single.time * pow(targetG / single.gBar, 1.0 / 0.65)
    let clamped = min(60.0, max(1.0, estMinutes))
    let formattedTime = DevTimeFormatter.formatMMSS(minutes: clamped)
    let desc = String(
      format: "1-pt estimate → Try %@ for %@ Ḡ %.2f (check another dataset to fit Time/Ḡ)",
      formattedTime, target.shortName, targetG
    )
    return DevTimeRecommendation(recommendedMinutes: clamped, isTwoPointExact: false, explanation: desc)
  }

  // MARK: - 2. Arrhenius Temperature Decay Constant (k) Solver
  // Model: Time_new = Time_old * exp(-k * (T_new - T_old))
  // Linearized: ln(Time) = -k * T + C
  static func solveTemperatureConstantK(
    currentTempC: Double,
    currentTimeMMSS: String,
    pinnedTests: [PinnedCurveTest]
  ) -> TemperatureConstantResult? {
    var samples: [(tempC: Double, timeMin: Double)] = pinnedTests.map {
      ($0.temperatureC, $0.devTimeMinutes)
    }

    if let tNow = DevTimeFormatter.parseMinutes(from: currentTimeMMSS), tNow > 0 {
      if !samples.contains(where: { abs($0.tempC - currentTempC) < 0.05 }) {
        samples.append((currentTempC, tNow))
      }
    }

    let valid = samples.filter { $0.timeMin > 0 }.sorted { $0.tempC < $1.tempC }
    guard valid.count >= 2 else { return nil }

    let n = Double(valid.count)
    let xs = valid.map { $0.tempC }
    let ys = valid.map { log($0.timeMin) }

    let sumX = xs.reduce(0, +)
    let sumY = ys.reduce(0, +)
    let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
    let sumXX = xs.reduce(0) { $0 + $1 * $1 }

    let denom = (n * sumXX) - (sumX * sumX)
    guard abs(denom) > 1e-6 else { return nil }

    let slope = ((n * sumXY) - (sumX * sumY)) / denom
    let k = -slope
    guard k > 0.005, k < 0.30 else { return nil }

    let q10 = exp(10.0 * k)
    let pctPerDegree = (exp(-k) - 1.0) * 100.0
    let refMatch = closestLiteratureConstant(k: k)

    let headline = String(
      format: "k = %.4f °C⁻¹  •  Q₁₀ = %.2f×  (%.1f%% / +1°C)",
      k, q10, pctPerDegree
    )
    let detail = String(
      format: "Fitted across %d temperature tests • Closest reference: %@",
      valid.count, refMatch
    )

    return TemperatureConstantResult(
      k: k,
      q10: q10,
      percentChangePerDegreeC: pctPerDegree,
      sampleCount: valid.count,
      referenceMatch: refMatch,
      headline: headline,
      detail: detail
    )
  }

  private static func closestLiteratureConstant(k: Double) -> String {
    let references: [(k: Double, label: String)] = [
      (0.0810, "Kodak HC-110 (k = 0.081)"),
      (0.0862, "Ilford / 9% Rule (k = 0.0862)"),
      (0.0916, "Stock D-76 / ID-11 (k = 0.0916, Q₁₀ = 2.50)"),
      (0.0940, "Dilute D-76 / ID-11 1+1 (k = 0.094)")
    ]
    let best = references.min { abs($0.k - k) < abs($1.k - k) } ?? references[1]
    return best.label
  }

  // MARK: - 3. Official ISO 6 Film Speed Solver (ISO 6:1993 & ISO 6:1974)
  // Point m: D = Base+Fog + 0.10 -> log10(Hm)
  // Point n: log10(Hn) = log10(Hm) + 1.30 -> ΔD = Dn - Dm (target = 0.80 ± 0.05)
  // Annex A: Interpolate log10(Hm) across development series at ΔD = 0.80
  static func solveISOSpeed(
    currentISOData: ISOPointMData?,
    testedEI: Int,
    pinnedTests: [PinnedCurveTest]
  ) -> ISOSpeedResult? {
    func absoluteLogHm(relativeLogEm: Double, sampleEI: Int) -> Double {
      let baseLogHm = log10(0.80 / Double(max(6, sampleEI)))
      return baseLogHm + (relativeLogEm - 0.30)
    }

    var series: [(deltaD: Double, absLogHm: Double)] = pinnedTests.compactMap { test in
      guard let relX = test.isoLogEm, let dD = test.isoDeltaD else { return nil }
      return (dD, absoluteLogHm(relativeLogEm: relX, sampleEI: test.testedEI))
    }

    if let curr = currentISOData {
      let absX = absoluteLogHm(relativeLogEm: curr.relativeLogEm, sampleEI: testedEI)
      if !series.contains(where: { abs($0.deltaD - curr.deltaD) < 0.005 }) {
        series.append((curr.deltaD, absX))
      }
    }

    guard !series.isEmpty else { return nil }

    let solvedLogHm: Double
    let isInterpolated: Bool

    if series.count >= 2 {
      // ISO 6:1993 Annex A: linear regression of log10(Hm) vs ΔD evaluated at ΔD = 0.80
      let n = Double(series.count)
      let xs = series.map { $0.deltaD }
      let ys = series.map { $0.absLogHm }

      let sumX = xs.reduce(0, +)
      let sumY = ys.reduce(0, +)
      let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
      let sumXX = xs.reduce(0) { $0 + $1 * $1 }

      let denom = (n * sumXX) - (sumX * sumX)
      if abs(denom) > 1e-6 {
        let slope = ((n * sumXY) - (sumX * sumY)) / denom
        let intercept = (sumY - slope * sumX) / n
        solvedLogHm = intercept + slope * 0.80
        isInterpolated = true
      } else {
        solvedLogHm = series.min(by: { abs($0.deltaD - 0.80) < abs($1.deltaD - 0.80) })!.absLogHm
        isInterpolated = false
      }
    } else {
      solvedLogHm = series[0].absLogHm
      isInterpolated = false
    }

    let rounded = ISO6SpeedTable.lookup(log10Hm: solvedLogHm)
    let formattedISO = "ISO \(rounded.arithmetic)/\(rounded.logarithmic)°"

    let headline: String
    let detail: String

    if isInterpolated {
      headline = "\(formattedISO)  (Annex A ΔD = 0.80 fit across \(series.count) tests)"
      detail = String(format: "Solved log₁₀(Hm) = %.2f at ΔD = 0.80 (1.30 log E span above B+F+0.10)", solvedLogHm)
    } else {
      let dD = series[0].deltaD
      let withinTolerance = abs(dD - 0.80) <= 0.05
      let status = withinTolerance
        ? String(format: "ΔD = %.2f (within ISO 6 0.80 ± 0.05 tolerance)", dD)
        : String(format: "ΔD = %.2f (target 0.80 ± 0.05 — overlay more dev times for Annex A fit)", dD)
      headline = "\(formattedISO)  (log₁₀ Hm = \(String(format: "%.2f", solvedLogHm)))"
      detail = status
    }

    return ISOSpeedResult(
      log10Hm: solvedLogHm,
      arithmeticSpeed: rounded.arithmetic,
      logarithmicSpeed: rounded.logarithmic,
      isAnnexAInterpolated: isInterpolated,
      sampleCount: series.count,
      headline: headline,
      detail: detail
    )
  }
}
