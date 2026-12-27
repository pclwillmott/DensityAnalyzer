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
//   27/12/2026  Paul Willmott - Added .developNegative sample fixture so switch
//                               over CalibrationTask is exhaustive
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
        1: "0.12", 2: "0.18", 3: "0.28", 4: "0.41", 5: "0.55",
        6: "0.70", 7: "0.85", 8: "1.00", 9: "1.14", 10: "1.27", 11: "1.39"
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
        1: "0.14", 2: "0.22", 3: "0.35", 4: "0.52", 5: "0.70",
        6: "0.88", 7: "1.06", 8: "1.24", 9: "1.42", 10: "1.58", 11: "1.73"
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
        1: "0.16", 2: "0.26", 3: "0.43", 4: "0.64", 5: "0.86",
        6: "1.08", 7: "1.30", 8: "1.52", 9: "1.72", 10: "1.90", 11: "2.06"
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
      1: "0.14", 2: "0.22", 3: "0.35", 4: "0.52", 5: "0.70",
      6: "0.88", 7: "1.06", 8: "1.24", 9: "1.42", 10: "1.58", 11: "1.73"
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
    var proj = makeKodakCISample()
    proj.name = "Sample ISO 6:1993 Film Speed"
    proj.calibrationTask = .isoFilmSpeed
    return proj
  }
}
#endif
