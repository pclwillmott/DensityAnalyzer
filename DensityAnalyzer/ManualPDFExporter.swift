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
//     24/12/2026  Paul Willmott - ManualPDFExporter.swift created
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
      "End-to-End Black-and-White Sensitometry, Step-Wedge Exposure & Zone System Calibration Guide".draw(
          at: CGPoint(x: margin, y: y),
          withAttributes: subTitleAttrs
      )
      y += 22
      
      // 1. OVERVIEW & PROJECT WORKFLOW
      drawSectionHeading("1. Overview & Calibration Projects (.densityproj)")
      drawParagraph("Film Density & EI Analyzer integrates camera exposure planning and negative densitometry into a single darkroom workflow. Calibration tests are organized inside multi-dataset Project files (.densityproj) so you can compare multiple development times for the same film and developer combination.")
      drawBullet("Project Sidebar", "Toggle the left sidebar using the toolbar button to rename your project, switch between datasets, duplicate or delete datasets, or check the circle next to any dataset to overlay its characteristic curve onto the graph paper.")
      drawBullet("Saving & Crash Recovery", "Save projects via File → Save Project (⌘S) or Save Project As… (⇧⌘S). Unsaved edits are automatically snapshotted and recovered if the app closes unexpectedly.")
      drawBullet("CSV Interchange", "Use File → Import CSV Dataset… (⇧⌘I) to bring a CSV roll into your active project, or File → Export Active Dataset CSV… to archive raw and net step densities.")
      
      // 2. CAMERA LENS LIBRARY
      drawSectionHeading("2. Configuring Your Camera Lens Library")
      drawParagraph("Before generating a camera exposure cheat sheet, configure your lenses in Film Density & EI Analyzer → Settings… (⌘,). Each lens profile persists across all projects.")
      drawBullet("Aperture Range", "Set the lens's Widest Aperture (f/1.4 through f/64) and Narrowest Aperture so the Camera Exposure tab only offers stops physically available on that lens.")
      drawBullet("Half-Stop Click Detents", "Enable 'Supports Half-Stop (1/2 EV) Click Detents' for mechanical lenses (such as Hasselblad V-system Carl Zeiss lenses) that feature 1/2-stop aperture clicks when shooting 21-Step wedges.")
      // 3. THREE-TAB WORKSPACE
      drawSectionHeading("3. Dataset Workspace (Parameters, Camera Exposure & Data)")
      
      drawSubHeading("A. Parameters Tab")
      drawParagraph("Record roll metadata (Dataset Label, Roll/Strip No., Test Date), choose 11-Step (1 Stop / 0.30 log E) or 21-Step (1/2 Stop / 0.15 log E), select Film Stock (which pre-fills Box ISO into Tested EI), Developer, Development Time (minutes : seconds pickers), Solution Temperature, Agitation Protocol, and the Project Enlarger Target (Diffusion C.I. 0.56 or Condenser C.I. 0.45).")
      
      drawSubHeading("B. Camera Exposure Tab & Printing the Step-Wedge Cheat Sheet")
      drawParagraph("Select your Lens Profile, enter your Metered Zone V (18% grey card) Aperture and Shutter Speed, set the Slowest and Fastest Allowed Shutter Speeds for the test (to prevent reciprocity failure or flash-sync issues), and choose the number of lens-cap-on Base + Fog blank frames.")
      drawBullet("Print Step Wedge… (⌃⌘P)", "Prints a darkroom cheat sheet listing every frame number, EV/Zone target, aperture, shutter speed, and agitation protocol, with a blank Density column ready for your densitometer log.")
      
      drawSubHeading("C. Dataset Data Tab")
      drawParagraph("Enter your unexposed film Base + Fog (D-min) reading in the very first row, then press Return to advance automatically down through Step 11/21 (Zone 0) to Step 1 (Zone X). Net Density (Raw D minus Base + Fog) and the H&D curve update live as you type.")
      
      // 4. SENSITOMETRIC METRICS & DIAGNOSTICS
      drawSectionHeading("4. Reading the H&D Curve & Diagnostics Bar")
      drawBullet("Effective Exposure Index (EI)", "Calculated from Zone I net density (log E 0.30). Target is 0.10 net density above Base + Fog; every 0.12 density delta corresponds to ~1 full stop of film speed.")
      drawBullet("Kodak Contrast Index (C.I.)", "Solved via the Kodak SE-1 concentric-arc method (0.2 and 2.2 log E radii centered on Base + Fog). Target ~0.56 for diffusion enlargers and ~0.45 for condenser enlargers.")
      drawBullet("Ilford Average Gradient (Ḡ)", "Measured across a 1.50 log E span starting at 0.10 net density above Base + Fog.")
      drawBullet("Gamma (γ) & Zone Ḡ", "Straight-line slope (γ) across log E 0.75–2.25 and overall Zone I–VIII contrast gradient.")
      drawBullet("Multi-Test Time / C.I. Solver", "Check two or more datasets with different development times in the Project Sidebar to fit a logarithmic Time vs. C.I. curve and compute the exact development time (mm:ss) needed to hit your target Contrast Index.")
      
      // 5. PRINTING & SAVING PDFS
      drawSectionHeading("5. Printing & Saving PDFs")
      drawParagraph("Use File → Print Plotted Sheet… (⌘P) to print the full US Letter sensitometric graph sheet (or choose Save as PDF inside the macOS Print dialog). Use File → Print Blank Graph Paper… (⌥⌘P) to print unplotted graph paper with 0.02-unit graduations and A–E bottom scales for manual darkroom plotting.")
      // 6. APPENDIX: GUIDE TO THE A–E BOTTOM SCALES
      drawSectionHeading("6. Reference: Understanding the A–E Bottom log E Scales")
      drawParagraph("Standard Kodak Curve Plotting Graph Paper includes five horizontal reference scales (A through E) directly beneath the 0.0 to 3.0 log E axis so step readings from different sensitometers and darkroom calculators can be aligned without manual conversion:")
      drawBullet("Scale A (Steps 21 to 1 — 0.15 log E / step)", "Matches a standard 21-step transmission step tablet where each step represents 1/2 stop (0.15 log E) across a 3.00 log E (10-stop) range.")
      drawBullet("Scale B (Steps 11 to 1 — 0.30 log E / step)", "Matches an 11-step transmission step tablet or full-stop Zone System camera test (Zones 0 through X) where each step equals 1 full stop (0.30 log E).")
      drawBullet("Scale C (Steps 19 to A — 0.10 log E / step)", "Matches the Kodak Projection Print Scale, a circular pie-wedge test print calculator with 0.10 log E (1/3-stop) steps. The letters A (3.00 log E), M (middle reference), and B (highlight reference) align print test sectors directly with your negative's density curve.")
      drawBullet("Scale D (Steps 10 to 1 — 0.20 log E / step)", "Matches a 10-step sensitometric wedge spaced at 0.20 log E (2/3-stop) per step from 1.20 to 3.00 log E.")
      drawBullet("Scale E (Steps 8 to 1 — 0.30 log E / step)", "Matches an 8-step sensitometric wedge spaced at 0.30 log E (1 full stop) per step across the upper 2.10 log E (0.90 to 3.00 log E) exposure range.")
      
      // 7. APPENDIX: DARKROOM TESTING BEST PRACTICES & CURVE INTERPRETATION
      drawSectionHeading("7. Darkroom Calibration Best Practices & Curve Shapes")
      drawSubHeading("Shooting an Accurate In-Camera Step Wedge")
      drawBullet("Eliminate Flare & Texture", "Fill the frame with an evenly lit 18% grey card in shade or overcast light, set the lens focus to infinity so card texture blurs out, and always use a lens hood to prevent internal flare from inflating shadow densities (Zones I–III).")
      drawBullet("Avoid Reciprocity & Shutter Extremes", "Constrain your test shutter speeds (e.g., 1/4s to 1/250s) using the Test Shutter Limits on the Camera Exposure tab so long exposures do not under-expose due to reciprocity failure.")
      drawBullet("Repeatable Processing", "Keep developer temperature within ±0.2°C and follow the exact same agitation cadence across all N, N-1, and N+1 test strips so the Time / C.I. solver produces a reliable development curve.")
      
      drawSubHeading("Interpreting Toe, Shoulder & N-System Contrast")
      drawBullet("Toe Shape (Shadow Separation)", "Traditional cubic-grain films (e.g., Ilford FP4 Plus, Kodak Tri-X) exhibit a long, sweeping toe that compresses deep shadows gently, while tabular-grain films (e.g., T-Max, Delta) transition sharply from Base + Fog into a long straight line.")
      drawBullet("Shoulder Shape (Highlight Protection)", "A compensating shoulder (slope < 0.65 × Zone Ḡ) gradually flattens above Zone VIII, preventing specular highlights from blocking up in high-contrast sunlight.")
      drawBullet("N-System Contraction & Expansion", "If your scene brightness range exceeds 7 stops (high contrast), reduce development time by ~15–20% (N-1, targeting C.I. ~0.45–0.48). For flat overcast scenes (5 stops or less), extend development time by ~20–25% (N+1, targeting C.I. ~0.62–0.65).")
      
      endPage()
      context.closePDF()
      return data as Data
  }
}
