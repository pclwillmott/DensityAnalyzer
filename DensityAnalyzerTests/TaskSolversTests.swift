// -----------------------------------------------------------------------------
// TaskSolversTests.swift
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
//   27/12/2026  Paul Willmott - TaskSolversTests.swift created using Apple
//                               Swift Testing framework
// -----------------------------------------------------------------------------

import Foundation
import CoreGraphics
import Testing
@testable import DensityAnalyzer

@Suite("Task Solvers & ISO 6:1993 Tests")
struct TaskSolversTests {
  @Test("Arrhenius temperature decay constant k and Q10 match literature values")
  func arrheniusConstantKSolver() {
    // Stock D-76 Q10 = 2.50 -> k = ln(2.5)/10 ≈ 0.091629
    // At 20°C = 10.0 min; at 24°C = 10 * exp(-0.091629 * 4) ≈ 6.931 min (6:56)
    let test20 = PinnedCurveTest(
      id: UUID(),
      label: "20°C Strip",
      devTimeMinutes: 10.0,
      temperatureC: 20.0,
      testedEI: 125,
      contrastIndex: 0.56,
      ilfordGBar: 0.62,
      isoLogEm: nil,
      isoDeltaD: nil,
      points: []
    )

    let result = TaskSolvers.solveTemperatureConstantK(
      currentTempC: 24.0,
      currentTimeMMSS: "6:56",
      pinnedTests: [test20]
    )

    #expect(result != nil)
    #expect(abs((result?.k ?? 0.0) - 0.0916) < 0.001)
    #expect(abs((result?.q10 ?? 0.0) - 2.50) < 0.03)
  }

  @Test("Ilford Average Gradient (G-bar) time fit solves exact target minutes")
  func ilfordGBarTimeSolver() {
    let shortStrip = PinnedCurveTest(
      id: UUID(),
      label: "8:00 Strip",
      devTimeMinutes: 8.0,
      temperatureC: 20.0,
      testedEI: 125,
      contrastIndex: 0.46,
      ilfordGBar: 0.50,
      isoLogEm: nil,
      isoDeltaD: nil,
      points: []
    )

    let rec = TaskSolvers.solveIlfordDevelopmentTime(
      currentTimeMMSS: "14:00",
      currentGBar: 0.72,
      pinnedTests: [shortStrip],
      target: .diffusion // Target G-bar 0.62
    )

    #expect(rec != nil)
    #expect(rec?.isTwoPointExact == true)
    let mins = rec?.recommendedMinutes ?? 0.0
    #expect(mins > 10.5 && mins < 11.5)
  }

  @Test("ISO 6:1993 Table 1 speed lookup rounds to official 1/3-stop increments")
  func iso6Table1SpeedLookup() {
    // log10(0.80 / 100) = -2.0969 -> ISO 100/21°
    let iso100 = ISO6SpeedTable.lookup(log10Hm: log10(0.80 / 100.0))
    #expect(iso100.arithmetic == 100)
    #expect(iso100.logarithmic == 21)

    // log10(0.80 / 125) = -2.1938 -> ISO 125/22°
    let iso125 = ISO6SpeedTable.lookup(log10Hm: log10(0.80 / 125.0))
    #expect(iso125.arithmetic == 125)
    #expect(iso125.logarithmic == 22)

    // log10(0.80 / 400) = -2.6990 -> ISO 400/27°
    let iso400 = ISO6SpeedTable.lookup(log10Hm: log10(0.80 / 400.0))
    #expect(iso400.arithmetic == 400)
    #expect(iso400.logarithmic == 27)
  }

  @Test("ISO 6:1993 Annex A interpolates log10(Hm) at ΔD = 0.80 across development series")
  func iso6AnnexAInterpolation() {
    let underDev = PinnedCurveTest(
      id: UUID(),
      label: "7:30",
      devTimeMinutes: 7.5,
      temperatureC: 20.0,
      testedEI: 125,
      contrastIndex: 0.45,
      ilfordGBar: 0.50,
      isoLogEm: 0.36,
      isoDeltaD: 0.68,
      points: []
    )

    let currentPoint = ISOPointMData(
      pointM: CGPoint(x: 0.24, y: 0.21),
      pointN: CGPoint(x: 1.54, y: 1.13),
      relativeLogEm: 0.24,
      deltaD: 0.92
    )

    let isoResult = TaskSolvers.solveISOSpeed(
      currentISOData: currentPoint,
      testedEI: 125,
      pinnedTests: [underDev]
    )

    #expect(isoResult != nil)
    #expect(isoResult?.isAnnexAInterpolated == true)
    // At ΔD = 0.80 (midpoint between 0.68 and 0.92), relativeLogEm = 0.30 -> exact ISO 125/22°
    #expect(isoResult?.arithmeticSpeed == 125)
    #expect(isoResult?.logarithmicSpeed == 22)
  }
}

