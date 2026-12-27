// -----------------------------------------------------------------------------
// DensityModels.swift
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
//     24/12/2026  Paul Willmott - DensityModels.swift created
// -----------------------------------------------------------------------------

import Foundation
import CoreGraphics

struct ZoneDensityRow: Identifiable {
    let id: Int
    let stepLabel: String
    let logE: Double
    let rawDensity: Double?
    let netDensity: Double?
    let benchmarkNote: String
    var isBasePlusFog: Bool = false
}

struct ContrastIndexGeometry {
    let contrastIndex: Double
    let center: CGPoint
    let innerPoint: CGPoint
    let outerPoint: CGPoint
}

struct GammaGeometry {
    let gamma: Double
    let startPoint: CGPoint
    let endPoint: CGPoint
}

struct PinnedCurveTest: Identifiable, Codable, Equatable {
    let id: UUID
    let label: String
    let devTimeMinutes: Double
    let contrastIndex: Double
    let points: [CGPoint]
}

struct DevTimeRecommendation {
    let recommendedMinutes: Double
    let isTwoPointExact: Bool
    let explanation: String
}

struct CurveAnalysisResult {
    let basePlusFog: Double
    let zoneINet: Double?
    let zoneVIIINet: Double?
    let dMaxNet: Double?
    let densityRange: Double?
    let averageGradient: Double?
    let ilfordGBar: Double?
    let shoulderSlope: Double?
    let recommendedEI: Int?
    let contrastIndexData: ContrastIndexGeometry?
    let gammaData: GammaGeometry?
    let speedVerdict: String
    let developmentVerdict: String
    let paperGradeVerdict: String
    let shoulderVerdict: String
}

enum DensityAnalyzerEngine {
    static func analyze(
        mode: WedgeStepMode,
        basePlusFogText: String,
        rawInputs: [Int: String],
        testedEI: Int
    ) -> (rows: [ZoneDensityRow], result: CurveAnalysisResult) {
        
        let dMin = Double(basePlusFogText.trimmingCharacters(in: .whitespaces)) ?? 0.0
        let count = mode.stepCount
        let inc = mode.stepIncrement
        
        var rows: [ZoneDensityRow] = [
            ZoneDensityRow(
                id: -1,
                stepLabel: "Base + Fog (D-min)",
                logE: 0.0,
                rawDensity: Double(basePlusFogText.trimmingCharacters(in: .whitespaces)),
                netDensity: nil,
                benchmarkNote: "Unexposed fixed-out film base",
                isBasePlusFog: true
            )
        ]
        
        for idx in 0..<count {
            let logE = Double(idx) * inc
            let reverseStepNum = count - idx
            let rawStr = (rawInputs[idx] ?? "").trimmingCharacters(in: .whitespaces)
            let raw = Double(rawStr)
            let net: Double? = raw.map { max(0.0, $0 - dMin) }
            
            let (zoneText, note) = metadataForStep(idx: idx, reverseStepNum: reverseStepNum, mode: mode)
            
            rows.append(ZoneDensityRow(
                id: idx,
                stepLabel: zoneText,
                logE: logE,
                rawDensity: raw,
                netDensity: net,
                benchmarkNote: note
            ))
        }
        
        var curvePoints: [CGPoint] = []
        for row in rows where !row.isBasePlusFog {
            if let raw = row.rawDensity {
                curvePoints.append(CGPoint(x: row.logE, y: raw))
            }
        }
        curvePoints.sort { $0.x < $1.x }
        
        let ciGeometry = solveKodakContrastIndex(points: curvePoints, dMin: dMin)
        let gammaGeometry = solveStraightLineGamma(points: curvePoints)
        let ilfordGBar = solveIlfordGBar(points: curvePoints, dMin: dMin)
        
        let z1Net = rows.first(where: { !$0.isBasePlusFog && abs($0.logE - 0.30) < 0.01 })?.netDensity
        let z8Net = rows.first(where: { !$0.isBasePlusFog && abs($0.logE - 2.40) < 0.01 })?.netDensity
        let z10Net = rows.first(where: { !$0.isBasePlusFog && abs($0.logE - 3.00) < 0.01 })?.netDensity
        let dMaxNet = rows.filter { !$0.isBasePlusFog }.compactMap(\.netDensity).max()
        
        let densityRange: Double? = (z1Net != nil && z8Net != nil) ? max(0.0, z8Net! - z1Net!) : nil
        let avgGradient: Double? = densityRange.map { $0 / 2.10 }
        let shoulderSlope: Double? = (z8Net != nil && z10Net != nil) ? max(0.0, (z10Net! - z8Net!) / 0.60) : nil
        
        let (recEI, speedVerdict) = evaluateSpeed(z1Net: z1Net, testedEI: testedEI)
        let devVerdict = evaluateDevelopment(ciGeometry: ciGeometry, gammaGeometry: gammaGeometry)
        let paperVerdict = evaluatePaperGrade(densityRange: densityRange)
        let shoulderVerdict = evaluateShoulder(shoulderSlope: shoulderSlope, avgGradient: avgGradient)
        
        let result = CurveAnalysisResult(
            basePlusFog: dMin,
            zoneINet: z1Net,
            zoneVIIINet: z8Net,
            dMaxNet: dMaxNet,
            densityRange: densityRange,
            averageGradient: avgGradient,
            ilfordGBar: ilfordGBar,
            shoulderSlope: shoulderSlope,
            recommendedEI: recEI,
            contrastIndexData: ciGeometry,
            gammaData: gammaGeometry,
            speedVerdict: speedVerdict,
            developmentVerdict: devVerdict,
            paperGradeVerdict: paperVerdict,
            shoulderVerdict: shoulderVerdict
        )
        
        return (rows, result)
    }
  private static let romanZones = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
  
