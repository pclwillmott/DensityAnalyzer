// -----------------------------------------------------------------------------
// StepWedgeModels.swift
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
//   24/12/2026  Paul Willmott - StepWedgeModels.swift created
//   27/12/2026  Paul Willmott - Extended ShutterSpeed to 30s with numeric
//                               seconds, added isClamped & 2-space indentation
//   30/12/2026  Paul Willmott - Separated LensApertureValue (physical lens
//                               specs including f/1.2 & f/1.8) from exact
//                               1/2-stop & full-stop ApertureStop ladder
// -----------------------------------------------------------------------------

import Foundation

/// Exact physical f-numbers for defining a lens's true widest and narrowest apertures.
enum LensApertureValue: String, CaseIterable, Identifiable, Codable, Hashable {
  case f0_95, f1_2, f1_4, f1_7, f1_8, f2, f2_4, f2_5, f2_8, f3_3, f3_5, f4
  case f4_5, f4_8, f5_6, f6_3, f6_7, f7_1, f8, f9_5, f11, f13, f16, f19
  case f22, f27, f32, f38, f45, f54, f64

  var id: String { rawValue }

  var fNumber: Double {
    switch self {
    case .f0_95: return 0.95
    case .f1_2:  return 1.2
    case .f1_4:  return 1.414
    case .f1_7:  return 1.682
    case .f1_8:  return 1.8
    case .f2:    return 2.0
    case .f2_4:  return 2.378
    case .f2_5:  return 2.5
    case .f2_8:  return 2.828
    case .f3_3:  return 3.364
    case .f3_5:  return 3.5
    case .f4:    return 4.0
    case .f4_5:  return 4.5
    case .f4_8:  return 4.757
    case .f5_6:  return 5.657
    case .f6_3:  return 6.3
    case .f6_7:  return 6.727
    case .f7_1:  return 7.1
    case .f8:    return 8.0
    case .f9_5:  return 9.514
    case .f11:   return 11.314
    case .f13:   return 13.454
    case .f16:   return 16.0
    case .f19:   return 19.027
    case .f22:   return 22.627
    case .f27:   return 26.909
    case .f32:   return 32.0
    case .f38:   return 38.055
    case .f45:   return 45.255
    case .f54:   return 53.817
    case .f64:   return 64.0
    }
  }

  var label: String {
    switch self {
    case .f0_95: return "f/0.95"
    case .f1_2:  return "f/1.2"
    case .f1_4:  return "f/1.4"
    case .f1_7:  return "f/1.7"
    case .f1_8:  return "f/1.8"
    case .f2:    return "f/2"
    case .f2_4:  return "f/2.4"
    case .f2_5:  return "f/2.5"
    case .f2_8:  return "f/2.8"
    case .f3_3:  return "f/3.3"
    case .f3_5:  return "f/3.5"
    case .f4:    return "f/4"
    case .f4_5:  return "f/4.5"
    case .f4_8:  return "f/4.8"
    case .f5_6:  return "f/5.6"
    case .f6_3:  return "f/6.3"
    case .f6_7:  return "f/6.7"
    case .f7_1:  return "f/7.1"
    case .f8:    return "f/8"
    case .f9_5:  return "f/9.5"
    case .f11:   return "f/11"
    case .f13:   return "f/13"
    case .f16:   return "f/16"
    case .f19:   return "f/19"
    case .f22:   return "f/22"
    case .f27:   return "f/27"
    case .f32:   return "f/32"
    case .f38:   return "f/38"
    case .f45:   return "f/45"
    case .f54:   return "f/54"
    case .f64:   return "f/64"
    }
  }

