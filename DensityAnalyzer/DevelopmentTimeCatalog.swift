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
//   28/12/2026  Paul Willmott - Added Fujifilm Acros II, Fomapan 100/200/400,
//                               ADOX CHS 100 II/HR-50, Rollei RPX/Retro/
//                               Superpan, and Bergger Pancro 400 baselines
//   30/12/2026  Paul Willmott - Added numberOfFilms & stockVolumeML datasheet
//                               depletion adjustments (Kodak J-78 D-76 1+1 +10%,
//                               Ilford ID-11 150 mL, XTOL 100 mL, HC-110/Rodinal)
// -----------------------------------------------------------------------------

import Foundation

enum DevTimeSource: String {
  case ilfordDatasheet = "Ilford Datasheet"
  case kodakDatasheet = "Kodak Datasheet"
  case manufacturerDatasheet = "Manufacturer Datasheet"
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

  static func dilutionParts(for developer: String) -> (stockPart: Double, waterPart: Double)? {
    let lower = developer.lowercased()
    if lower.contains("stock") || lower.contains("diafine") {
      return (1.0, 0.0)
    }
    if let range = lower.range(of: #"\b(\d+)\+(\d+)\b"#, options: .regularExpression) {
      let token = String(lower[range])
      let parts = token.split(separator: "+")
      if parts.count == 2, let a = Double(parts[0]), let b = Double(parts[1]), a > 0 {
        return (a, b)
      }
    }
    if lower.contains("dilution a") { return (1.0, 15.0) }
    if lower.contains("dilution b") { return (1.0, 31.0) }
    if lower.contains("dilution e") { return (1.0, 47.0) }
    if lower.contains("dilution h") { return (1.0, 63.0) }
    return nil
  }

  static func workingSolutionVolumeML(developer: String, stockVolumeML: Double) -> Double? {
    guard stockVolumeML > 0, let parts = dilutionParts(for: developer) else { return nil }
    return stockVolumeML * ((parts.stockPart + parts.waterPart) / parts.stockPart)
  }

