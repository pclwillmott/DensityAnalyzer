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
//   24/12/2026  Paul Willmott - ManualPDFExporter.swift created
//   27/12/2026  Paul Willmott - Documented Project Launcher, Create Project
//                               Assistant, Develop Negative mode, Graph Paper
//                               toggle, Fixer Catalog & 7-Segment Assistant
// -----------------------------------------------------------------------------

import Foundation
import AppKit

enum ManualPDFExporter {
  @MainActor
  static func openManualInPreview() {
    let tempDir = FileManager.default.temporaryDirectory
    let pdfURL = tempDir.appendingPathComponent("Film-Density-EI-Analyzer-User-Manual.pdf")

    let pdfData = renderManualPDFData()
    do {
      try pdfData.write(to: pdfURL, options: .atomic)
    } catch {
      let alert = NSAlert()
      alert.messageText = "Could Not Generate User Manual"
      alert.informativeText = error.localizedDescription
      alert.alertStyle = .critical
      alert.runModal()
      return
    }

    if let previewURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Preview") {
      let config = NSWorkspace.OpenConfiguration()
      NSWorkspace.shared.open([pdfURL], withApplicationAt: previewURL, configuration: config)
    } else {
      NSWorkspace.shared.open(pdfURL)
    }
  }

  static func renderManualPDFData() -> Data {
    var pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
    let data = NSMutableData()

    guard let consumer = CGDataConsumer(data: data as CFMutableData),
          let context = CGContext(consumer: consumer, mediaBox: &pageRect, nil) else {
      return Data()
    }

    let margin: CGFloat = 50
    let contentWidth = pageRect.width - (margin * 2)
    let topMargin: CGFloat = 52
    let bottomLimit: CGFloat = pageRect.height - 54

    var pageNumber = 1
    var y = topMargin

    func beginPage() {
      context.beginPDFPage(nil)
      context.saveGState()
      context.translateBy(x: 0, y: pageRect.height)
      context.scaleBy(x: 1.0, y: -1.0)

      let nsContext = NSGraphicsContext(cgContext: context, flipped: true)
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = nsContext

      NSColor.white.setFill()
      pageRect.fill()
      y = topMargin
    }

    func endPage() {
      let footerAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 8.5),
        .foregroundColor: NSColor.gray
      ]
      let footer = "Film Density & EI Analyzer — User Manual   •   Page \(pageNumber)"
      let footerSize = footer.size(withAttributes: footerAttrs)
      footer.draw(at: CGPoint(x: (pageRect.width - footerSize.width) / 2, y: pageRect.height - 34), withAttributes: footerAttrs)

      NSGraphicsContext.restoreGraphicsState()
      context.restoreGState()
      context.endPDFPage()
      pageNumber += 1
    }

    func ensureSpace(_ needed: CGFloat) {
      if y + needed > bottomLimit {
        endPage()
        beginPage()
      }
    }

    func drawSectionHeading(_ text: String) {
      ensureSpace(34)
      y += 10
      let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 13),
        .foregroundColor: NSColor.systemBlue
      ]
      text.draw(at: CGPoint(x: margin, y: y), withAttributes: attrs)
      y += 19

      context.setStrokeColor(NSColor.systemBlue.withAlphaComponent(0.3).cgColor)
      context.setLineWidth(0.75)
      context.move(to: CGPoint(x: margin, y: y))
      context.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
      context.strokePath()
      y += 8
    }

    func drawSubHeading(_ text: String) {
      ensureSpace(22)
      y += 4
      let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 10.5),
        .foregroundColor: NSColor.black
      ]
      text.draw(at: CGPoint(x: margin, y: y), withAttributes: attrs)
      y += 16
    }

    func drawParagraph(_ text: String, indent: CGFloat = 0) {
      let style = NSMutableParagraphStyle()
      style.lineSpacing = 2.5
      let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 9.5),
        .foregroundColor: NSColor.darkGray,
        .paragraphStyle: style
      ]
      let boxWidth = contentWidth - indent
      let bounding = (text as NSString).boundingRect(
        with: CGSize(width: boxWidth, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attrs
      )
      ensureSpace(ceil(bounding.height) + 8)
      (text as NSString).draw(
        with: CGRect(x: margin + indent, y: y, width: boxWidth, height: ceil(bounding.height) + 2),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attrs,
        context: nil
      )
      y += ceil(bounding.height) + 7
    }

    func drawBullet(_ title: String, _ body: String) {
      let combined = "•  \(title): \(body)"
      drawParagraph(combined, indent: 10)
    }

    // PAGE 1 HEADER BANNER
    beginPage()

    let mainTitleAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.boldSystemFont(ofSize: 20),
      .foregroundColor: NSColor.black
    ]
    "Film Density & EI Analyzer".draw(at: CGPoint(x: margin, y: y), withAttributes: mainTitleAttrs)
    y += 26

    let subTitleAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 11, weight: .medium),
      .foregroundColor: NSColor.secondaryLabelColor
    ]
    "Black-and-White Sensitometry, Step-Wedge Exposure, Zone System Calibration & Darkroom Timer Guide".draw(
      at: CGPoint(x: margin, y: y),
      withAttributes: subTitleAttrs
    )
    y += 22

    // 1. PROJECT LAUNCHER & CREATE PROJECT ASSISTANT
    drawSectionHeading("1. Project Launcher & Create Project Assistant (.densityproj)")
    drawParagraph("On startup, Film Density & EI Analyzer opens the Project Launcher (unless recovering an unsaved session), letting you click New Project… (⌘N), Open Existing Project… (⌘O), or reopen a recent .densityproj file. The entire interface locks to a neutral Light Mode canvas so visual density evaluation matches physical graph paper.")
    drawBullet("Create Project Assistant", "Selecting New Project… opens the Create Project Assistant where you choose one of five dedicated Project Types before creating the project: Develop Regular Negative, Kodak Contrast Index (C.I.) Time, Ilford Average Gradient (Ḡ) Time, Temperature Decay Constant (k), or Official ISO 6:1993 Film Speed.")
    drawBullet("Develop Regular Negative Mode", "When you create a Develop Regular Negative project, the workspace streamlines to a clean two-panel layout (Rolls Sidebar + Roll Parameters) without sensitometric step-wedge tabs or graph paper, ready for darkroom timing.")
    drawBullet("Toggleable Graph Paper (⌥⌘G)", "In sensitometric projects, click the Graph Paper button in the toolbar (or View → Show Graph Paper, ⌥⌘G) to hide the graph paper whenever you plot manually on physical paper.")
    drawBullet("Saving & CSV Interchange", "Save projects via File → Save Project (⌘S) or Save Project As… (⇧⌘S). Import or export sensitometric datasets as .csv files via File → Import CSV Dataset… (⇧⌘I).")

    // 2. CAMERA LENS LIBRARY
    drawSectionHeading("2. Configuring Your Camera Lens Library")
    drawParagraph("Configure your camera lenses in Film Density & EI Analyzer → Settings… (⌘,). Each lens profile persists across all projects.")
    drawBullet("Aperture Range & Half-Stop Detents", "Set each lens's Widest and Narrowest Aperture (f/1.4 through f/64) and enable Half-Stop Click Detents for mechanical lenses that support 1/2 EV clicks on 21-Step wedges.")
    // 3. WORKSPACE & RECOMMENDED DEVELOPMENT TIME
    drawSectionHeading("3. Roll Parameters, Exposure & Density Data")
    drawBullet("Recommended Development Time", "Beneath Development Time on the Parameters tab, a read-only reference field computes the 20°C baseline time from Ilford and Kodak datasheets, scales it using developer-specific Arrhenius constants (k = 0.081 for HC-110, 0.0862 for Ilford/general, 0.0916 for Stock D-76/ID-11, and 0.0940 for Dilute D-76/ID-11 1+1), and flags datasheet contradictions, short tank times (< 5:00), and baths < 18°C or > 24°C.")
    drawBullet("Camera Exposure & Reciprocity", "Generate frame-by-frame 11-Step or 21-Step camera settings with automatic reciprocity failure compensation on slow shutter steps (≥ 1s), and print a darkroom Step-Wedge Cheat Sheet (⌃⌘P).")
    drawBullet("Dataset Data", "Enter Base + Fog (D-min) in the first row and press Return to advance down through each step; Net Density and the H&D curve update live.")

    // 4. DARKROOM DEVELOPMENT ASSISTANT & WORKFLOW SETUP
    drawSectionHeading("4. Darkroom Development Assistant (⇧⌘D) & Workflows (⌥⌘D)")
    drawParagraph("The Tools menu provides a two-part darkroom timing system synchronized with your active dataset's Film Stock, Developer, Development Time, Temperature, and Agitation Protocol.")
    drawBullet("Development Workflow Assistant (⌥⌘D)", "Create and save reusable processing sequences across 12 standard and archival B&W stages: Pre-Soak, Developer Bath A/B, Acid Stop Bath vs. Water Rinse/Flush, Single-Bath vs. Two-Bath Archival Fixer (with roll counter and bath rotation), Interim Rinse, Hypo Clearing Agent, Hardener, Archival Toner, Final Wash, and Wetting Agent.")
    drawBullet("Commercial & Cookbook Fixer Catalog", "Select from 16 commercial and Film Developing Cookbook fixers (Ilford Rapid/Hypam, Kodak Rapid/T-Max/F-5, TF-4, TF-5, TF-2, TF-3, F-24, F-6, Plain Hypo). Fixing and wash times automatically adapt to Cubic-Grain vs. Tabular-Grain (T-Max / Delta) films.")
    drawBullet("Modified Ilford 3-Stage Wash", "Performs three sequential inversion cycles (5, 10, and 20 inversions), each followed by a mandatory 5-minute diffusion stand (15:00 total) before dumping and refilling.")
    drawBullet("7-Segment Darkroom Countdown & Spacebar Gate (⇧⌘D)", "Displays remaining step time on a large vector 7-segment clock with spoken voice announcements and chimes. At the start of every chemical bath, the timer pauses and waits for you to pour in the chemical and press Spacebar to start the clock.")
    // 5. RECIPROCITY CHEAT SHEET & CALIBRATION SOLVERS
    drawSectionHeading("5. Reciprocity Cheat Sheet (⇧⌘R) & Sensitometric Solvers")
    drawBullet("Tools → Reciprocity Cheat Sheet… (⇧⌘R)", "Displays and prints a camera-bag compensation table from 1/2s through 10m (600s) using Harman Technology Dec 2023 power-law exponents (Tc = Tm^p) and Kodak datasheet curves (F-4016, F-4017, F-10, H-1-5222), plus a custom p-factor override.")
    drawBullet("Four Sensitometric Calibration Solvers", "Depending on your project type, Diagnostics solves Kodak SE-1 Contrast Index (and Time/C.I. fit), Ilford Average Gradient Ḡ (1.50 log E span and Time/Ḡ fit), Arrhenius Temperature Decay Constant k (and Q₁₀ factor), or Official ISO 6:1993 Film Speed (m/n points, Annex A ΔD = 0.80 interpolation, and Table 1 speed rounding).")

    // 6. APPENDIX: GUIDE TO THE A–E BOTTOM SCALES
    drawSectionHeading("6. Reference: Understanding the A–E Bottom log E Scales")
    drawParagraph("Standard Kodak Curve Plotting Graph Paper includes five horizontal reference scales (A through E) directly beneath the 0.0 to 3.0 log E axis:")
    drawBullet("Scale A (Steps 21 to 1 — 0.15 log E / step)", "Matches a 21-step transmission step tablet (1/2 stop per step across 3.00 log E).")
    drawBullet("Scale B (Steps 11 to 1 — 0.30 log E / step)", "Matches an 11-step transmission step tablet or full-stop Zone System camera test (Zones 0 through X).")
    drawBullet("Scale C (Steps 19 to A — 0.10 log E / step)", "Matches the Kodak Projection Print Scale circular pie-wedge test calculator (1/3-stop steps).")
    drawBullet("Scale D (Steps 10 to 1 — 0.20 log E / step)", "Matches a 10-step wedge spaced at 0.20 log E (2/3-stop) per step from 1.20 to 3.00 log E.")
    drawBullet("Scale E (Steps 8 to 1 — 0.30 log E / step)", "Matches an 8-step wedge spaced at 0.30 log E per step from 0.90 to 3.00 log E.")

    // 7. APPENDIX: DARKROOM CALIBRATION BEST PRACTICES
    drawSectionHeading("7. Darkroom Calibration Best Practices & Curve Shapes")
    drawBullet("Eliminate Flare & Reciprocity", "Fill the frame with an evenly lit 18% grey card focused at infinity with a lens hood, and constrain test shutter speeds (e.g., 1/4s to 1/250s) to avoid reciprocity-induced contrast shifts.")
    drawBullet("Repeatable Processing", "Keep MQ developer temperature within ±0.2°C between 18°C and 24°C (below 15°C hydroquinone becomes nearly inactive) and follow identical agitation cadences across all test strips.")
    drawBullet("N-System Contraction & Expansion", "For high-contrast scenes (> 7 stops), reduce development time ~15–20% (N-1); for flat overcast scenes (≤ 5 stops), extend development time ~20–25% (N+1).")

    endPage()
    context.closePDF()
    return data as Data
  }
}
