// -----------------------------------------------------------------------------
// DevelopmentTimeCatalog.swift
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
//   27/12/2026  Paul Willmott - DevelopmentTimeCatalog.swift created with 20°C
//                               datasheet baselines, Arrhenius k scaling, and
//                               datasheet contradiction diagnostics
// -----------------------------------------------------------------------------

import Foundation

enum DevTimeSource: String {
  case ilfordDatasheet = "Ilford Datasheet"
  case kodakDatasheet = "Kodak Datasheet"
  case communityConsensus = "Community Consensus"
}

struct RecommendedDevTimeResult {
  let formattedTime: String
  let provenanceTag: String
  let advisoryNote: String?
  let hasWarning: Bool
}

enum DevelopmentTimeCatalog {
  private struct BaselineEntry {
    let baseMinutes20C: Double
    let source: DevTimeSource
    let contradictionNote: String?
  }

  static func recommend(
    filmStock: String,
    developer: String,
    temperatureC: Double,
    testedEI: Int
  ) -> RecommendedDevTimeResult {
    let filmKey = canonicalFilmKey(for: filmStock)
    let devKey = canonicalDeveloperKey(for: developer)

    // Diafine is a temperature-insensitive two-bath developer (3:00 Bath A + 3:00 Bath B)
    if devKey == "diafine" {
      return RecommendedDevTimeResult(
        formattedTime: "3:00 + 3:00",
        provenanceTag: "Two-Bath (18°C–29°C)",
        advisoryNote: "Diafine uses 3 min Bath A + 3 min Bath B across 18°C–29°C; film speed increases ~1–1.5 stops.",
        hasWarning: false
      )
    }

    guard let entry = lookupBaseline(filmKey: filmKey, devKey: devKey) else {
      return RecommendedDevTimeResult(
        formattedTime: "—",
        provenanceTag: "No datasheet match",
        advisoryNote: "Custom film/developer pair — run a 2-strip C.I. or Ḡ calibration series.",
        hasWarning: false
      )
    }

    // Apply EI push/pull multiplier relative to nominal box/datasheet EI
    let (eiAdjustedMinutes, eiNote) = adjustForEI(
      baseMinutes: entry.baseMinutes20C,
      filmKey: filmKey,
      testedEI: testedEI
    )

    // Apply developer-specific Arrhenius temperature compensation from 20.0°C
    let k = thermalConstantK(for: devKey)
    let scaledMinutes = eiAdjustedMinutes * exp(-k * (temperatureC - 20.0))
    let formatted = DevTimeFormatter.formatMMSS(minutes: scaledMinutes, roundToFiveSeconds: true)
    let base20Formatted = DevTimeFormatter.formatMMSS(minutes: eiAdjustedMinutes, roundToFiveSeconds: true)

    let tempStr = temperatureC.truncatingRemainder(dividingBy: 1) == 0
      ? String(format: "%.0f°C", temperatureC)
      : String(format: "%.1f°C", temperatureC)

    let provenanceTag = abs(temperatureC - 20.0) < 0.05
      ? "\(entry.source.rawValue) @ 20°C"
      : "\(entry.source.rawValue) • \(base20Formatted) @ 20°C (k=\(String(format: "%.4f", k)))"

    var notes: [String] = []
    var hasWarning = false

    if let contradiction = entry.contradictionNote {
      notes.append(contradiction)
      hasWarning = true
    }

    if let eiNote {
      notes.append(eiNote)
    }

    if scaledMinutes < 5.0 {
      notes.append("Short tank time (< 5:00 at \(tempStr)) risks uneven development; consider higher dilution.")
      hasWarning = true
    }

    if temperatureC <= 15.0 {
      notes.append("Below 15°C hydroquinone becomes nearly inactive, altering contrast regardless of added time.")
      hasWarning = true
    } else if temperatureC < 18.0 {
      notes.append("Below 18°C MQ developers (D-76/ID-11) drop off sharply; keep baths 18°C–24°C if possible.")
      hasWarning = true
    } else if temperatureC > 24.0 {
      notes.append("Above 24°C accelerated hydroquinone activity requires tight timing; watch for emulsion swelling.")
      hasWarning = true
    }

    return RecommendedDevTimeResult(
      formattedTime: formatted,
      provenanceTag: provenanceTag,
      advisoryNote: notes.isEmpty ? nil : notes.joined(separator: " "),
      hasWarning: hasWarning
    )
  }