  private static func metadataForStep(idx: Int, reverseStepNum: Int, mode: WedgeStepMode) -> (String, String) {
      if mode == .elevenStep {
          let roman = idx < romanZones.count ? romanZones[idx] : "\(idx)"
          let label = "Step \(reverseStepNum) (Zone \(roman))"
          switch idx {
          case 1:  return (label, "Zone I speed threshold (~0.10 net)")
          case 5:  return (label, "Zone V middle grey")
          case 8:  return (label, "Zone VIII highlight (~1.30 net)")
          default: return (label, "")
          }
      } else {
          let zVal = Double(idx) * 0.5
          let isWholeZone = zVal.truncatingRemainder(dividingBy: 1) == 0
          let wholeIdx = Int(zVal)
          let roman = wholeIdx < romanZones.count ? romanZones[wholeIdx] : "\(wholeIdx)"
          let label = isWholeZone ? "Step \(reverseStepNum) (Zone \(roman))" : "Step \(reverseStepNum)"
          switch idx {
          case 2:  return (label, "Zone I speed threshold (~0.10 net)")
          case 10: return (label, "Zone V middle grey")
          case 16: return (label, "Zone VIII highlight (~1.30 net)")
          default: return (label, "")
          }
      }
  }

  private static func evaluateSpeed(z1Net: Double?, testedEI: Int) -> (Int?, String) {
      guard let z1 = z1Net else {
          return (nil, "Enter Base + Fog and Zone I (log E 0.30) density")
      }
      let stopDelta = (z1 - 0.10) / 0.12
      let rawEI = Double(testedEI) * pow(2.0, stopDelta)
      let roundedEI = max(6, Int((rawEI / 5.0).rounded() * 5))
      
      if abs(z1 - 0.10) <= 0.02 {
          return (roundedEI, "Spot-on! Keep EI \(testedEI) (Zone I = \(String(format: "%.2f", z1)) net)")
      } else {
          return (roundedEI, "Zone I = \(String(format: "%.2f", z1)) net → Rate film at EI \(roundedEI)")
      }
  }
  
