// -----------------------------------------------------------------------------
// ManualPDFExporter.swift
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
//   27/12/2026  Paul Willmott - ManualPDFExporter.swift created to export the
//                               multi-page User Manual as a US Letter PDF
//   30/12/2026  Paul Willmott - Standardized Darkroom Timer, Film Strip,
//                               Process Template & Datasheet Starting Time
//                               terminology across all manual pages
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum ManualPDFExporter {
  @MainActor
  static func exportManualPDF() {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.pdf]
    panel.nameFieldStringValue = "Film Density & EI Analyzer User Manual.pdf"
    panel.title = "Export User Manual PDF"

    guard panel.runModal() == .OK, let url = panel.url else { return }

    let pageSize = CGSize(width: 612, height: 792)
    let pages: [AnyView] = [
      AnyView(ManualPDFPage1()),
      AnyView(ManualPDFPage2()),
      AnyView(ManualPDFPage3()),
      AnyView(ManualPDFPage4()),
      AnyView(ManualPDFPage5()),
      AnyView(ManualPDFPage6())
    ]

    var mediaBox = CGRect(origin: .zero, size: pageSize)
    guard let consumer = CGDataConsumer(url: url as CFURL),
          let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
      return
    }

    for (index, pageView) in pages.enumerated() {
      let framedPage = ManualPageShell(pageNumber: index + 1, totalPages: pages.count) {
        pageView
      }
      .frame(width: pageSize.width, height: pageSize.height)

      let renderer = ImageRenderer(content: framedPage)
      renderer.scale = 2.0

      renderer.render { _, renderCallback in
        pdfContext.beginPDFPage(nil)
        renderCallback(pdfContext)
        pdfContext.endPDFPage()
      }
    }

    pdfContext.closePDF()
  }
}

private struct ManualPageShell<Content: View>: View {
  let pageNumber: Int
  let totalPages: Int
  @ViewBuilder let content: () -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("FILM DENSITY & EI ANALYZER — USER MANUAL")
          .font(.system(size: 8.5, weight: .bold))
          .foregroundColor(.black.opacity(0.65))
        Spacer()
        Text("ISO 6 / KODAK C.I. / ILFORD Ḡ")
          .font(.system(size: 8.5, weight: .semibold))
          .foregroundColor(.black.opacity(0.65))
      }
      .padding(.bottom, 6)

      Rectangle()
        .fill(Color.black.opacity(0.25))
        .frame(height: 0.75)
        .padding(.bottom, 14)

      content()

      Spacer(minLength: 0)

      Rectangle()
        .fill(Color.black.opacity(0.2))
        .frame(height: 0.5)
        .padding(.top, 10)
        .padding(.bottom, 6)

      HStack {
        Text("Copyright © 2026 Paul C. L. Willmott")
          .font(.system(size: 8))
          .foregroundColor(.black.opacity(0.55))
        Spacer()
        Text("Page \(pageNumber) of \(totalPages)")
          .font(.system(size: 8, weight: .semibold))
          .foregroundColor(.black.opacity(0.65))
      }
    }
    .padding(.horizontal, 44)
    .padding(.vertical, 36)
    .background(Color.white)
    .foregroundColor(.black)
  }
}

private struct PDFSectionHeading: View {
  let number: String
  let title: String

  var body: some View {
    HStack(spacing: 6) {
      Text(number)
        .font(.system(size: 11, weight: .bold))
        .foregroundColor(.white)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color(red: 0.14, green: 0.34, blue: 0.58))
        .cornerRadius(3)
      Text(title)
        .font(.system(size: 13.5, weight: .bold))
        .foregroundColor(.black)
    }
    .padding(.top, 6)
    .padding(.bottom, 3)
  }
}

private struct PDFSubHeading: View {
  let title: String

  var body: some View {
    Text(title)
      .font(.system(size: 10.5, weight: .bold))
      .foregroundColor(Color(red: 0.14, green: 0.34, blue: 0.58))
      .padding(.top, 4)
  }
}

private struct PDFBodyText: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 9.2))
      .lineSpacing(2)
      .foregroundColor(.black.opacity(0.88))
  }
}

private struct PDFBulletRow: View {
  let lead: String
  let detail: String

  var body: some View {
    HStack(alignment: .top, spacing: 5) {
      Text("•")
        .font(.system(size: 9.5, weight: .bold))
        .foregroundColor(Color(red: 0.14, green: 0.34, blue: 0.58))
      Text("\(Text(lead).bold()) \(detail)")
        .font(.system(size: 9))
        .lineSpacing(1.8)
        .foregroundColor(.black.opacity(0.88))
    }
    .padding(.leading, 4)
  }
}