  // Developer-specific Arrhenius decay constants (k in °C⁻¹)
  private static func thermalConstantK(for devKey: String) -> Double {
    switch devKey {
    case "hc110_a", "hc110_b", "hc110_e", "hc110_h":
      return 0.0810 // Kodak HC-110 Curve Fit (Covington)
    case "d76_stock", "id11_stock":
      return 0.0916 // Stock D-76 / ID-11 Q10 = 2.50 (Film Developing Cookbook)
    case "d76_1_1", "d76_1_3", "id11_1_1", "id11_1_3":
      return 0.0940 // Dilute D-76 / ID-11 1+1 Empirical (Lambrecht, Way Beyond Monochrome)
    default:
      return 0.0862 // Ilford / 9% per °C general MQ & phenidone-hydroquinone baseline
    }
  }

  private static func adjustForEI(
    baseMinutes: Double,
    filmKey: String,
    testedEI: Int
  ) -> (minutes: Double, note: String?) {
    // Delta 3200 and T-Max P3200 have true ISO ~800–1000; datasheet EI 3200 is a 2-stop push
    if filmKey == "delta3200" || filmKey == "tmaxp3200" {
      if testedEI <= 1000 {
        return (baseMinutes * 0.76, "True ISO ~800–1000 rating; ~24% shorter than box EI 3200 push time.")
      } else if testedEI <= 1600 {
        return (baseMinutes * 0.88, "EI 1600 (+1 stop push) time; box EI 3200 is a +2 stop push.")
      } else if testedEI >= 3200 {
        return (baseMinutes, "Box EI 3200 reflects a +2 stop push above true ISO 800–1000.")
      }
    }

    let boxISO = nominalBoxISO(for: filmKey)
    guard boxISO > 0, testedEI > 0, testedEI != boxISO else {
      return (baseMinutes, nil)
    }

    let stopsDelta = log2(Double(testedEI) / Double(boxISO))
    if abs(stopsDelta) < 0.25 {
      return (baseMinutes, nil)
    }

    // Standard ~25% time increase per +1 stop push; ~18% reduction per -1 stop pull
    let factor = stopsDelta > 0
      ? pow(1.25, stopsDelta)
      : pow(0.82, abs(stopsDelta))

    let stopDir = stopsDelta > 0
      ? String(format: "+%.1f stop push", stopsDelta)
      : String(format: "%.1f stop pull", stopsDelta)

    return (
      baseMinutes * factor,
      "Adjusted from box ISO \(boxISO) for \(stopDir) (EI \(testedEI))."
    )
  }

  private static func nominalBoxISO(for filmKey: String) -> Int {
    switch filmKey {
    case "panf50": return 50
    case "ortho80": return 80
    case "delta100", "kentmere100", "tmax100", "ektapan100": return 100
    case "fp4": return 125
    case "sfx200", "kentmere200": return 200
    case "doublex": return 250
    case "trix320": return 320
    case "delta400", "hp5", "kentmere400", "trix400", "tmax400": return 400
    case "delta3200", "tmaxp3200": return 3200
    default: return 125
    }
  }

  private static func canonicalFilmKey(for name: String) -> String {
    let lower = name.lowercased()
    if lower.contains("pan f") { return "panf50" }
    if lower.contains("ortho") { return "ortho80" }
    if lower.contains("delta 100") { return "delta100" }
    if lower.contains("fp4") { return "fp4" }
    if lower.contains("sfx") { return "sfx200" }
    if lower.contains("delta 400") { return "delta400" }
    if lower.contains("hp5") { return "hp5" }
    if lower.contains("delta 3200") { return "delta3200" }
    if lower.contains("kentmere") && lower.contains("100") { return "kentmere100" }
    if lower.contains("kentmere") && lower.contains("200") { return "kentmere200" }
    if lower.contains("kentmere") && lower.contains("400") { return "kentmere400" }
    if lower.contains("t-max 100") || lower.contains("tmax 100") { return "tmax100" }
    if lower.contains("ektapan") { return "ektapan100" }
    if lower.contains("double-x") || lower.contains("5222") { return "doublex" }
    if lower.contains("tri-x 320") || lower.contains("trix 320") { return "trix320" }
    if lower.contains("tri-x") || lower.contains("trix") { return "trix400" }
    if lower.contains("p3200") { return "tmaxp3200" }
    if lower.contains("t-max 400") || lower.contains("tmax 400") { return "tmax400" }
    return "unknown"
  }