  private static func evaluateDevelopment(ciGeometry: ContrastIndexGeometry?, gammaGeometry: GammaGeometry?) -> String {
      guard let ci = ciGeometry?.contrastIndex else {
          return "Enter readings across toe & straight line for Contrast Index"
      }
      let gammaSuffix = gammaGeometry != nil ? String(format: " (γ = %.2f)", gammaGeometry!.gamma) : ""
      
      if ci >= 0.52 && ci <= 0.60 {
          return String(format: "C.I. = %.2f%@ — Ideal for diffusion enlarger (target ~0.56)", ci, gammaSuffix)
      } else if ci >= 0.42 && ci < 0.52 {
          return String(format: "C.I. = %.2f%@ — Ideal for condenser enlarger (target ~0.45)", ci, gammaSuffix)
      } else if ci > 0.60 {
          return String(format: "C.I. = %.2f%@ — High contrast; reduce dev time ~15–20%% (N-1)", ci, gammaSuffix)
      } else {
          return String(format: "C.I. = %.2f%@ — Low contrast; extend dev time ~15–20%% (N+1)", ci, gammaSuffix)
      }
  }
  
  private static func evaluatePaperGrade(densityRange: Double?) -> String {
      guard let dr = densityRange else {
          return "Enter Zone I & Zone VIII for paper grade match"
      }
      let diffGrade: String
      switch dr {
      case ..<0.75:       diffGrade = "Grade 4–5"
      case 0.75..<0.95:   diffGrade = "Grade 3.5"
      case 0.95..<1.15:   diffGrade = "Grade 2.5–3"
      case 1.15...1.38:   diffGrade = "Grade 2 (Normal)"
      case 1.38..<1.60:   diffGrade = "Grade 1–1.5"
      default:            diffGrade = "Grade 0–0.5"
      }
      
      let condGrade: String
      switch dr {
      case ..<0.65:       condGrade = "Grade 4"
      case 0.65..<0.85:   condGrade = "Grade 3"
      case 0.85..<1.00:   condGrade = "Grade 2.5"
      case 1.00...1.20:   condGrade = "Grade 2 (Normal)"
      case 1.20..<1.40:   condGrade = "Grade 1"
      default:            condGrade = "Grade 0"
      }
      
      return String(format: "ΔD = %.2f → Diffusion: %@  |  Condenser: %@", dr, diffGrade, condGrade)
  }
  
  private static func evaluateShoulder(shoulderSlope: Double?, avgGradient: Double?) -> String {
      guard let sh = shoulderSlope, let gBar = avgGradient, gBar > 0 else {
          return "Enter Zone VIII & Zone X to evaluate highlight shoulder"
      }
      let ratio = sh / gBar
      if ratio < 0.65 {
          return String(format: "Compensating shoulder (slope %.2f) — resists highlight blowouts", sh)
      } else if ratio <= 1.05 {
          return String(format: "Linear highlight separation (slope %.2f) — crisp Zone VIII–X detail", sh)
      } else {
          return String(format: "Upswept shoulder (slope %.2f) — watch for highlight blocking", sh)
      }
  }
  