  static func recommend(
    filmStock: String,
    developer: String,
    temperatureC: Double,
    testedEI: Int,
    numberOfFilms: Int = 1,
    stockVolumeML: Double? = nil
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
    var scaledMinutes = eiAdjustedMinutes * exp(-k * (temperatureC - 20.0))

    var notes: [String] = []
    var hasWarning = false

    // Apply stock developer volume / film capacity adjustments per manufacturer datasheets
    if let stockML = stockVolumeML, stockML > 0 {
      let films = max(1, numberOfFilms)
      let stockPerFilm = stockML / Double(films)
      let volumeEval = evaluateStockCapacity(
        devKey: devKey,
        stockPerFilmML: stockPerFilm,
        films: films
      )
      scaledMinutes *= volumeEval.timeMultiplier
      if let volNote = volumeEval.note {
        notes.append(volNote)
      }
      if volumeEval.isWarning {
        hasWarning = true
      }
    }

    let formatted = DevTimeFormatter.formatMMSS(minutes: scaledMinutes, roundToFiveSeconds: true)
    let base20Formatted = DevTimeFormatter.formatMMSS(minutes: eiAdjustedMinutes, roundToFiveSeconds: true)

    let tempStr = temperatureC.truncatingRemainder(dividingBy: 1) == 0
      ? String(format: "%.0f°C", temperatureC)
      : String(format: "%.1f°C", temperatureC)

    let provenanceTag = abs(temperatureC - 20.0) < 0.05
      ? "\(entry.source.rawValue) @ 20°C"
      : "\(entry.source.rawValue) • \(base20Formatted) @ 20°C (k=\(String(format: "%.4f", k)))"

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
  private static func evaluateStockCapacity(
    devKey: String,
    stockPerFilmML: Double,
    films: Int
  ) -> (timeMultiplier: Double, note: String?, isWarning: Bool) {
    let perFilmStr = String(format: "%.0f mL", stockPerFilmML)

    switch devKey {
    case "d76_1_1", "d76_1_3":
      if stockPerFilmML < 115.0 {
        return (
          1.10,
          "Low stock capacity (\(perFilmStr)/film): Kodak J-78 specifies 237 mL stock/roll (118 mL min with +10% time); increase tank volume.",
          true
        )
      } else if stockPerFilmML < 237.0 {
        return (
          1.10,
          "Kodak J-78 rule: +10% time applied because stock per roll (\(perFilmStr)) is below 237 mL (8 oz).",
          false
        )
      }
      return (1.0, nil, false)

    case "d76_stock":
      if stockPerFilmML < 237.0 {
        return (
          1.0,
          "Low stock volume (\(perFilmStr)/film): Kodak J-78 recommends at least 237 mL (8 oz) stock per 80 sq. in. roll.",
          true
        )
      }
      return (1.0, nil, false)

    case "id11_1_1", "id11_1_3":
      if stockPerFilmML < 120.0 {
        return (
          1.10,
          "Low stock capacity (\(perFilmStr)/film): Ilford requires at least 150 mL stock per roll; +10% applied, but larger tank volume is recommended.",
          true
        )
      } else if stockPerFilmML < 150.0 {
        return (
          1.10,
          "Ilford ID-11 capacity note: stock per roll (\(perFilmStr)) is slightly below Ilford's 150 mL minimum (+10% time applied).",
          true
        )
      }
      return (1.0, nil, false)

    case "id11_stock", "microphen_stock", "microphen_1_1", "perceptol_stock", "perceptol_1_1", "perceptol_1_3":
      if stockPerFilmML < 150.0 {
        return (
          1.0,
          "Low stock volume (\(perFilmStr)/film): Ilford datasheets specify a minimum of 150 mL stock per 135-36 or 120 film.",
          true
        )
      }
      return (1.0, nil, false)

    case "xtol_stock", "xtol_1_1":
      if stockPerFilmML < 100.0 {
        return (
          1.0,
          "Critical capacity warning (\(perFilmStr)/film): Kodak J-109 requires at least 100 mL stock XTOL per roll—do not extend time to compensate.",
          true
        )
      }
      return (1.0, nil, false)

    case "hc110_a", "hc110_b", "hc110_e", "hc110_h":
      if stockPerFilmML < 6.0 {
        return (
          1.0,
          "Low concentrate (\(String(format: "%.1f mL", stockPerFilmML))/film): Kodak J-24 recommends at least 6 mL HC-110 concentrate per roll.",
          true
        )
      }
      return (1.0, nil, false)

    case "rodinal_1_25", "rodinal_1_50", "rodinal_1_100":
      if stockPerFilmML < 5.0 {
        return (
          1.0,
          "Low concentrate (\(String(format: "%.1f mL", stockPerFilmML))/film): Agfa/Adox recommends at least 5 mL Rodinal concentrate per roll.",
          true
        )
      }
      return (1.0, nil, false)

    case "ddx_1_4":
      if stockPerFilmML < 60.0 {
        return (
          1.0,
          "Low concentrate (\(perFilmStr)/film): Ilford DD-X datasheet specifies at least 60 mL concentrate (300 mL working 1+4) per roll.",
          true
        )
      }
      return (1.0, nil, false)

    default:
      if stockPerFilmML < 150.0 && films > 1 {
        return (
          1.0,
          "Stock per roll is \(perFilmStr) across \(films) films; verify minimum stock capacity in datasheet.",
          true
        )
      }
      return (1.0, nil, false)
    }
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
    case "panf50", "adox_hr50": return 50
    case "ortho80", "rollei_retro80s": return 80
    case "delta100", "kentmere100", "tmax100", "ektapan100", "acros2", "foma100", "adox_chs100", "rollei_rpx100": return 100
    case "fp4": return 125
    case "sfx200", "kentmere200", "foma200", "rollei_superpan200": return 200
    case "doublex": return 250
    case "trix320": return 320
    case "delta400", "hp5", "kentmere400", "trix400", "tmax400", "foma400", "rollei_rpx400", "rollei_retro400s", "bergger_pancro400": return 400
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
    if lower.contains("acros") { return "acros2" }
    if lower.contains("fomapan 100") || lower.contains("foma 100") { return "foma100" }
    if lower.contains("fomapan 200") || lower.contains("foma 200") { return "foma200" }
    if lower.contains("fomapan 400") || lower.contains("foma 400") { return "foma400" }
    if lower.contains("chs 100") { return "adox_chs100" }
    if lower.contains("hr-50") || lower.contains("hr50") { return "adox_hr50" }
    if lower.contains("rpx 100") { return "rollei_rpx100" }
    if lower.contains("rpx 400") { return "rollei_rpx400" }
    if lower.contains("retro 80") { return "rollei_retro80s" }
    if lower.contains("retro 400") { return "rollei_retro400s" }
    if lower.contains("superpan") { return "rollei_superpan200" }
    if lower.contains("bergger") || lower.contains("pancro") { return "bergger_pancro400" }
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
    if (lower.contains("rodinal") || lower.contains("adonal")) && lower.contains("1+25") { return "rodinal_1_25" }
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
    let kodakFamilyKeys = [
      "tmax100", "ektapan100", "doublex", "trix320", "trix400", "tmax400", "tmaxp3200"
    ]
    if kodakFamilyKeys.contains(filmKey) {
      return lookupKodakFamily(filmKey: filmKey, devKey: devKey)
    }
    return lookupIndependentFamily(filmKey: filmKey, devKey: devKey)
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
    switch (filmKey, devKey) {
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

    case ("trix320", "d76_stock"), ("trix320", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 7.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "d76_1_1"), ("trix320", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 9.75, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 5.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("trix320", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 7.75, source: .kodakDatasheet, contradictionNote: nil)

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

    case ("tmaxp3200", "tmax_dev"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmaxp3200", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 11.50, source: .kodakDatasheet, contradictionNote: nil)
    case ("tmaxp3200", "d76_stock"), ("tmaxp3200", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 12.50, source: .kodakDatasheet, contradictionNote: nil)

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
      return lookupGenericMultiplierFallback(filmKey: filmKey, devKey: devKey)
    }
  }
  private static func lookupIndependentFamily(filmKey: String, devKey: String) -> BaselineEntry? {
    switch (filmKey, devKey) {
    // Fujifilm Neopan 100 Acros II (Fujifilm Datasheet)
    case ("acros2", "d76_stock"):
      return BaselineEntry(baseMinutes20C: 7.25, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("acros2", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 6.75, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("acros2", "d76_1_1"), ("acros2", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 10.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("acros2", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 6.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("acros2", "xtol_1_1"):
      return BaselineEntry(baseMinutes20C: 9.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("acros2", "hc110_b"):
      return BaselineEntry(baseMinutes20C: 5.50, source: .communityConsensus, contradictionNote: nil)
    case ("acros2", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 13.50, source: .communityConsensus, contradictionNote: nil)

    // Fomapan 100 Classic (Foma Bohemia Datasheet)
    case ("foma100", "d76_stock"), ("foma100", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 6.50,
        source: .manufacturerDatasheet,
        contradictionNote: "Fomapan 100 often yields true EI ~64–80 in D-76/ID-11; rate at EI 80 for fuller shadow detail."
      )
    case ("foma100", "d76_1_1"), ("foma100", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 10.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma100", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 6.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma100", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 9.00, source: .manufacturerDatasheet, contradictionNote: nil)

    // Fomapan 200 Creative (Foma Bohemia Datasheet)
    case ("foma200", "d76_stock"), ("foma200", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 5.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma200", "d76_1_1"), ("foma200", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 8.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma200", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 6.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma200", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 9.00, source: .manufacturerDatasheet, contradictionNote: nil)

    // Fomapan 400 Action (Foma Bohemia Datasheet)
    case ("foma400", "d76_stock"), ("foma400", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 7.50,
        source: .manufacturerDatasheet,
        contradictionNote: "Fomapan 400 achieves true EI ~250–320 in standard developers (EI 400 in Microphen/XTOL)."
      )
    case ("foma400", "d76_1_1"), ("foma400", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 11.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma400", "microphen_stock"):
      return BaselineEntry(baseMinutes20C: 8.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("foma400", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .manufacturerDatasheet, contradictionNote: nil)

    // ADOX CHS 100 II & HR-50 (ADOX Technical Data Sheets)
    case ("adox_chs100", "d76_stock"):
      return BaselineEntry(baseMinutes20C: 6.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("adox_chs100", "d76_1_1"):
      return BaselineEntry(baseMinutes20C: 9.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("adox_chs100", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 7.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("adox_chs100", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .manufacturerDatasheet, contradictionNote: nil)

    case ("adox_hr50", "d76_stock"), ("adox_hr50", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 7.00,
        source: .communityConsensus,
        contradictionNote: "ADOX HR-50 is a high-contrast superpanchromatic emulsion; low-contrast developers (XTOL 1+1 / Adox HR-DEV) tame highlights."
      )
    case ("adox_hr50", "xtol_1_1"):
      return BaselineEntry(baseMinutes20C: 10.50, source: .communityConsensus, contradictionNote: nil)

    // Rollei RPX 100, RPX 400, Retro 80S, Retro 400S, Superpan 200
    case ("rollei_rpx100", "d76_stock"), ("rollei_rpx100", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 8.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_rpx100", "d76_1_1"), ("rollei_rpx100", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_rpx100", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 14.00, source: .manufacturerDatasheet, contradictionNote: nil)

    case ("rollei_rpx400", "d76_stock"), ("rollei_rpx400", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 8.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_rpx400", "d76_1_1"), ("rollei_rpx400", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 14.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_rpx400", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 9.00, source: .manufacturerDatasheet, contradictionNote: nil)

    case ("rollei_retro80s", "d76_stock"), ("rollei_retro80s", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 9.00,
        source: .communityConsensus,
        contradictionNote: "Rollei Retro 80S has extended red sensitivity and steep contrast; rate at EI 50–64 for pictorial shadow detail."
      )
    case ("rollei_retro80s", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 12.00, source: .manufacturerDatasheet, contradictionNote: nil)

    case ("rollei_retro400s", "d76_stock"), ("rollei_retro400s", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 12.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_retro400s", "d76_1_1"), ("rollei_retro400s", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 16.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_retro400s", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 11.00, source: .manufacturerDatasheet, contradictionNote: nil)

    case ("rollei_superpan200", "d76_stock"), ("rollei_superpan200", "id11_stock"):
      return BaselineEntry(baseMinutes20C: 10.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_superpan200", "d76_1_1"), ("rollei_superpan200", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 14.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("rollei_superpan200", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 13.00, source: .manufacturerDatasheet, contradictionNote: nil)

    // Bergger Pancro 400 (Bergger Technical Data Sheet)
    case ("bergger_pancro400", "d76_stock"), ("bergger_pancro400", "id11_stock"):
      return BaselineEntry(
        baseMinutes20C: 9.00,
        source: .manufacturerDatasheet,
        contradictionNote: "Bergger Pancro 400 dual-emulsion requires thorough fixing and washing; datasheet lists 9:00 in D-76 Stock, 17:00 in 1+1."
      )
    case ("bergger_pancro400", "d76_1_1"), ("bergger_pancro400", "id11_1_1"):
      return BaselineEntry(baseMinutes20C: 17.00, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("bergger_pancro400", "xtol_stock"):
      return BaselineEntry(baseMinutes20C: 10.50, source: .manufacturerDatasheet, contradictionNote: nil)
    case ("bergger_pancro400", "rodinal_1_50"):
      return BaselineEntry(baseMinutes20C: 16.00, source: .manufacturerDatasheet, contradictionNote: nil)

    default:
      return lookupGenericMultiplierFallback(filmKey: filmKey, devKey: devKey)
    }
  }
  private static func lookupGenericMultiplierFallback(filmKey: String, devKey: String) -> BaselineEntry? {
    let baseStock: Double
    switch filmKey {
    case "tmax100":           baseStock = 9.00
    case "ektapan100":        baseStock = 10.00
    case "doublex":           baseStock = 7.00
    case "trix320":           baseStock = 7.50
    case "trix400":           baseStock = 6.75
    case "tmax400":           baseStock = 7.75
    case "tmaxp3200":         baseStock = 12.50
    case "acros2":            baseStock = 7.25
    case "foma100":           baseStock = 6.50
    case "foma200":           baseStock = 5.50
    case "foma400":           baseStock = 7.50
    case "adox_chs100":       baseStock = 6.50
    case "adox_hr50":         baseStock = 7.00
    case "rollei_rpx100":     baseStock = 8.50
    case "rollei_rpx400":     baseStock = 8.00
    case "rollei_retro80s":   baseStock = 9.00
    case "rollei_retro400s":  baseStock = 12.00
    case "rollei_superpan200": baseStock = 10.00
    case "bergger_pancro400": baseStock = 9.00
    default:                  return nil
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
