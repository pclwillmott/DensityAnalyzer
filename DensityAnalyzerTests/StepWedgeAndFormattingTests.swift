// -----------------------------------------------------------------------------
// StepWedgeAndFormattingTests.swift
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
//   27/12/2026  Paul Willmott - StepWedgeAndFormattingTests.swift created
//                               using Apple Swift Testing framework
// -----------------------------------------------------------------------------

import Foundation
import Testing
@testable import DensityAnalyzer

@Suite("Step-Wedge Calculator & Formatting Tests")
struct StepWedgeAndFormattingTests {
  @Test("DevTimeFormatter parses mm:ss and rejects empty strings")
  func devTimeParsingAndFormatting() {
    #expect(DevTimeFormatter.parseMinutes(from: "") == nil)
    #expect(DevTimeFormatter.parseMinutes(from: "   ") == nil)
    #expect(DevTimeFormatter.parseMinutes(from: "11:30") == 11.5)
    #expect(DevTimeFormatter.formatMMSS(minutes: 10.98, roundToFiveSeconds: true) == "11:00")
  }

  @Test("11-step wedge generates blank row plus 11 exposure steps centered on Zone V")
  func elevenStepWedgeGeneration() {
    let settings = CameraExposureSettings.default // f/8, 1/30s, 2 blank frames
    let steps = StepWedgeCalculator.generate(wedgeMode: .elevenStep, settings: settings)

    #expect(steps.count == 12)
    #expect(steps.first?.ev == nil)
    #expect(steps.first?.frame == "1–2")

    let zoneV = steps.first { $0.ev == 0.0 }
    #expect(zoneV?.aperture == "f/8")
    #expect(zoneV?.shutterSpeed == "1/30s")
    #expect(zoneV?.zone == "Zone V")
  }

  @Test("StepWedgeCalculator flags steps clamped by narrow shutter limits")
  func clampedStepDetection() {
    var settings = CameraExposureSettings.default
    settings.slowestShutter = .s1_15
    settings.fastestShutter = .s1_60

    let steps = StepWedgeCalculator.generate(wedgeMode: .elevenStep, settings: settings)
    let extremeShadow = steps.first { $0.ev == -5.0 }
    let extremeHighlight = steps.first { $0.ev == 5.0 }

    #expect(extremeShadow?.isClamped == true)
    #expect(extremeHighlight?.isClamped == true)
  }
}