  static func solveIlfordGBar(points: [CGPoint], dMin: Double) -> Double? {
      guard points.count >= 2,
            let firstPt = points.first,
            let lastPt = points.last else { return nil }
      
      let minX = Double(firstPt.x)
      let maxX = Double(lastPt.x)
      let targetD1 = dMin + 0.10
      
      var x1: Double? = nil
      for i in 0..<(points.count - 1) {
          let px1 = Double(points[i].x), py1 = Double(points[i].y)
          let px2 = Double(points[i + 1].x), py2 = Double(points[i + 1].y)
          
          if py1 <= targetD1 && py2 >= targetD1 {
              let spanY = py2 - py1
              let t = spanY > 0 ? (targetD1 - py1) / spanY : 0.0
              x1 = px1 + t * (px2 - px1)
              break
          }
      }
      
      guard let startX = x1 else { return nil }
      let endX = startX + 1.50
      guard let d2 = interpolateDensity(points: points, minX: minX, maxX: maxX, at: endX) else {
          return nil
      }
      
      return (d2 - targetD1) / 1.50
  }
  static func solveDevelopmentTime(
      currentTimeMMSS: String,
      currentCI: Double?,
      pinnedTests: [PinnedCurveTest],
      target: EnlargerTarget
  ) -> DevTimeRecommendation? {
      let targetCI = target.targetCI
      var samples: [(time: Double, ci: Double)] = pinnedTests.map { ($0.devTimeMinutes, $0.contrastIndex) }
      
      if let tNow = DevTimeFormatter.parseMinutes(from: currentTimeMMSS), let ciNow = currentCI {
          if !samples.contains(where: { abs($0.time - tNow) < 0.02 }) {
              samples.append((tNow, ciNow))
          }
      }
      
      let valid = samples.filter { $0.time > 0 && $0.ci > 0.05 }.sorted { $0.time < $1.time }
      guard !valid.isEmpty else { return nil }
      
      if valid.count >= 2 {
          let n = Double(valid.count)
          let xs = valid.map { log($0.time) }
          let ys = valid.map { $0.ci }
          
          let sumX = xs.reduce(0, +)
          let sumY = ys.reduce(0, +)
          let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
          let sumXX = xs.reduce(0) { $0 + $1 * $1 }
          
          let denom = (n * sumXX) - (sumX * sumX)
          if abs(denom) > 1e-6 {
              let b = ((n * sumXY) - (sumX * sumY)) / denom
              let a = (sumY - b * sumX) / n
              
              if b > 0.02 {
                  let exactMinutes = exp((targetCI - a) / b)
                  let clamped = min(60.0, max(1.0, exactMinutes))
                  let formattedTime = DevTimeFormatter.formatMMSS(minutes: clamped)
                  let desc = String(
                      format: "Exact %d-pt Time/C.I. fit → Develop %@ for %@ (C.I. %.2f)",
                      valid.count, formattedTime, target.shortName, targetCI
                  )
                  return DevTimeRecommendation(recommendedMinutes: clamped, isTwoPointExact: true, explanation: desc)
              } else {
                  let latest = valid.last!
                  let estMinutes = latest.time * pow(targetCI / latest.ci, 1.0 / 0.65)
                  let clamped = min(60.0, max(1.0, estMinutes))
                  let formattedTime = DevTimeFormatter.formatMMSS(minutes: clamped)
                  let desc = String(
                      format: "Non-monotonic C.I. across tests — 1-pt fallback: %@ for %@",
                      formattedTime, target.shortName
                  )
                  return DevTimeRecommendation(recommendedMinutes: clamped, isTwoPointExact: false, explanation: desc)
              }
          }
      }
      
      let single = valid[0]
      let estMinutes = single.time * pow(targetCI / single.ci, 1.0 / 0.65)
      let clamped = min(60.0, max(1.0, estMinutes))
      let formattedTime = DevTimeFormatter.formatMMSS(minutes: clamped)
      let desc = String(
          format: "1-pt estimate → Try %@ for %@ (check another dataset to fit Time/C.I.)",
          formattedTime, target.shortName
      )
      return DevTimeRecommendation(recommendedMinutes: clamped, isTwoPointExact: false, explanation: desc)
  }
  
  static func solveStraightLineGamma(points: [CGPoint]) -> GammaGeometry? {
      let straightPts = points.filter { Double($0.x) >= 0.75 && Double($0.x) <= 2.25 }
      let targetPts = straightPts.count >= 3 ? straightPts : points
      guard targetPts.count >= 3 else { return nil }
      
      let n = Double(targetPts.count)
      let sumX = targetPts.reduce(0.0) { $0 + Double($1.x) }
      let sumY = targetPts.reduce(0.0) { $0 + Double($1.y) }
      let sumXY = targetPts.reduce(0.0) { $0 + Double($1.x) * Double($1.y) }
      let sumXX = targetPts.reduce(0.0) { $0 + Double($1.x) * Double($1.x) }
      
      let denom = (n * sumXX) - (sumX * sumX)
      guard abs(denom) > 1e-6 else { return nil }
      
      let slope = ((n * sumXY) - (sumX * sumY)) / denom
      let intercept = (sumY - slope * sumX) / n
      guard slope > 0.05 else { return nil }
      
      let xStart = Double(targetPts.first!.x)
      let xEnd = Double(targetPts.last!.x)
      let p1 = CGPoint(x: xStart, y: slope * xStart + intercept)
      let p2 = CGPoint(x: xEnd, y: slope * xEnd + intercept)
      
      return GammaGeometry(gamma: slope, startPoint: p1, endPoint: p2)
  }
  