  static func fromLegacyStop(_ stop: ApertureStop) -> LensApertureValue {
    switch stop {
    case .f1_2: return .f1_2
    case .f1_4: return .f1_4
    case .f1_7: return .f1_7
    case .f2:   return .f2
    case .f2_4: return .f2_4
    case .f2_8: return .f2_8
    case .f3_3: return .f3_3
    case .f4:   return .f4
    case .f4_8: return .f4_8
    case .f5_6: return .f5_6
    case .f6_7: return .f6_7
    case .f8:   return .f8
    case .f9_5: return .f9_5
    case .f11:  return .f11
    case .f13:  return .f13
    case .f16:  return .f16
    case .f19:  return .f19
    case .f22:  return .f22
    case .f27:  return .f27
    case .f32:  return .f32
    case .f38:  return .f38
    case .f45:  return .f45
    case .f54:  return .f54
    case .f64:  return .f64
    }
  }
}
/// Calibrated 1/2-stop and 1-stop exposure ladder used for step-wedge schedules.
enum ApertureStop: Int, CaseIterable, Identifiable, Codable {
  case f1_2 = -1
  case f1_4 = 0, f1_7, f2, f2_4, f2_8, f3_3, f4, f4_8, f5_6, f6_7, f8, f9_5, f11, f13, f16, f19, f22, f27, f32, f38, f45, f54, f64

  var id: Int { rawValue }

  /// Full 1-stop increments: f/1.4, f/2, f/2.8, f/4, f/5.6, f/8, f/11, f/16, f/22, f/32, f/45, f/64
  var isFullStop: Bool { rawValue >= 0 && rawValue % 2 == 0 }

  var fNumber: Double {
    switch self {
    case .f1_2: return 1.189
    case .f1_4: return 1.414
    case .f1_7: return 1.682
    case .f2:   return 2.0
    case .f2_4: return 2.378
    case .f2_8: return 2.828
    case .f3_3: return 3.364
    case .f4:   return 4.0
    case .f4_8: return 4.757
    case .f5_6: return 5.657
    case .f6_7: return 6.727
    case .f8:   return 8.0
    case .f9_5: return 9.514
    case .f11:  return 11.314
    case .f13:  return 13.454
    case .f16:  return 16.0
    case .f19:  return 19.027
    case .f22:  return 22.627
    case .f27:  return 26.909
    case .f32:  return 32.0
    case .f38:  return 38.055
    case .f45:  return 45.255
    case .f54:  return 53.817
    case .f64:  return 64.0
    }
  }

  var label: String {
    switch self {
    case .f1_2: return "f/1.2"
    case .f1_4: return "f/1.4"
    case .f1_7: return "f/1.7"
    case .f2:   return "f/2"
    case .f2_4: return "f/2.4"
    case .f2_8: return "f/2.8"
    case .f3_3: return "f/3.3"
    case .f4:   return "f/4"
    case .f4_8: return "f/4.8"
    case .f5_6: return "f/5.6"
    case .f6_7: return "f/6.7"
    case .f8:   return "f/8"
    case .f9_5: return "f/9.5"
    case .f11:  return "f/11"
    case .f13:  return "f/13"
    case .f16:  return "f/16"
    case .f19:  return "f/19"
    case .f22:  return "f/22"
    case .f27:  return "f/27"
    case .f32:  return "f/32"
    case .f38:  return "f/38"
    case .f45:  return "f/45"
    case .f54:  return "f/54"
    case .f64:  return "f/64"
    }
  }
}

enum ShutterSpeed: Int, CaseIterable, Identifiable, Codable {
  case s30 = 0, s15, s8, s4, s2, s1, s1_2, s1_4, s1_8, s1_15, s1_30, s1_60, s1_125, s1_250, s1_500, s1_1000, s1_2000

  var id: Int { rawValue }

