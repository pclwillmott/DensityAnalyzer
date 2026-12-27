// -----------------------------------------------------------------------------
// SampleProjectFixtures.swift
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
//   27/12/2026  Paul Willmott - SampleProjectFixtures.swift created with 2-space
//                               indentation & task-specific debug fixtures
//   27/12/2026  Paul Willmott - Fixed rawInputs keys to 0...10 and added a
//                               dedicated ISO 6:1993 sample fixture (ISO 125/22°)
// -----------------------------------------------------------------------------

import Foundation

#if DEBUG
enum SampleProjectFixtures {
  static func makeSampleProject(for task: CalibrationTask) -> DensityProject {
    switch task {
    case .developNegative:
      return makeDevelopNegativeSample()
    case .kodakContrastIndex:
      return makeKodakCISample()
    case .ilfordAverageGradient:
      return makeIlfordGBarSample()
    case .temperatureConstantK:
      return makeTemperatureKSample()
    case .isoFilmSpeed:
      return makeISOSpeedSample()
    }
  }

  private static func makeDevelopNegativeSample() -> DensityProject {
    let baseDate = Calendar.current.startOfDay(for: Date.now)
    let remembered = UserDefaultsTemplate.load()

    let roll1 = DensityDataset(
      id: UUID(),
      title: "Roll 01 — Somerset Coast",
      isOverlayed: false,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "01",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "11:00",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "",
      rawInputs: [:]
    )

    let roll2 = DensityDataset(
      id: UUID(),
      title: "Roll 02 — Evening Harbor",
      isOverlayed: false,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "02",
        testDate: baseDate,
        filmStock: "Kodak Tri-X 400",
        testedEI: 400,
        developer: "Kodak D-76 (1+1)",
        devTime: "09:45",
        temperatureC: 20.0,
        agitation: .kodakStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "",
      rawInputs: [:]
    )

    return DensityProject(
      id: UUID(),
      name: "Sample Film Development Session",
      calibrationTask: .developNegative,
      enlargerTarget: .diffusion,
      ilfordGBarTarget: .diffusion,
      referenceTempC: 20.0,
      activeDatasetID: roll1.id,
      datasets: [roll1, roll2]
    )
  }

  private static func makeKodakCISample() -> DensityProject {
    let baseDate = Calendar.current.startOfDay(for: Date.now)
    let remembered = UserDefaultsTemplate.load()

    let strip1 = DensityDataset(
      id: UUID(),
      title: "Strip 01 — 08:30 (N-1)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "01",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "08:30",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.10",
      rawInputs: [
        0: "0.11", 1: "0.19", 2: "0.31", 3: "0.45", 4: "0.59",
        5: "0.73", 6: "0.87", 7: "1.01", 8: "1.14", 9: "1.26", 10: "1.37"
      ]
    )

    let strip2 = DensityDataset(
      id: UUID(),
      title: "Strip 02 — 11:00 (Normal)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "02",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "11:00",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.11",
      rawInputs: [
        0: "0.12", 1: "0.22", 2: "0.36", 3: "0.53", 4: "0.71",
        5: "0.89", 6: "1.07", 7: "1.25", 8: "1.42", 9: "1.58", 10: "1.73"
      ]
    )

    let strip3 = DensityDataset(
      id: UUID(),
      title: "Strip 03 — 14:30 (N+1)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "03",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "14:30",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.12",
      rawInputs: [
        0: "0.13", 1: "0.25", 2: "0.43", 3: "0.65", 4: "0.88",
        5: "1.11", 6: "1.34", 7: "1.56", 8: "1.77", 9: "1.96", 10: "2.13"
      ]
    )

    return DensityProject(
      id: UUID(),
      name: "Sample Kodak C.I. Calibration",
      calibrationTask: .kodakContrastIndex,
      enlargerTarget: .diffusion,
      ilfordGBarTarget: .diffusion,
      referenceTempC: 20.0,
      activeDatasetID: strip2.id,
      datasets: [strip1, strip2, strip3]
    )
  }
  private static func makeIlfordGBarSample() -> DensityProject {
    var proj = makeKodakCISample()
    proj.name = "Sample Ilford Ḡ Calibration"
    proj.calibrationTask = .ilfordAverageGradient
    proj.ilfordGBarTarget = .diffusion
    return proj
  }

