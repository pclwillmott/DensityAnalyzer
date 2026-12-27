// -----------------------------------------------------------------------------
// FixerCatalog.swift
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
//   27/12/2026  Paul Willmott - FixerCatalog.swift created with commercial and
//                               Film Developing Cookbook fixer profiles
//   27/12/2026  Paul Willmott - Added typealias FixerCatalog = FixerPreset
// -----------------------------------------------------------------------------

import Foundation

enum FixerChemistryClass: String, Codable, CaseIterable {
  case nonHardeningAcidRapid = "Non-Hardening Acid Rapid (Ammonium)"
  case alkalineNeutralRapid = "Alkaline / Neutral Rapid (Ammonium)"
  case hardeningAcidRapid = "Hardening Acid Rapid (Ammonium + Alum)"
  case nonHardeningSodium = "Non-Hardening Sodium Thiosulfate"
  case alkalineNeutralSodium = "Alkaline / Neutral Sodium Thiosulfate"
  case hardeningAcidSodium = "Hardening Acid Sodium Thiosulfate"

  var isAlkalineOrNeutral: Bool {
    self == .alkalineNeutralRapid || self == .alkalineNeutralSodium
  }

  var containsHardener: Bool {
    self == .hardeningAcidRapid || self == .hardeningAcidSodium
  }

  var isAcidic: Bool {
    self == .nonHardeningAcidRapid || self == .hardeningAcidRapid ||
    self == .nonHardeningSodium || self == .hardeningAcidSodium
  }
}

enum FixerCatalogGroup: String, Codable, CaseIterable {
  case commercialRapid = "Commercial Rapid Fixers"
  case commercialSodium = "Commercial Sodium Thiosulfate"
  case cookbookHomebrew = "Homebrew — The Film Developing Cookbook"
}

struct FixerPreset: Identifiable, Hashable, Codable {
  let id: String
  let name: String
  let group: FixerCatalogGroup
  let chemistryClass: FixerChemistryClass
  let cubicSingleBathSeconds: Int
  let cubicTwoBathSecondsPerBath: Int
  let tabularSingleBathSeconds: Int
  let tabularTwoBathSecondsPerBath: Int
  let notes: String

  func singleBathSeconds(for grain: EmulsionGrainType) -> Int {
    grain == .tabularGrain ? tabularSingleBathSeconds : cubicSingleBathSeconds
  }

  func twoBathSecondsPerBath(for grain: EmulsionGrainType) -> Int {
    grain == .tabularGrain ? tabularTwoBathSecondsPerBath : cubicTwoBathSecondsPerBath
  }