  private static func canonicalDeveloperKey(for name: String) -> String {
    let lower = name.lowercased()
    if lower.contains("id-11") && lower.contains("1+3") { return "id11_1_3" }
    if lower.contains("id-11") && lower.contains("1+1") { return "id11_1_1" }
    if lower.contains("id-11") { return "id11_stock" }
    if lower.contains("dd-x") { return "ddx_1_4" }
    if lower.contains("lc29") && lower.contains("1+29") { return "lc29_1_29" }
    if lower.contains("lc29") { return "lc29_1_19" }
    if lower.contains("microphen") && lower.contains("1+1") { return "microphen_1_1" }
    if lower.contains("microphen") { return "microphen_stock" }
    if lower.contains("perceptol") && lower.contains("1+3") { return "perceptol_1_3" }
    if lower.contains("perceptol") && lower.contains("1+1") { return "perceptol_1_1" }
    if lower.contains("perceptol") { return "perceptol_stock" }
    if lower.contains("ilfosol") && lower.contains("1+14") { return "ilfosol3_1_14" }
    if lower.contains("ilfosol") { return "ilfosol3_1_9" }
    if lower.contains("d-76") && lower.contains("1+3") { return "d76_1_3" }
    if lower.contains("d-76") && lower.contains("1+1") { return "d76_1_1" }
    if lower.contains("d-76") { return "d76_stock" }
    if lower.contains("xtol") && lower.contains("1+1") { return "xtol_1_1" }
    if lower.contains("xtol") { return "xtol_stock" }
    if lower.contains("hc-110") && lower.contains("dilution a") { return "hc110_a" }
    if lower.contains("hc-110") && lower.contains("dilution e") { return "hc110_e" }
    if lower.contains("hc-110") && lower.contains("dilution h") { return "hc110_h" }
    if lower.contains("hc-110") { return "hc110_b" }
    if lower.contains("t-max dev") || lower.contains("tmax dev") { return "tmax_dev" }
    if lower.contains("microdol") && lower.contains("1+3") { return "microdol_1_3" }
    if lower.contains("microdol") { return "microdol_stock" }
    if (lower.contains("rodinal") || lower.contains("adonal")) && lower.contains("1+100") { return "rodinal_1_100" }
    if (lower.contains("rodinal") || lower.contains("adonal")) && lower.contains("1+50") { return "rodinal_1_50" }
    if (lower.contains("rodinal") || lower.contains("adonal")) { return "rodinal_1_25" }
    if lower.contains("diafine") { return "diafine" }
    if lower.contains("pmk") { return "pmk" }
    return "unknown"
  }

  private static func lookupBaseline(filmKey: String, devKey: String) -> BaselineEntry? {
    let ilfordFamilyKeys = [
      "panf50", "ortho80", "delta100", "fp4", "sfx200",
      "delta400", "hp5", "delta3200", "kentmere100", "kentmere200", "kentmere400"
    ]
    if ilfordFamilyKeys.contains(filmKey) {
      return lookupIlfordFamily(filmKey: filmKey, devKey: devKey)
    }
    return lookupKodakFamily(filmKey: filmKey, devKey: devKey)
  }