private struct ManualPDFPage1: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      VStack(alignment: .leading, spacing: 3) {
        Text("Film Density & EI Analyzer")
          .font(.system(size: 22, weight: .bold))
          .foregroundColor(Color(red: 0.14, green: 0.34, blue: 0.58))
        Text("Complete Reference Guide for Black-and-White Film Sensitometry, Zone System Calibration & Darkroom Timer Control")
          .font(.system(size: 10.5, weight: .medium))
          .foregroundColor(.black.opacity(0.75))
      }
      .padding(.bottom, 4)

      PDFSectionHeading(number: "1", title: "Overview & Calibration Workflows")
      PDFBodyText(text: "Film Density & EI Analyzer plots Hurter & Driffield (H&D) characteristic curves, computes Kodak Contrast Index (C.I.), Ilford Average Gradient (Ḡ), and ISO 6 / ISO 2240 Effective Exposure Index (EI), and links your calibrated film workflows directly to a voice-guided Darkroom Timer.")

      PDFSubHeading(title: "Three Dedicated Calibration Goals")
      PDFBulletRow(lead: "1. Calibrate Development Time (Target C.I. / Ḡ):", detail: "Shoot 2–3 test film strips of the same film/developer/temperature at different development times (e.g., −25%, datasheet baseline, +25%). Overlay them on the H&D graph and let the regression solver interpolate the exact time to hit Diffusion (C.I. 0.56 / Ḡ 0.62) or Condenser (C.I. 0.45 / Ḡ 0.55) contrast.")
      PDFBulletRow(lead: "2. Calibrate Effective Film Speed (ISO EI):", detail: "Once contrast is calibrated, inspect the ISO 6 speed point (0.10 net density above Base + Fog) to verify shadow speed and determine your true working EI.")
      PDFBulletRow(lead: "3. Temperature Compensation (Arrhenius k):", detail: "Test strips processed at two or more bath temperatures allow the solver to compute your developer's thermal rate constant k and Q₁₀ factor so you can scale times accurately at any darkroom temperature.")

      PDFSectionHeading(number: "2", title: "Step 1 — Exposing Your In-Camera Step Wedge")
      PDFBodyText(text: "Use Tools → Create Step Wedge… (⇧⌘K) to generate a camera-specific shutter and aperture exposure sequence before shooting your test strip:")
      PDFBulletRow(lead: "Target Setup:", detail: "Photograph a featureless, evenly lit surface (an overcast sky, an illuminated white wall, or a light table) with the lens focused at infinity and the camera rated at the film's box ISO.")
      PDFBulletRow(lead: "11-Step vs. 21-Step Modes:", detail: "11-Step (1 stop / 0.30 log E per frame, Zone 0 through Zone X) covers 10 full stops in 11 frames. 21-Step (1/2 stop / 0.15 log E per frame) doubles curve resolution across the toe and straight line.")
      PDFBulletRow(lead: "Lens & Shutter Clamping:", detail: "Configure your lenses in Settings → Camera Lenses (⌘,). The exposure generator automatically respects your widest/narrowest aperture stops and shutter limits so every frame receives an accurate exposure.")
      PDFBulletRow(lead: "Base + Fog Frame:", detail: "Always leave at least one unexposed frame (lens cap on, or leader end) to measure Base + Fog (Dmin).")
    }
  }
}