  static func solveKodakContrastIndex(points: [CGPoint], dMin: Double) -> ContrastIndexGeometry? {
      guard points.count >= 3, let firstPt = points.first, let lastPt = points.last else {
          return nil
      }
      
      let minX = Double(firstPt.x)
      let maxX = Double(lastPt.x)
      
      func slopeError(at x0: Double) -> (err: Double, geom: ContrastIndexGeometry)? {
          guard let pInner = findArcIntersectionFast(points: points, minX: minX, maxX: maxX, x0: x0, dMin: dMin, radius: 0.2),
                let pOuter = findArcIntersectionFast(points: points, minX: minX, maxX: maxX, x0: x0, dMin: dMin, radius: 2.2) else {
              return nil
          }
          let dx1 = Double(pInner.x) - x0
          let dx2 = Double(pOuter.x) - x0
          guard dx1 > 0.01, dx2 > 0.1 else { return nil }
          
          let slope1 = (Double(pInner.y) - dMin) / dx1
          let slope2 = (Double(pOuter.y) - dMin) / dx2
          let ci = (Double(pOuter.y) - Double(pInner.y)) / (Double(pOuter.x) - Double(pInner.x))
          let geom = ContrastIndexGeometry(
              contrastIndex: ci,
              center: CGPoint(x: x0, y: dMin),
              innerPoint: pInner,
              outerPoint: pOuter
          )
          return (abs(slope1 - slope2), geom)
      }
      
      var bestX0: Double? = nil
      var bestResult: (err: Double, geom: ContrastIndexGeometry)? = nil
      
      for s in 0...50 {
          let x0 = -0.3 + (Double(s) / 50.0) * 2.5
          if let res = slopeError(at: x0) {
              if bestResult == nil || res.err < bestResult!.err {
                  bestResult = res
                  bestX0 = x0
              }
          }
      }
      
      if let centerApprox = bestX0 {
          for s in -10...10 {
              let x0 = centerApprox + (Double(s) / 10.0) * 0.05
              if let res = slopeError(at: x0), res.err < (bestResult?.err ?? .greatestFiniteMagnitude) {
                  bestResult = res
              }
          }
      }
      
      guard let final = bestResult, final.err < 0.05 else { return nil }
      return final.geom
  }
  
  private static func interpolateDensity(points: [CGPoint], minX: Double, maxX: Double, at x: Double) -> Double? {
      guard x >= minX, x <= maxX else { return nil }
      for i in 0..<(points.count - 1) {
          let x1 = Double(points[i].x)
          let y1 = Double(points[i].y)
          let x2 = Double(points[i + 1].x)
          let y2 = Double(points[i + 1].y)
          
          if x >= x1 && x <= x2 {
              let span = x2 - x1
              let t = span > 0 ? (x - x1) / span : 0.0
              return y1 + t * (y2 - y1)
          }
      }
      return Double(points.last?.y ?? 0)
  }
  
  private static func findArcIntersectionFast(
      points: [CGPoint],
      minX: Double,
      maxX: Double,
      x0: Double,
      dMin: Double,
      radius: Double
  ) -> CGPoint? {
      var lo = max(minX, x0)
      var hi = min(maxX, x0 + radius)
      guard hi > lo,
            let dLo = interpolateDensity(points: points, minX: minX, maxX: maxX, at: lo),
            let dHi = interpolateDensity(points: points, minX: minX, maxX: maxX, at: hi) else {
          return nil
      }
      
      let fLo = hypot(lo - x0, dLo - dMin) - radius
      let fHi = hypot(hi - x0, dHi - dMin) - radius
      guard fLo <= 0.0 && fHi >= 0.0 else { return nil }
      
      for _ in 0..<14 {
          let mid = 0.5 * (lo + hi)
          guard let dMid = interpolateDensity(points: points, minX: minX, maxX: maxX, at: mid) else { break }
          let fMid = hypot(mid - x0, dMid - dMin) - radius
          if fMid <= 0.0 {
              lo = mid
          } else {
              hi = mid
          }
      }
      
      let exactX = 0.5 * (lo + hi)
      guard let exactD = interpolateDensity(points: points, minX: minX, maxX: maxX, at: exactX) else { return nil }
      return CGPoint(x: exactX, y: exactD)
  }
}
