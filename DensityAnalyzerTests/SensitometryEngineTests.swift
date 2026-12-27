// -----------------------------------------------------------------------------
// SensitometryEngineTests.swift
// DensityAnalyzerTests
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
//   27/12/2026  Paul Willmott - SensitometryEngineTests.swift created using
//                               Apple Swift Testing framework
// -----------------------------------------------------------------------------

import Foundation
import CoreGraphics
import Testing
@testable import DensityAnalyzer

@Suite("Sensitometry Engine Tests")
struct SensitometryEngineTests {
  private let sampleElevenStepInputs: [Int: String] = [
    0: "0.13", 1: "0.21", 2: "0.36", 3: "0.57", 4: "0.80",
    5: "1.02", 6: "1.22", 7: "1.34", 8: "1.43", 9: "1.52", 10: "1.60"
  ]

  @Test("Net density subtracts Base + Fog and clamps at zero")
  func netDensitySubtraction() {
    let inputs: [Int: String] = [0: "0.09", 1: "0.21", 5: "1.02"]
    let (rows, result) = DensityAnalyzerEngine.analyze(
      mode: .elevenStep,
      basePlusFogText: "0.11",
      rawInputs: inputs,
      testedEI: 125
    )

    #expect(abs(result.basePlusFog - 0.11) < 1e-6)
    let step0 = rows.first { $0.id == 0 }
    let step1 = rows.first { $0.id == 1 }
    let step5 = rows.first { $0.id == 5 }

    #expect(step0?.netDensity == 0.0)
    #expect(abs((step1?.netDensity ?? 0) - 0.10) < 1e-6)
    #expect(abs((step5?.netDensity ?? 0) - 0.91) < 1e-6)
  }

  @Test("Zone I net density of 0.10 preserves tested EI")
  func effectiveEIAtNominalThreshold() {
    let (_, result) = DensityAnalyzerEngine.analyze(
      mode: .elevenStep,
      basePlusFogText: "0.11",
      rawInputs: sampleElevenStepInputs,
      testedEI: 125
    )

    #expect(result.recommendedEI == 125)
  }

  @Test("Zone I net density of 0.22 (+1 stop) doubles effective EI")
  func effectiveEIOneStopGain() {
    var boosted = sampleElevenStepInputs
    boosted[1] = "0.33" // 0.33 - 0.11 = 0.22 net (+0.12 over 0.10 = +1.0 stop)

    let (_, result) = DensityAnalyzerEngine.analyze(
      mode: .elevenStep,
      basePlusFogText: "0.11",
      rawInputs: boosted,
      testedEI: 100
    )

    #expect(result.recommendedEI == 200)
  }

  @Test("Kodak SE-1 Contrast Index and Ilford G-bar solve within expected range")
  func contrastIndexAndIlfordGBar() {
    let (_, result) = DensityAnalyzerEngine.analyze(
      mode: .elevenStep,
      basePlusFogText: "0.11",
      rawInputs: sampleElevenStepInputs,
      testedEI: 125
    )

    let ci = result.contrastIndexData?.contrastIndex ?? 0.0
    let gBar = result.ilfordGBar ?? 0.0
    let gamma = result.gammaData?.gamma ?? 0.0

    #expect(ci > 0.50 && ci < 0.65)
    #expect(gBar > 0.55 && gBar < 0.72)
    #expect(gamma > 0.65 && gamma < 0.85)
  }

  @Test("Two-point logarithmic Time/C.I. regression solves target development time")
  func multiPointTimeCIRegression() {
    let pinned = PinnedCurveTest(
      id: UUID(),
      label: "Test 01 (8:00)",
      devTimeMinutes: 8.0,
      temperatureC: 20.0,
      testedEI: 125,
      contrastIndex: 0.45,
      ilfordGBar: 0.52,
      isoLogEm: 0.30,
      isoDeltaD: 0.68,
      points: []
    )

    let rec = DensityAnalyzerEngine.solveDevelopmentTime(
      currentTimeMMSS: "14:00",
      currentCI: 0.65,
      pinnedTests: [pinned],
      target: .diffusion // Target C.I. 0.56
    )

    #expect(rec != nil)
    #expect(rec?.isTwoPointExact == true)
    let mins = rec?.recommendedMinutes ?? 0.0
    #expect(mins > 10.5 && mins < 11.8)
  }
}

