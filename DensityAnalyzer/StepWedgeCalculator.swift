// -----------------------------------------------------------------------------
// StepWedgeCalculator.swift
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
//   24/12/2026  Paul Willmott - StepWedgeCalculator.swift created
//   27/12/2026  Paul Willmott - Added reciprocity failure shutter compensation
//                               for selected film stock & clamped step flagging
//   30/12/2026  Paul Willmott - Used settings.validApertures(for:) to enforce
//                               separate step-wedge min/max aperture bounds
// -----------------------------------------------------------------------------

import Foundation

struct StepWedgeCalculator {
  static let romanZones = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

  static func generate(
    wedgeMode: WedgeStepMode,
    settings: CameraExposureSettings,
    filmStock: String = ""
  ) -> [ExposureStep] {

    let lens = settings.effectiveLensProfile
    let reciprocity = FilmStockPreset.reciprocityModel(for: filmStock)
    let useHalfStops = (wedgeMode == .twentyOneStep) && lens.supportsHalfStops
    let usableApertures = settings.validApertures(for: wedgeMode)
      .sorted { $0.rawValue > $1.rawValue }

    let usableShutters = settings.validShutters
      .sorted { $0.rawValue > $1.rawValue }

    guard !usableApertures.isEmpty, !usableShutters.isEmpty else { return [] }

    var steps: [ExposureStep] = []
    var currentFrame = 1

    if settings.blankFrames > 0 {
      let frameLabel = settings.blankFrames == 1 ? "1" : "1–\(settings.blankFrames)"
      steps.append(ExposureStep(
        frame: frameLabel,
        ev: nil,
        zone: "",
        aperture: "—",
        shutterSpeed: "Lens Cap On",
        note: "Film Base + Fog (D-min)"
      ))
      currentFrame += settings.blankFrames
    }

    let effectiveAp = usableApertures.first { $0 == settings.meteredAperture }
      ?? usableApertures.min { abs($0.rawValue - settings.meteredAperture.rawValue) < abs($1.rawValue - settings.meteredAperture.rawValue) }!
    let effectiveSh = usableShutters.first { $0 == settings.meteredShutter }
      ?? usableShutters.min { abs($0.rawValue - settings.meteredShutter.rawValue) < abs($1.rawValue - settings.meteredShutter.rawValue) }!

    let baseApIdx = usableApertures.firstIndex(of: effectiveAp) ?? 0
    let baseShIdx = usableShutters.firstIndex(of: effectiveSh) ?? 0

    let evStride = (wedgeMode == .elevenStep) ? 2 : 1
    let apStopsPerClick: Double = useHalfStops ? 0.5 : 1.0

    for halfEV in stride(from: -10, through: 10, by: evStride) {
      let ev = Double(halfEV) * 0.5
      var apIdx = baseApIdx
      var shIdx = baseShIdx
      var unfulfilledEV: Double = 0.0

      if ev < 0 {
        var remaining = abs(ev)
        let maxApClicks = Int(floor(remaining / apStopsPerClick))
        let apClicks = min(maxApClicks, apIdx)
        apIdx -= apClicks
        remaining -= Double(apClicks) * apStopsPerClick

        let wantedShClicks = Int(round(remaining))
        let shClicks = min(wantedShClicks, shIdx)
        shIdx -= shClicks
        unfulfilledEV = remaining - Double(shClicks)
      } else if ev > 0 {
        var remaining = ev
        let maxApClicks = Int(floor(remaining / apStopsPerClick))
        let apClicks = min(maxApClicks, (usableApertures.count - 1) - apIdx)
        apIdx += apClicks
        remaining -= Double(apClicks) * apStopsPerClick

        let wantedShClicks = Int(round(remaining))
        let shClicks = min(wantedShClicks, (usableShutters.count - 1) - shIdx)
        shIdx += shClicks
        unfulfilledEV = remaining - Double(shClicks)
      }

      let chosenShutter = usableShutters[shIdx]
      let meteredSec = chosenShutter.seconds
      let correctedSec = reciprocity.correctedSeconds(forMetered: meteredSec)
      let hasReciprocityShift = (correctedSec - meteredSec) >= 0.4

      let shutterText: String
      if hasReciprocityShift {
        let corrLabel = ReciprocityModel.formatExposureDuration(correctedSec)
        shutterText = "\(chosenShutter.label) → \(corrLabel)"
      } else {
        shutterText = chosenShutter.label
      }

      let isClamped = unfulfilledEV >= 0.25
      let zoneLabel = formatZoneLabel(ev: ev)
      var noteParts: [String] = []
      let baseNote = noteForEV(ev)
      if !baseNote.isEmpty { noteParts.append(baseNote) }
      if hasReciprocityShift { noteParts.append("Reciprocity adjusted") }
      if isClamped { noteParts.append("Clamped by limits") }

      steps.append(ExposureStep(
        frame: "\(currentFrame)",
        ev: ev,
        zone: zoneLabel,
        aperture: usableApertures[apIdx].label,
        shutterSpeed: shutterText,
        note: noteParts.joined(separator: " • "),
        isClamped: isClamped
      ))

      currentFrame += 1
    }

    return steps
  }

  private static func formatZoneLabel(ev: Double) -> String {
    let zVal = ev + 5.0
    guard abs(zVal.truncatingRemainder(dividingBy: 1.0)) < 0.01 else {
      return ""
    }
    let whole = Int(zVal)
    let roman = (0..<romanZones.count).contains(whole) ? romanZones[whole] : "\(whole)"
    return "Zone \(roman)"
  }

  private static func noteForEV(_ ev: Double) -> String {
    switch ev {
    case -5.0: return "Pure black / below threshold"
    case -4.0: return "Shadow threshold (sets film EI)"
    case 0.0:  return "Metered Grey Card (18%)"
    case 3.0:  return "Textured highlight (sets dev time)"
    case 5.0:  return "Specular white / maximum density"
    default:   return ""
    }
  }
}