private struct ManualPDFPage2: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      PDFSectionHeading(number: "3", title: "Step 2 — Entering Densitometer Readings")
      PDFBodyText(text: "After processing and drying your test strip, measure the transmission density of the unexposed Base + Fog frame and each step frame using a transmission densitometer:")
      PDFBulletRow(lead: "Parameters Tab:", detail: "Enter the Film Strip Label, Step Wedge mode (11- or 21-Step), Roll/Strip ID, Film Stock, Batch/Expiry, Tested EI, Developer & Dilution, Development Time, Solution Temperature, and Agitation Protocol.")
      PDFBulletRow(lead: "Datasheet Starting Time:", detail: "Click Use Starting Time next to the manufacturer datasheet baseline to populate a temperature-compensated starting development time automatically.")
      PDFBulletRow(lead: "Data Tab:", detail: "Type Base + Fog (B+F) in the top row, then enter each step's Raw Density. Press Return after each number to advance automatically to the next step.")
      PDFBulletRow(lead: "Automatic Net Density:", detail: "Net Density (Dnet = Draw − B+F) and Relative log Exposure (log E, anchored at 0.00 for Zone X) update immediately with every keystroke.")

      PDFSectionHeading(number: "4", title: "Step 3 — Reading Sensitometric Metrics")
      PDFBulletRow(lead: "Base + Fog (B+F):", detail: "Combined optical density of the film support and unexposed emulsion fog. Typical values are 0.08–0.14 for 35mm/120 roll film and 0.05–0.09 for sheet film.")
      PDFBulletRow(lead: "Kodak Contrast Index (C.I.):", detail: "Slope of the chord connecting two points on the H&D curve separated by a 2.00 log E arc span, starting 0.20 log E above the Base + Fog speed point. Target ~0.56 for diffusion enlargers and ~0.45 for condenser enlargers.")
      PDFBulletRow(lead: "Ilford Average Gradient (Ḡ):", detail: "Slope of the chord from (log H₀, B+F + 0.10) to (log H₀ + 1.50, D). Target ~0.62 for diffusion enlargers and ~0.55 for condenser enlargers.")
      PDFBulletRow(lead: "ISO 6 Speed & Effective EI:", detail: "Finds Point m at D = B+F + 0.10 and checks Point n (1.30 log E higher) for ΔD ≈ 0.80. Effective EI is calculated from Hm via EI = 0.8 / Hm and rounded to standard 1/3-stop ISO increments.")

      PDFSectionHeading(number: "5", title: "Multi-Strip Overlays & Regression Solver")
      PDFBodyText(text: "Add multiple film strips inside a single .densityproj project using the + button at the bottom of the Project Sidebar (or ⌘T):")
      PDFBulletRow(lead: "Overlay Checkmarks:", detail: "Click the circle icon beside any film strip in the sidebar to plot its curve alongside the active red curve in distinct color-coded overlays.")
      PDFBulletRow(lead: "Live Calibration Banner:", detail: "The top banner on the right panel automatically solves C.I. vs. log(Time) linear regression or Arrhenius ln(Time) vs. Temperature regression across all overlayed strips.")
    }
  }
}

private struct ManualPDFPage3: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      PDFSectionHeading(number: "6", title: "Film Workflows & Darkroom Timer")
      PDFBodyText(text: "Once you have calibrated a film and developer combination, export it to a reusable .filmworkflow document (File → Export Film Workflow…, ⌥⌘E) or create one directly via File → New Film Workflow… (⇧⌘N):")
      PDFBulletRow(lead: "Multi-Temperature Profiles:", detail: "Store calibrated development times, EI overrides, agitation protocols, and custom step sequences for multiple bath temperatures (15°C to 28°C) inside a single .filmworkflow file.")
      PDFBulletRow(lead: "Capacity & Working Volume:", detail: "Specify the Number of Films and Stock Developer Volume (mL) to verify stock capacity per roll and total working solution volume.")
      PDFBulletRow(lead: "Emulsion-Aware Fix & Wash:", detail: "Tabular-grain emulsions (Kodak T-Max, Ilford Delta, Fujifilm Acros II, Fomapan 200) automatically extend fixing and washing durations to clear sensitizing dyes and silver iodide complexes.")
      PDFBulletRow(lead: "Darkroom Timer (⇧⌘D):", detail: "Click Start Darkroom Timer… from any Film Workflow to open the 7-segment countdown clock with Spacebar step gates, British English voice announcements, and agitation chimes.")

      PDFSectionHeading(number: "7", title: "Projects, File Formats & Keyboard Shortcuts")
      PDFBulletRow(lead: ".densityproj (Calibration Project):", detail: "Saves your calibration goal, enlarger target, reference temperature, and all film strips in a single document.")
      PDFBulletRow(lead: ".filmworkflow (Film Workflow):", detail: "Saves a calibrated film/developer recipe with temperature profiles and darkroom timer steps.")
      PDFBulletRow(lead: ".filmstrip (Film Strip Data):", detail: "Portable CSV-compatible strip file containing film metadata, raw/net step densities, and sensitometric metrics. Open directly to inspect/edit or drag into any project sidebar.")
      PDFBulletRow(lead: "Settings (⌘,):", detail: "Customize reusable Process Templates (fixer chemistry, two-bath fixing, agitation cadences, pour-out warnings) and your Camera Lens Library.")

      PDFSubHeading(title: "Essential Keyboard Shortcuts")
      VStack(alignment: .leading, spacing: 3) {
        PDFBulletRow(lead: "⌘N  /  ⇧⌘N  /  ⌘T:", detail: "New Calibration Project / New Film Workflow / New Film Strip in Project")
        PDFBulletRow(lead: "⌘O  /  ⌘S  /  ⇧⌘S:", detail: "Open / Save / Save As (plus File → Open Recent)")
        PDFBulletRow(lead: "⌘I  /  ⌘E  /  ⌥⌘E:", detail: "Import Film Strip / Export Film Strip / Export Film Workflow")
        PDFBulletRow(lead: "⌘P  /  ⇧⌘B  /  ⌥⌘G:", detail: "Export H&D Curve PDF / Export Blank Graph Paper PDF / Toggle Graph Paper")
        PDFBulletRow(lead: "⇧⌘K  /  ⇧⌘D  /  Spacebar:", detail: "Create Step Wedge / Open Darkroom Timer / Start or Pause Timer Step")
      }
    }
  }
}