  static let catalog: [FixerPreset] = [
    // Commercial Rapid Fixers (Ammonium Thiosulfate)
    FixerPreset(
      id: "ilford_rapid",
      name: "Ilford Rapid Fixer (1+4)",
      group: .commercialRapid,
      chemistryClass: .nonHardeningAcidRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Non-hardening ammonium thiosulfate; compatible with Hypo Clearing Agent."
    ),
    FixerPreset(
      id: "ilford_hypam",
      name: "Ilford Hypam (1+4)",
      group: .commercialRapid,
      chemistryClass: .nonHardeningAcidRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Non-hardening rapid fixer; optional Hypam Hardener omitted for standard film."
    ),
    FixerPreset(
      id: "kodak_rapid_no_hardener",
      name: "Kodak Rapid Fixer (1+3, No Hardener)",
      group: .commercialRapid,
      chemistryClass: .nonHardeningAcidRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 300,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Omit Solution B hardener for faster washing and full HCA compatibility."
    ),
    FixerPreset(
      id: "kodak_rapid_hardener",
      name: "Kodak Rapid Fixer (1+3 + Hardener)",
      group: .commercialRapid,
      chemistryClass: .hardeningAcidRapid,
      cubicSingleBathSeconds: 240,
      cubicTwoBathSecondsPerBath: 120,
      tabularSingleBathSeconds: 330,
      tabularTwoBathSecondsPerBath: 180,
      notes: "Alum hardener slows washing (~2× wash time or Hypo Clear recommended)."
    ),
    FixerPreset(
      id: "kodak_tmax_fixer",
      name: "Kodak T-Max Fixer (1+4)",
      group: .commercialRapid,
      chemistryClass: .hardeningAcidRapid,
      cubicSingleBathSeconds: 210,
      cubicTwoBathSecondsPerBath: 120,
      tabularSingleBathSeconds: 300,
      tabularTwoBathSecondsPerBath: 150,
      notes: "High-iodide capacity rapid fixer with hardener; extend wash or use HCA."
    ),
    FixerPreset(
      id: "tf4_alkaline_rapid",
      name: "Photographer's Formulary TF-4 (1+3)",
      group: .commercialRapid,
      chemistryClass: .alkalineNeutralRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Alkaline rapid fixer (pH ~8.0). Preserves Pyro stain; use water rinse stop; no HCA needed."
    ),
    FixerPreset(
      id: "tf5_neutral_rapid",
      name: "Photographer's Formulary TF-5 (1+3)",
      group: .commercialRapid,
      chemistryClass: .alkalineNeutralRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Low-odor neutral rapid fixer (pH ~7.0). Preserves Pyro stain; washes rapidly without HCA."
    ),
    FixerPreset(
      id: "adox_adofix_plus",
      name: "Adox Adofix Plus (1+4)",
      group: .commercialRapid,
      chemistryClass: .nonHardeningAcidRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "Non-hardening ammonium thiosulfate rapid fixer."
    ),
    // Commercial Sodium Thiosulfate ("Plain / Standard") Fixers
    FixerPreset(
      id: "kodak_fixer_f5",
      name: "Kodak Fixer Powder (F-5)",
      group: .commercialSodium,
      chemistryClass: .hardeningAcidSodium,
      cubicSingleBathSeconds: 420,
      cubicTwoBathSecondsPerBath: 210,
      tabularSingleBathSeconds: 600,
      tabularTwoBathSecondsPerBath: 300,
      notes: "Hardening sodium thiosulfate powder fixer; requires ~2× wash time or Hypo Clear."
    ),
    FixerPreset(
      id: "ilford_ilfofix_2",
      name: "Ilford Ilfofix II (1+4)",
      group: .commercialSodium,
      chemistryClass: .nonHardeningSodium,
      cubicSingleBathSeconds: 360,
      cubicTwoBathSecondsPerBath: 180,
      tabularSingleBathSeconds: 540,
      tabularTwoBathSecondsPerBath: 270,
      notes: "Non-hardening sodium thiosulfate powder fixer."
    ),

    // Homebrew Formulas (Anchell & Troop — The Film Developing Cookbook)
    FixerPreset(
      id: "cookbook_tf2",
      name: "TF-2 Alkaline Fixer (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .alkalineNeutralSodium,
      cubicSingleBathSeconds: 360,
      cubicTwoBathSecondsPerBath: 180,
      tabularSingleBathSeconds: 540,
      tabularTwoBathSecondsPerBath: 270,
      notes: "250g sodium thiosulfate + 15g sodium sulfite + 10g sodium metaborate/L. Ideal for Pyro; no HCA needed."
    ),
    FixerPreset(
      id: "cookbook_tf3",
      name: "TF-3 Alkaline Rapid Fixer (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .alkalineNeutralRapid,
      cubicSingleBathSeconds: 180,
      cubicTwoBathSecondsPerBath: 90,
      tabularSingleBathSeconds: 270,
      tabularTwoBathSecondsPerBath: 150,
      notes: "200mL ammonium thiosulfate (60%) + 60g sodium sulfite + 5g sodium metaborate/L. Rapid archival wash."
    ),
    FixerPreset(
      id: "cookbook_f24",
      name: "Kodak F-24 Non-Hardening Fixer (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .nonHardeningSodium,
      cubicSingleBathSeconds: 360,
      cubicTwoBathSecondsPerBath: 180,
      tabularSingleBathSeconds: 540,
      tabularTwoBathSecondsPerBath: 270,
      notes: "240g sodium thiosulfate + 10g sodium sulfite + 25g sodium bisulfite/L. Non-hardening acid bath."
    ),
    FixerPreset(
      id: "cookbook_f5",
      name: "Kodak F-5 Acid Hardening Fixer (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .hardeningAcidSodium,
      cubicSingleBathSeconds: 420,
      cubicTwoBathSecondsPerBath: 210,
      tabularSingleBathSeconds: 600,
      tabularTwoBathSecondsPerBath: 300,
      notes: "F-24 + 7.5g boric acid + 15g potassium alum/L. Hardening fixer; use Hypo Clear before washing."
    ),
    FixerPreset(
      id: "cookbook_f6",
      name: "Kodak F-6 Odorless Hardening Fixer (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .hardeningAcidSodium,
      cubicSingleBathSeconds: 420,
      cubicTwoBathSecondsPerBath: 210,
      tabularSingleBathSeconds: 600,
      tabularTwoBathSecondsPerBath: 300,
      notes: "Replaces boric acid with 15g sodium metaborate (Kodalk) to eliminate SO₂ odor."
    ),
    FixerPreset(
      id: "cookbook_plain_hypo",
      name: "Plain Hypo Bath 25% (Cookbook)",
      group: .cookbookHomebrew,
      chemistryClass: .alkalineNeutralSodium,
      cubicSingleBathSeconds: 360,
      cubicTwoBathSecondsPerBath: 180,
      tabularSingleBathSeconds: 540,
      tabularTwoBathSecondsPerBath: 270,
      notes: "240g sodium thiosulfate + 10g sodium sulfite/L. Mix fresh for single-session use."
    )
  ]

  static func preset(for id: String) -> FixerPreset {
    catalog.first(where: { $0.id == id }) ?? catalog[0]
  }
}

typealias FixerCatalog = FixerPreset
