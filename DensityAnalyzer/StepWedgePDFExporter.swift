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
//   24/12/2026  Paul Willmott - StepWedgePDFExporter.swift created
//   27/12/2026  Paul Willmott - Widened Shutter column for reciprocity values,
//                               highlighted clamped steps & 2-space indentation
//   28/12/2026  Paul Willmott - Simplified title to Step-Wedge Control Sheet,
//                               placed Date on separate line above Lens, and
//                               replaced Notes column with Shot checkbox column
//   28/12/2026  Paul Willmott - Truncated long custom sheet titles cleanly to
//                               fit page width
//   30/12/2026  Paul Willmott - Placed Film Batch Number and Film Expiry Date on
//                               separate lines in Step-Wedge Control Sheet header
// -----------------------------------------------------------------------------

import AppKit
import PDFKit
import UniformTypeIdentifiers

enum StepWedgePDFExporter {
  @MainActor
  static func printSheet(
    steps: [ExposureStep],
    filmStock: String,
    boxISO: Int,
    filmBatchNumber: String = "",
    filmExpiryDate: String = "",
    lensName: String,
    title: String = "Step-Wedge Control Sheet"
  ) {
    let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
    printInfo.paperSize = NSSize(width: 612, height: 792)
    printInfo.topMargin = 0
    printInfo.bottomMargin = 0
    printInfo.leftMargin = 0
    printInfo.rightMargin = 0
    printInfo.horizontalPagination = .fit
    printInfo.verticalPagination = .fit

    let printableView = PrintableSheetView(
      steps: steps,
      filmStock: filmStock,
      boxISO: boxISO,
      filmBatchNumber: filmBatchNumber,
      filmExpiryDate: filmExpiryDate,
      lensName: lensName,
      title: title
    )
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
    filmStock: String,
    boxISO: Int,
    filmBatchNumber: String,
    filmExpiryDate: String,
    lensName: String,
    title: String
  ) {
    let margin: CGFloat = 48
    let contentWidth = pageRect.width - (margin * 2)
    var y: CGFloat = 42

    let titleStyle = NSMutableParagraphStyle()
    titleStyle.lineBreakMode = .byTruncatingTail
    let titleAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.boldSystemFont(ofSize: 16),
      .foregroundColor: NSColor.black,
      .paragraphStyle: titleStyle
    ]
    title.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 22), withAttributes: titleAttrs)
    y += 22

    let subAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 9.5, weight: .medium),
      .foregroundColor: NSColor.darkGray
    ]

    let dateStr = Calendar.current.startOfDay(for: Date.now).formatted(date: .abbreviated, time: .omitted)
    "Date: \(dateStr)".draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
    y += 14

    if !lensName.isEmpty {
      "Lens: \(lensName)".draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
      y += 14
    }

    let filmLine = filmStock.isEmpty ? "Box ISO \(boxISO)" : "Film: \(filmStock) (ISO \(boxISO))"
    filmLine.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
    y += 14

    if !filmBatchNumber.isEmpty {
      "Batch: \(filmBatchNumber)".draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
      y += 14
    }

    if !filmExpiryDate.isEmpty {
      "Expiry: \(filmExpiryDate)".draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 14), withAttributes: subAttrs)
      y += 14
    }

    y += 8

    let colFrame:    (x: CGFloat, w: CGFloat) = (margin,       46)
    let colZone:     (x: CGFloat, w: CGFloat) = (margin + 54,  112)
    let colAperture: (x: CGFloat, w: CGFloat) = (margin + 174, 62)
    let colShutter:  (x: CGFloat, w: CGFloat) = (margin + 244, 118)
    let colShot:     (x: CGFloat, w: CGFloat) = (margin + 370, 52)
    let colDensity:  (x: CGFloat, w: CGFloat) = (margin + 434, 82)

    let headerAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.monospacedSystemFont(ofSize: 8.5, weight: .bold),
      .foregroundColor: NSColor.darkGray
    ]

    let headers: [(String, (x: CGFloat, w: CGFloat))] = [
      ("FRAME", colFrame),
      ("EV / ZONE", colZone),
      ("APERTURE", colAperture),
      ("SHUTTER", colShutter),
      ("SHOT", colShot),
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

    let rowSpacing: CGFloat = steps.count > 14 ? 18.0 : 22.0
    let fontSize: CGFloat = steps.count > 14 ? 8.5 : 9.5

    for step in steps {
      let isZoneV = step.ev == 0
      let textColor: NSColor = step.isClamped ? .systemOrange : .black

      let monoAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: isZoneV ? .bold : .regular),
        .foregroundColor: textColor,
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

      let boxSize: CGFloat = steps.count > 14 ? 9.5 : 10.5
      let checkRect = CGRect(
        x: colShot.x + 8,
        y: y + 0.5,
        width: boxSize,
        height: boxSize
      )
      context.setStrokeColor(NSColor.black.cgColor)
      context.setLineWidth(0.9)
      context.stroke(checkRect)

      "__________".draw(in: CGRect(x: colDensity.x, y: y, width: colDensity.w, height: 15), withAttributes: monoAttrs)

      y += rowSpacing
    }
  }
}

private final class PrintableSheetView: NSView {
  let steps: [ExposureStep]
  let filmStock: String
  let boxISO: Int
  let filmBatchNumber: String
  let filmExpiryDate: String
  let lensName: String
  let title: String

  init(
    steps: [ExposureStep],
    filmStock: String,
    boxISO: Int,
    filmBatchNumber: String,
    filmExpiryDate: String,
    lensName: String,
    title: String
  ) {
    self.steps = steps
    self.filmStock = filmStock
    self.boxISO = boxISO
    self.filmBatchNumber = filmBatchNumber
    self.filmExpiryDate = filmExpiryDate
    self.lensName = lensName
    self.title = title
    super.init(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    guard let context = NSGraphicsContext.current?.cgContext else { return }
    StepWedgePDFExporter.drawSheet(
      in: context,
      pageRect: bounds,
      steps: steps,
      filmStock: filmStock,
      boxISO: boxISO,
      filmBatchNumber: filmBatchNumber,
      filmExpiryDate: filmExpiryDate,
      lensName: lensName,
      title: title
    )
  }
}