  private static func lookupIlfordFamily(filmKey: String, devKey: String) -> BaselineEntry? {
    let baseID11Stock: Double
    switch filmKey {
    case "panf50":      baseID11Stock = 6.5
    case "ortho80":     baseID11Stock = 8.0
    case "delta100":    baseID11Stock = 8.5
    case "fp4":         baseID11Stock = 8.5
    case "sfx200":      baseID11Stock = 10.0
    case "delta400":    baseID11Stock = 9.5
    case "hp5":         baseID11Stock = 7.5
    case "delta3200":   baseID11Stock = 13.5
    case "kentmere100": baseID11Stock = 9.0
    case "kentmere200": baseID11Stock = 8.5
    case "kentmere400": baseID11Stock = 9.5
    default:            return nil
    }

    switch devKey {
    case "id11_stock":
      return BaselineEntry(baseMinutes20C: baseID11Stock, source: .ilfordDatasheet, contradictionNote: nil)
    case "id11_1_1":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.30, source: .ilfordDatasheet, contradictionNote: nil)
    case "id11_1_3":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 2.00, source: .ilfordDatasheet, contradictionNote: nil)
    case "d76_stock":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock,
        source: .ilfordDatasheet,
        contradictionNote: "Ilford treats D-76 Stock as chemically equivalent to ID-11 Stock; Massive Dev Chart entries occasionally differ by ±30s."
      )
    case "d76_1_1":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 1.30,
        source: .ilfordDatasheet,
        contradictionNote: "Matches Ilford ID-11 (1+1) table; community tables occasionally list 10–15% longer times for Kodak agitation."
      )
    case "d76_1_3":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 2.00, source: .communityConsensus, contradictionNote: nil)
    case "ddx_1_4":
      let mult = (filmKey == "delta3200") ? 0.92 : 1.15
      return BaselineEntry(baseMinutes20C: baseID11Stock * mult, source: .ilfordDatasheet, contradictionNote: nil)
    case "lc29_1_19":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 0.90, source: .ilfordDatasheet, contradictionNote: nil)
    case "lc29_1_29":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.35, source: .ilfordDatasheet, contradictionNote: nil)
    case "microphen_stock":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 0.95, source: .ilfordDatasheet, contradictionNote: nil)
    case "microphen_1_1":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.45, source: .ilfordDatasheet, contradictionNote: nil)
    case "perceptol_stock":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 1.35,
        source: .ilfordDatasheet,
        contradictionNote: "Perceptol Stock reduces effective speed by ~2/3 to 1 stop; rate film lower (e.g., FP4+ at EI 64–80)."
      )
    case "perceptol_1_1":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.65, source: .ilfordDatasheet, contradictionNote: nil)
    case "perceptol_1_3":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 2.30, source: .ilfordDatasheet, contradictionNote: nil)
    case "ilfosol3_1_9":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 0.78, source: .ilfordDatasheet, contradictionNote: nil)
    case "ilfosol3_1_14":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.25, source: .ilfordDatasheet, contradictionNote: nil)
    case "xtol_stock":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 0.95, source: .ilfordDatasheet, contradictionNote: nil)
    case "xtol_1_1":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.35, source: .communityConsensus, contradictionNote: nil)
    case "hc110_a":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 0.45,
        source: .communityConsensus,
        contradictionNote: "Omitted from official Ilford sheets; Dilution A is very rapid—Dilution B or H is preferred for consistent tray/tank times."
      )
    case "hc110_b":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 0.85,
        source: .communityConsensus,
        contradictionNote: "Omitted from official Ilford sheets; derived from Film Developing Cookbook / Massive Dev Chart consensus."
      )
    case "hc110_e":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.25, source: .communityConsensus, contradictionNote: nil)
    case "hc110_h":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.70, source: .communityConsensus, contradictionNote: nil)
    case "tmax_dev":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 0.85, source: .communityConsensus, contradictionNote: nil)
    case "microdol_stock":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 1.30, source: .communityConsensus, contradictionNote: nil)
    case "microdol_1_3":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 2.10, source: .communityConsensus, contradictionNote: nil)
    case "rodinal_1_25":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 1.05,
        source: .communityConsensus,
        contradictionNote: "Omitted from Ilford sheets; Rodinal yields higher acutance and slightly lower shadow speed (~1/3 stop)."
      )
    case "rodinal_1_50":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 1.75,
        source: .communityConsensus,
        contradictionNote: "Omitted from Ilford sheets; community sources vary between 13:00–16:00 depending on agitation interval."
      )
    case "rodinal_1_100":
      return BaselineEntry(baseMinutes20C: baseID11Stock * 2.60, source: .communityConsensus, contradictionNote: nil)
    case "pmk":
      return BaselineEntry(
        baseMinutes20C: baseID11Stock * 1.40,
        source: .communityConsensus,
        contradictionNote: "Hutchings PMK Pyro formula; requires agitation every 15s and UV/blue-channel density evaluation."
      )
    default:
      return nil
    }
  }

  private static func lookupKodakFamily(filmKey: String, devKey: String) -> BaselineEntry? {
    // Specific published Kodak Datasheet values (F-4016, F-4017, F-10, H-1-5222)
    switch (filmKey, devKey) {
    // Kodak Tri-X 400 (F-4017 post-2002 coating vs legacy/Ilford contradiction)
    case ("trix400", "d76_stock"):
      return BaselineEntry(
        baseMinutes20C: 6.75,
        source: .kodakDatasheet,
        contradictionNote: "Contradiction: Post-2002 Kodak F-4017 lists 6:45, whereas pre-2002 Kodak & Ilford ID-11 charts list 7:30."
      )
    case ("trix400", "d76_1_1"), ("trix400", "id11_1_1"):
      return BaselineEntry(
        baseMinutes20C: 9.75,
        source: .kodakDatasheet,
        contradictionNote: "Contradiction: Current Kodak F-4017 lists 9:45, while legacy Tri-X / Ilford ID-11 (1+1) charts list 11:00–13:00."
      )
    case ("trix400", "hc110_b"):
      return BaselineEntry(
        baseMinutes20C: 3.75,
        source: .kodakDatasheet,
        contradictionNote: "Contradiction: Kodak F-4017 lists 3:45 (very short for hand tanks); Kodak & community guides recommend Dilution H (7:30)."
      )
    case ("trix400", "hc110_h"):
      return BaselineEntry(baseMinutes20C: 7.50, source: .communityConsensus, contradictionNote: nil)
    case ("trix400", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 7.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix400", "xtol_1_1"):
      return BaselineEntry(baseMinutes20C: 9.25, source: .kodakDatasheet, contradictionNote: nil)

    // Kodak Tri-X 320 (F-4017 sheet/medium format)
    case ("trix320", "d76_stock"), ("trix320", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 7.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "d76_1_1"), ("trix320", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 9.75, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 5.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 7.75, source: .kodakDatasheet, contradictionNote: nil)

    // Kodak T-Max 100 (F-4016)
    case ("tmax100", "d76_stock"), ("tmax100", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 9.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax100", "d76_1_1"), ("tmax100", "id11_1_1"):
      return BaselineEntry(
        baseMinutes20C: 12.00,
        source: .kodakDatasheet,
        contradictionNote: "Contradiction: Kodak F-4016 lists 12:00 at 20°C, whereas Ilford's cross-reference chart lists 10:30 in ID-11 (1+1)."
      )
    case ("tmax100", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 7.75, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax100", "xtol_1_1"):
      return BaselineEntry(baseMinutes20C: 9.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax100", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 7.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax100", "tmax_dev"):
      return BaselineEntry(baseMinutes20C: 6.50, source: .kodakDatasheet, contradictionNote: nil)

    // Kodak T-Max 400 (F-4016 — 2007+ reformulation vs legacy)
    case ("tmax400", "d76_stock"), ("tmax400", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 7.75, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax400", "d76_1_1"), ("tmax400", "id11_1_1"):
      return BaselineEntry(
        baseMinutes20C: 10.25,
        source: .kodakDatasheet,
        contradictionNote: "Contradiction: Current Kodak F-4016 lists 10:15, while pre-2007 TMY charts list 12:30."
      )
    case ("tmax400", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 7.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax400", "xtol_1_1"):
      return BaselineEntry(baseMinutes20C: 9.25, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax400", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 6.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmax400", "tmax_dev"):
      return BaselineEntry(baseMinutes20C: 6.00, source: .kodakDatasheet, contradictionNote: nil)

    // Kodak T-Max P3200 (F-4001)
    case ("tmaxp3200", "tmax_dev"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmaxp3200", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 11.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmaxp3200", "d76_stock"), ("tmaxp3200", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 12.50, source: .kodakDatasheet, contradictionNote: nil)

    // Kodak Ektapan 100 (F-10) & Eastman Double-X 5222 (H-1-5222)
    case ("ektapan100", "d76_stock"), ("ektapan100", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 10.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("ektapan100", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 6.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("doublex", "d76_stock"), ("doublex", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 7.00,
        source: .communityConsensus,
        contradictionNote: "Kodak H-1-5222 specifies cine D-96 (7:00 @ 20°C); D-76 Stock (7:00) is the standard still-tank equivalent."
      )
    case ("doublex", "d76_1_1"), ("doublex", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 10.25, source: .communityConsensus, contradictionNote: nil)

    default:
      return lookupKodakFallback(filmKey: filmKey, devKey: devKey)
    }
  }

  private static func lookupKodakFallback(filmKey: String, devKey: String) -> BaselineEntry? {
    let baseStock: Double
    switch filmKey {
    case "tmax100":    baseStock = 9.00
    case "ektapan100": baseStock = 10.00
    case "doublex":    baseStock = 7.00
    case "trix320":    baseStock = 7.50
    case "trix400":    baseStock = 6.75
    case "tmax400":    baseStock = 7.75
    case "tmaxp3200":  baseStock = 12.50
    default:           return nil
    }

    switch devKey {
    case "id11_stock", "d76_stock":
      return BaselineEntry(baseMinutes20C: baseStock, source: .communityConsensus, contradictionNote: nil)
    case "id11_1_1", "d76_1_1":
      return BaselineEntry(baseMinutes20C: baseStock * 1.35, source: .communityConsensus, contradictionNote: nil)
    case "id11_1_3", "d76_1_3":
      return BaselineEntry(baseMinutes20C: baseStock * 2.00, source: .communityConsensus, contradictionNote: nil)
    case "ddx_1_4":
      return BaselineEntry(baseMinutes20C: baseStock * 1.10, source: .communityConsensus, contradictionNote: nil)
    case "lc29_1_19":
      return BaselineEntry(baseMinutes20C: baseStock * 0.90, source: .communityConsensus, contradictionNote: nil)
    case "lc29_1_29":
      return BaselineEntry(baseMinutes20C: baseStock * 1.35, source: .communityConsensus, contradictionNote: nil)
    case "microphen_stock":
      return BaselineEntry(baseMinutes20C: baseStock * 0.95, source: .communityConsensus, contradictionNote: nil)
    case "microphen_1_1":
      return BaselineEntry(baseMinutes20C: baseStock * 1.40, source: .communityConsensus, contradictionNote: nil)
    case "perceptol_stock":
      return BaselineEntry(baseMinutes20C: baseStock * 1.35, source: .communityConsensus, contradictionNote: nil)
    case "perceptol_1_1":
      return BaselineEntry(baseMinutes20C: baseStock * 1.65, source: .communityConsensus, contradictionNote: nil)
    case "perceptol_1_3":
      return BaselineEntry(baseMinutes20C: baseStock * 2.30, source: .communityConsensus, contradictionNote: nil)
    case "ilfosol3_1_9":
      return BaselineEntry(baseMinutes20C: baseStock * 0.80, source: .communityConsensus, contradictionNote: nil)
    case "ilfosol3_1_14":
      return BaselineEntry(baseMinutes20C: baseStock * 1.25, source: .communityConsensus, contradictionNote: nil)
    case "xtol_stock":
      return BaselineEntry(baseMinutes20C: baseStock * 0.95, source: .communityConsensus, contradictionNote: nil)
    case "xtol_1_1":
      return BaselineEntry(baseMinutes20C: baseStock * 1.30, source: .communityConsensus, contradictionNote: nil)
    case "hc110_a":
      return BaselineEntry(baseMinutes20C: baseStock * 0.45, source: .communityConsensus, contradictionNote: nil)
    case "hc110_b":
      return BaselineEntry(baseMinutes20C: baseStock * 0.80, source: .communityConsensus, contradictionNote: nil)
    case "hc110_e":
      return BaselineEntry(baseMinutes20C: baseStock * 1.20, source: .communityConsensus, contradictionNote: nil)
    case "hc110_h":
      return BaselineEntry(baseMinutes20C: baseStock * 1.60, source: .communityConsensus, contradictionNote: nil)
    case "tmax_dev":
      return BaselineEntry(baseMinutes20C: baseStock * 0.85, source: .communityConsensus, contradictionNote: nil)
    case "microdol_stock":
      return BaselineEntry(baseMinutes20C: baseStock * 1.30, source: .communityConsensus, contradictionNote: nil)
    case "microdol_1_3":
      return BaselineEntry(baseMinutes20C: baseStock * 2.10, source: .communityConsensus, contradictionNote: nil)
    case "rodinal_1_25":
      return BaselineEntry(baseMinutes20C: baseStock * 1.05, source: .communityConsensus, contradictionNote: nil)
    case "rodinal_1_50":
      return BaselineEntry(baseMinutes20C: baseStock * 1.75, source: .communityConsensus, contradictionNote: nil)
    case "rodinal_1_100":
      return BaselineEntry(baseMinutes20C: baseStock * 2.50, source: .communityConsensus, contradictionNote: nil)
    case "pmk":
      return BaselineEntry(baseMinutes20C: baseStock * 1.35, source: .communityConsensus, contradictionNote: nil)
    default:
      return nil
    }
  }
}