  private static func makeTemperatureKSample() -> DensityProject {
    let baseDate = Calendar.current.startOfDay(for: Date.now)
    let remembered = UserDefaultsTemplate.load()

    let rawMatchedCurve: [Int: String] = [
      0: "0.12", 1: "0.22", 2: "0.36", 3: "0.53", 4: "0.71",
      5: "0.89", 6: "1.07", 7: "1.25", 8: "1.42", 9: "1.58", 10: "1.73"
    ]

    let t18 = DensityDataset(
      id: UUID(),
      title: "Temp 18.0°C — 13:15",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "01",
        testDate: baseDate,
        filmStock: "Kodak D-76 (1+1) Test",
        testedEI: 125,
        developer: "Kodak D-76 (1+1)",
        devTime: "13:15",
        temperatureC: 18.0,
        agitation: .kodakStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.11",
      rawInputs: rawMatchedCurve
    )

    let t20 = DensityDataset(
      id: UUID(),
      title: "Temp 20.0°C — 11:00",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "02",
        testDate: baseDate,
        filmStock: "Kodak D-76 (1+1) Test",
        testedEI: 125,
        developer: "Kodak D-76 (1+1)",
        devTime: "11:00",
        temperatureC: 20.0,
        agitation: .kodakStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.11",
      rawInputs: rawMatchedCurve
    )

    let t24 = DensityDataset(
      id: UUID(),
      title: "Temp 24.0°C — 07:35",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "03",
        testDate: baseDate,
        filmStock: "Kodak D-76 (1+1) Test",
        testedEI: 125,
        developer: "Kodak D-76 (1+1)",
        devTime: "07:35",
        temperatureC: 24.0,
        agitation: .kodakStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.11",
      rawInputs: rawMatchedCurve
    )

    return DensityProject(
      id: UUID(),
      name: "Sample Temperature Constant (k)",
      calibrationTask: .temperatureConstantK,
      enlargerTarget: .diffusion,
      ilfordGBarTarget: .diffusion,
      referenceTempC: 20.0,
      activeDatasetID: t20.id,
      datasets: [t18, t20, t24]
    )
  }

  private static func makeISOSpeedSample() -> DensityProject {
    let baseDate = Calendar.current.startOfDay(for: Date.now)
    let remembered = UserDefaultsTemplate.load()

    // ISO 6:1993 test strips metered at EI 125 (Zone V = 1.50 log E, point m at 0.90 log E)
    let isoStrip1 = DensityDataset(
      id: UUID(),
      title: "ISO Strip 01 — 08:30 (ΔD 0.68)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "01",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "08:30",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.10",
      rawInputs: [
        0: "0.10", 1: "0.11", 2: "0.14", 3: "0.19", 4: "0.33",
        5: "0.49", 6: "0.65", 7: "0.81", 8: "0.97", 9: "1.12", 10: "1.26"
      ]
    )

    let isoStrip2 = DensityDataset(
      id: UUID(),
      title: "ISO Strip 02 — 11:00 (ΔD 0.80)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "02",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "11:00",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.11",
      rawInputs: [
        0: "0.11", 1: "0.12", 2: "0.15", 3: "0.21", 4: "0.38",
        5: "0.57", 6: "0.76", 7: "0.95", 8: "1.13", 9: "1.30", 10: "1.46"
      ]
    )

    let isoStrip3 = DensityDataset(
      id: UUID(),
      title: "ISO Strip 03 — 14:30 (ΔD 0.94)",
      isOverlayed: true,
      wedgeMode: .elevenStep,
      metadata: RollMetadata(
        rollNumber: "03",
        testDate: baseDate,
        filmStock: "Ilford FP4 Plus 125",
        testedEI: 125,
        developer: "Ilford ID-11 (1+1)",
        devTime: "14:30",
        temperatureC: 20.0,
        agitation: .ilfordStandard
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: "0.12",
      rawInputs: [
        0: "0.12", 1: "0.13", 2: "0.17", 3: "0.23", 4: "0.43",
        5: "0.65", 6: "0.87", 7: "1.09", 8: "1.30", 9: "1.50", 10: "1.68"
      ]
    )

    return DensityProject(
      id: UUID(),
      name: "Sample ISO 6:1993 Film Speed",
      calibrationTask: .isoFilmSpeed,
      enlargerTarget: .diffusion,
      ilfordGBarTarget: .diffusion,
      referenceTempC: 20.0,
      activeDatasetID: isoStrip2.id,
      datasets: [isoStrip1, isoStrip2, isoStrip3]
    )
  }
}
#endif