private struct ManualPDFPage4: View {
  private let tableAWidths: [CGFloat] = [148, 62, 56, 258]
  private let tableBWidths: [CGFloat] = [56, 56, 54, 62, 86, 210]

  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      PDFSectionHeading(number: "8", title: "Sensitometric Reference Tables")

      PDFSubHeading(title: "Table A — Enlarger Contrast Targets (Kodak C.I. & Ilford Ḡ)")
      PDFTableView(
        headers: ["Enlarger Light Source", "Kodak C.I.", "Ilford Ḡ", "Typical Paper Grade & Application"],
        widths: tableAWidths,
        rows: [
          ["Diffusion / Cold Light / LED", "0.56", "0.62", "Prints cleanly on Grade 2 / VC Filter 2; smooth highlight separation"],
          ["Condenser (Point / Opal Bulb)", "0.45", "0.55", "Compensates for Callier scatter effect; prevents blocked highlights"],
          ["Platinum / Palladium / Alt Process", "0.80–1.10", "0.85–1.15", "Long density range (DR 1.60–2.10) required for UV contact printing"]
        ]
      )

      PDFSubHeading(title: "Table B — 11-Step & 21-Step Wedge Exposure & Zone Mapping")
      PDFTableView(
        headers: ["11-Step", "21-Step", "Zone", "Rel. log E", "Stops vs. Zone V", "Tonal Placement"],
        widths: tableBWidths,
        rows: [
          ["Step 1", "Step 1", "Zone 0", "-3.00", "-5 stops", "Pure black; film base + fog threshold"],
          ["Step 2", "Step 3", "Zone I", "-2.70", "-4 stops", "Effective threshold; first step above B+F"],
          ["Step 3", "Step 5", "Zone II", "-2.40", "-3 stops", "Deepest textured shadow; ISO speed region"],
          ["Step 4", "Step 7", "Zone III", "-2.10", "-2 stops", "Dark foliage, dark fabric with full texture"],
          ["Step 5", "Step 9", "Zone IV", "-1.80", "-1 stop", "Open shadow, dark stone, shadow foliage"],
          ["Step 6", "Step 11", "Zone V", "-1.50", "0 (Metered)", "18% middle gray card; clear north sky"],
          ["Step 7", "Step 13", "Zone VI", "-1.20", "+1 stop", "Average Caucasian skin; sunlit stone"],
          ["Step 8", "Step 15", "Zone VII", "-0.90", "+2 stops", "Bright concrete, light skin, pale sand"],
          ["Step 9", "Step 17", "Zone VIII", "-0.60", "+3 stops", "Textured snow, sunlit white wall"],
          ["Step 10", "Step 19", "Zone IX", "-0.30", "+4 stops", "Glaring white without delicate texture"],
          ["Step 11", "Step 21", "Zone X", "0.00", "+5 stops", "Pure specular highlight / shoulder limit"]
        ]
      )
    }
  }
}