  var seconds: Double {
    switch self {
    case .s30:     return 30.0
    case .s15:     return 15.0
    case .s8:      return 8.0
    case .s4:      return 4.0
    case .s2:      return 2.0
    case .s1:      return 1.0
    case .s1_2:    return 1.0 / 2.0
    case .s1_4:    return 1.0 / 4.0
    case .s1_8:    return 1.0 / 8.0
    case .s1_15:   return 1.0 / 15.0
    case .s1_30:   return 1.0 / 30.0
    case .s1_60:   return 1.0 / 60.0
    case .s1_125:  return 1.0 / 125.0
    case .s1_250:  return 1.0 / 250.0
    case .s1_500:  return 1.0 / 500.0
    case .s1_1000: return 1.0 / 1000.0
    case .s1_2000: return 1.0 / 2000.0
    }
  }

  var label: String {
    switch self {
    case .s30:     return "30s"
    case .s15:     return "15s"
    case .s8:      return "8s"
    case .s4:      return "4s"
    case .s2:      return "2s"
    case .s1:      return "1s"
    case .s1_2:    return "1/2s"
    case .s1_4:    return "1/4s"
    case .s1_8:    return "1/8s"
    case .s1_15:   return "1/15s"
    case .s1_30:   return "1/30s"
    case .s1_60:   return "1/60s"
    case .s1_125:  return "1/125s"
    case .s1_250:  return "1/250s"
    case .s1_500:  return "1/500s"
    case .s1_1000: return "1/1000s"
    case .s1_2000: return "1/2000s"
    }
  }
}
struct LensProfile: Identifiable, Codable, Hashable {
  var id: UUID
  var name: String
  var widestAperture: LensApertureValue
  var narrowestAperture: LensApertureValue
  var supportsHalfStops: Bool

  enum CodingKeys: String, CodingKey {
    case id
    case name
    case widestAperture
    case narrowestAperture
    case supportsHalfStops
  }

  init(
    id: UUID,
    name: String,
    widestAperture: LensApertureValue,
    narrowestAperture: LensApertureValue,
    supportsHalfStops: Bool
  ) {
    self.id = id
    self.name = name
    self.widestAperture = widestAperture
    self.narrowestAperture = narrowestAperture
    self.supportsHalfStops = supportsHalfStops
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    supportsHalfStops = try container.decode(Bool.self, forKey: .supportsHalfStops)

    if let val = try? container.decode(LensApertureValue.self, forKey: .widestAperture) {
      widestAperture = val
    } else if let legacy = try? container.decode(ApertureStop.self, forKey: .widestAperture) {
      widestAperture = LensApertureValue.fromLegacyStop(legacy)
    } else {
      widestAperture = .f2_8
    }

    if let val = try? container.decode(LensApertureValue.self, forKey: .narrowestAperture) {
      narrowestAperture = val
    } else if let legacy = try? container.decode(ApertureStop.self, forKey: .narrowestAperture) {
      narrowestAperture = LensApertureValue.fromLegacyStop(legacy)
    } else {
      narrowestAperture = .f22
    }
  }

  /// Returns exact step-wedge stops physically supported by this lens.
  /// Fractional max apertures (e.g., f/1.2 or f/1.8) are automatically excluded when full-stop steps are required.
  func availableApertures(allowHalfStops: Bool) -> [ApertureStop] {
    let minF = min(widestAperture.fNumber, narrowestAperture.fNumber) - 0.02
    let maxF = max(widestAperture.fNumber, narrowestAperture.fNumber) + 0.02
    let useHalf = supportsHalfStops && allowHalfStops

    let matched = ApertureStop.allCases.filter { stop in
      stop.fNumber >= minF && stop.fNumber <= maxF && (useHalf || stop.isFullStop)
    }
    if !matched.isEmpty {
      return matched
    }
    return ApertureStop.allCases.filter { $0.isFullStop }
  }
}

struct ExposureStep: Identifiable {
  let id = UUID()
  let frame: String
  let ev: Double?
  let zone: String
  let aperture: String
  let shutterSpeed: String
  let note: String
  var isClamped: Bool = false

  var evDisplay: String {
    guard let ev = ev else { return "—" }
    return zone.isEmpty ? String(format: "%+.1f", ev) : String(format: "%+.1f (%@)", ev, zone)
  }
}
