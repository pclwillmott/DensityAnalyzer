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
// -----------------------------------------------------------------------------

import Foundation

enum ApertureStop: Int, CaseIterable, Identifiable, Codable {
  case f1_4 = 0, f1_7, f2, f2_4, f2_8, f3_3, f4, f4_8, f5_6, f6_7, f8, f9_5, f11, f13, f16, f19, f22, f27, f32, f38, f45, f54, f64

  var id: Int { rawValue }

  var isFullStop: Bool { rawValue % 2 == 0 }

  var label: String {
    switch self {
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
  var widestAperture: ApertureStop
  var narrowestAperture: ApertureStop
  var supportsHalfStops: Bool

  func availableApertures(allowHalfStops: Bool) -> [ApertureStop] {
    let low = min(widestAperture.rawValue, narrowestAperture.rawValue)
    let high = max(widestAperture.rawValue, narrowestAperture.rawValue)
    let useHalf = supportsHalfStops && allowHalfStops
    return ApertureStop.allCases.filter { stop in
      stop.rawValue >= low && stop.rawValue <= high && (useHalf || stop.isFullStop)
    }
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
