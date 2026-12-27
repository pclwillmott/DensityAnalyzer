// -----------------------------------------------------------------------------
// StepWedgePDFExporter.swift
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
//     24/12/2026  Paul Willmott - StepWedgePDFExporter.swift created
// -----------------------------------------------------------------------------

import AppKit
import PDFKit
import UniformTypeIdentifiers

enum StepWedgePDFExporter {
    @MainActor
    static func printSheet(
        steps: [ExposureStep],
        metadata: RollMetadata,
        lensName: String,
        title: String = "35mm / Medium Format Step-Wedge Cheat Sheet"
    ) {
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.paperSize = NSSize(width: 612, height: 792)
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .fit
        
        let printableView = PrintableSheetView(steps: steps, metadata: metadata, lensName: lensName, title: title)
        let operation = NSPrintOperation(view: printableView, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            operation.run()
        }
    }
  fileprivate static func drawSheet(
      in context: CGContext,
      pageRect: CGRect,
      steps: [ExposureStep],
      metadata: RollMetadata,
      lensName: String,
      title: String
  ) {
      let margin: CGFloat = 48
      let contentWidth = pageRect.width - (margin * 2)
      var y: CGFloat = 40
      
      let titleAttrs: [NSAttributedString.Key: Any] = [
          .font: NSFont.boldSystemFont(ofSize: 15),
          .foregroundColor: NSColor.black
      ]
      title.draw(at: CGPoint(x: margin, y: y), withAttributes: titleAttrs)
      y += 20
      
      let subAttrs: [NSAttributedString.Key: Any] = [
          .font: NSFont.systemFont(ofSize: 9.5, weight: .medium),
          .foregroundColor: NSColor.darkGray
      ]
      
      let line1 = lensName.isEmpty
          ? "Date: \(metadata.formattedDate)"
          : "Lens: \(lensName)  •  Date: \(metadata.formattedDate)"
      line1.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
      y += 14
      
      metadata.formattedSummary.draw(
          in: CGRect(x: margin, y: y, width: contentWidth, height: 14),
          withAttributes: subAttrs
      )
      y += 14
      
      "Agitation: \(metadata.agitation.fullDescription)".draw(
          in: CGRect(x: margin, y: y, width: contentWidth, height: 14),
          withAttributes: subAttrs
      )
      y += 22
      
      let colFrame:    (x: CGFloat, w: CGFloat) = (margin,       42)
      let colZone:     (x: CGFloat, w: CGFloat) = (margin + 46,  104)
      let colAperture: (x: CGFloat, w: CGFloat) = (margin + 154, 56)
      let colShutter:  (x: CGFloat, w: CGFloat) = (margin + 214, 76)
      let colNotes:    (x: CGFloat, w: CGFloat) = (margin + 296, 160)
      let colDensity:  (x: CGFloat, w: CGFloat) = (margin + 462, 54)
      
      let headerAttrs: [NSAttributedString.Key: Any] = [
          .font: NSFont.monospacedSystemFont(ofSize: 8.5, weight: .bold),
          .foregroundColor: NSColor.darkGray
      ]
      
      let headers: [(String, (x: CGFloat, w: CGFloat))] = [
          ("FRAME", colFrame),
          ("EV / ZONE", colZone),
          ("APERTURE", colAperture),
          ("SHUTTER", colShutter),
          ("NOTES", colNotes),
          ("DENSITY", colDensity)
      ]
      
      for (label, col) in headers {
          label.draw(at: CGPoint(x: col.x, y: y), withAttributes: headerAttrs)
      }
      y += 14
      
      context.setStrokeColor(NSColor.gray.cgColor)
      context.setLineWidth(1.0)
      context.move(to: CGPoint(x: margin, y: y))
      context.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
      context.strokePath()
      y += 8
      
      let truncatingStyle = NSMutableParagraphStyle()
      truncatingStyle.lineBreakMode = .byTruncatingTail
      
      let rowSpacing: CGFloat = steps.count > 14 ? 17.5 : 22.0
      let fontSize: CGFloat = steps.count > 14 ? 8.5 : 9.5
      
      for step in steps {
          let isZoneV = step.ev == 0
          
          let monoAttrs: [NSAttributedString.Key: Any] = [
              .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: isZoneV ? .bold : .regular),
              .foregroundColor: NSColor.black,
              .paragraphStyle: truncatingStyle
          ]
          
          let noteAttrs: [NSAttributedString.Key: Any] = [
              .font: NSFont.systemFont(ofSize: fontSize, weight: isZoneV ? .semibold : .regular),
              .foregroundColor: NSColor.black,
              .paragraphStyle: truncatingStyle
          ]
          
          if isZoneV {
              context.setFillColor(NSColor.systemGray.withAlphaComponent(0.15).cgColor)
              context.fill(CGRect(x: margin - 4, y: y - 2.5, width: contentWidth + 8, height: rowSpacing - 2))
          }
          
          step.frame.draw(in: CGRect(x: colFrame.x, y: y, width: colFrame.w, height: 15), withAttributes: monoAttrs)
          step.evDisplay.draw(in: CGRect(x: colZone.x, y: y, width: colZone.w, height: 15), withAttributes: monoAttrs)
          step.aperture.draw(in: CGRect(x: colAperture.x, y: y, width: colAperture.w, height: 15), withAttributes: monoAttrs)
          step.shutterSpeed.draw(in: CGRect(x: colShutter.x, y: y, width: colShutter.w, height: 15), withAttributes: monoAttrs)
          step.note.draw(in: CGRect(x: colNotes.x, y: y, width: colNotes.w, height: 15), withAttributes: noteAttrs)
          "________".draw(in: CGRect(x: colDensity.x, y: y, width: colDensity.w, height: 15), withAttributes: monoAttrs)
          
          y += rowSpacing
      }
  }
}

private final class PrintableSheetView: NSView {
  let steps: [ExposureStep]
  let metadata: RollMetadata
  let lensName: String
  let title: String
  
  init(steps: [ExposureStep], metadata: RollMetadata, lensName: String, title: String) {
      self.steps = steps
      self.metadata = metadata
      self.lensName = lensName
      self.title = title
      super.init(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
  }
  
  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }
  
  override var isFlipped: Bool { true }
  
  override func draw(_ dirtyRect: NSRect) {
      guard let context = NSGraphicsContext.current?.cgContext else { return }
      StepWedgePDFExporter.drawSheet(in: context, pageRect: bounds, steps: steps, metadata: metadata, lensName: lensName, title: title)
  }
}