private struct ManualPDFPage5: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      PDFSectionHeading(number: "9", title: "Troubleshooting & Practical Darkroom Tips")

      PDFSubHeading(title: "Diagnosing H&D Curve Anomalies")
      PDFBulletRow(lead: "Contrast Index Too High (C.I. > 0.62):", detail: "Over-development, developer temperature higher than assumed, or overly vigorous agitation. Reduce development time by 15–20% or switch to a gentler agitation cadence.")
      PDFBulletRow(lead: "Contrast Index Too Low (C.I. < 0.48):", detail: "Under-development, exhausted stock developer, or insufficient stock volume per roll (ensure at least 100 mL stock for Kodak Xtol/D-76 or 10 mL concentrate for Rodinal/HC-110).")
      PDFBulletRow(lead: "Effective EI Lower Than Box ISO:", detail: "Normal for many traditional emulsions in standard developers (e.g., Tri-X 400 often calibrates at EI 200–250; FP4 Plus 125 at EI 80–100). Rate your meter at the calibrated EI for full Zone III shadow detail.")
      PDFBulletRow(lead: "Elevated Base + Fog (B+F > 0.22):", detail: "Expired film, heat/radiation fogging, light leak during loading, or exhausted/contaminated fixer.")

      PDFSubHeading(title: "Emulsion-Specific Darkroom Notes")
      PDFBulletRow(lead: "Tabular-Grain Films (T-Max, Delta, Acros II):", detail: "Require longer fixing times (typically 4–5 minutes in fresh rapid fixer) and thorough washing to clear magenta sensitizing dyes.")
      PDFBulletRow(lead: "Pyro & Catechol Staining Developers (PMK, Pyrocat-HD):", detail: "Use a plain water rinse stop bath instead of an acid stop bath, and pair with an alkaline fixer (e.g., TF-4 or TF-5) to preserve proportional image stain.")
      PDFBulletRow(lead: "Ilford & Kentmere Films:", detail: "Harman Technology recommends omitting a water pre-soak so incorporated surfactants wet the emulsion evenly.")
    }
  }
}

private struct ManualPDFPage6: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      PDFSectionHeading(number: "10", title: "Standards & Sensitometric Formulas")

      PDFSubHeading(title: "Mathematical Definitions Used by Film Density & EI Analyzer")
      PDFBulletRow(lead: "Net Optical Density:", detail: "D_net = D_raw − D_(Base+Fog), where D = log₁₀(I_incident / I_transmitted).")
      PDFBulletRow(lead: "ISO 6 Speed Equation:", detail: "S = 0.8 / H_m, where H_m (in lux-seconds) is the exposure required to achieve D_net = 0.10 when developed such that Point n (1.30 log E greater than H_m) reaches D_net = 0.90 (ΔD = 0.80).")
      PDFBulletRow(lead: "Arrhenius Temperature Compensation:", detail: "t₂ = t₁ × exp(−k × (T₂ − T₁)), where k is the developer's thermal rate constant (°C⁻¹) and Q₁₀ = exp(10k) is the 10°C reaction rate multiplier.")
      PDFBulletRow(lead: "Contrast Regression Model:", detail: "C.I.(t) = a + b × ln(t), solved via ordinary least squares across all overlayed film strips at a constant bath temperature.")

      PDFSubHeading(title: "Reference Literature & Standards")
      PDFBulletRow(lead: "ISO 6:1993:", detail: "Photography — Black-and-white pictorial still camera negative film/process systems — Determination of ISO speed.")
      PDFBulletRow(lead: "Phil Davis:", detail: "Beyond the Zone System (4th Edition) — Sensitometric testing, Contrast Index, and exposure scale matching.")
      PDFBulletRow(lead: "Kodak Publication J-1 / F-4017:", detail: "Kodak Professional Black-and-White Films & Contrast Index measurement procedures.")
      PDFBulletRow(lead: "Ilford Photo Technical Data:", detail: "Average Gradient (Ḡ) specification and Modified Ilford Archival Wash sequence.")
    }
  }
}

private struct PDFTableView: View {
  let headers: [String]
  let widths: [CGFloat]
  let rows: [[String]]

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        ForEach(Array(headers.enumerated()), id: \.offset) { idx, title in
          Text(title)
            .font(.system(size: 8, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 4)
            .frame(width: widths[idx], alignment: .leading)
        }
      }
      .background(Color(red: 0.14, green: 0.34, blue: 0.58))

      ForEach(Array(rows.enumerated()), id: \.offset) { rIdx, row in
        HStack(spacing: 0) {
          ForEach(Array(row.enumerated()), id: \.offset) { cIdx, cell in
            Text(cell)
              .font(.system(size: 8))
              .foregroundColor(.black.opacity(0.9))
              .padding(.horizontal, 5)
              .padding(.vertical, 3.5)
              .frame(width: widths[cIdx], alignment: .leading)
          }
        }
        .background(rIdx % 2 == 0 ? Color.white : Color.black.opacity(0.04))
      }
    }
    .overlay(
      Rectangle()
        .stroke(Color.black.opacity(0.3), lineWidth: 0.6)
    )
  }
}

