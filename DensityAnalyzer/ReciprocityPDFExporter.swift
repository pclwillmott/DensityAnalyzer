// -----------------------------------------------------------------------------
// ReciprocityPDFExporter.swift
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
//   27/12/2026  Paul Willmott - ReciprocityPDFExporter.swift created for
//                               printable camera-bag reciprocity cheat sheets
//   27/12/2026  Paul Willmott - Adjusted row spacing to fit all 19 rows
//                               (1/2s through 10m) cleanly on US Letter
// -----------------------------------------------------------------------------

import AppKit

enum ReciprocityPDFExporter {
  @MainActor
  static func printCheatSheet(
    filmName: String,
    model: ReciprocityModel,
    rows: [ReciprocityRow]
  ) {
    let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
    printInfo.paperSize = NSSize(width: 612, height: 792) // US Letter
    printInfo.topMargin = 0
    printInfo.bottomMargin = 0
    printInfo.leftMargin = 0
    printInfo.rightMargin = 0
    printInfo.horizontalPagination = .fit
    printInfo.verticalPagination = .fit

    let printableView = PrintableReciprocityView(filmName: filmName, model: model, rows: rows)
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
    filmName: String,
    model: ReciprocityModel,
    rows: [ReciprocityRow]
  ) {
    let margin: CGFloat = 54
    let contentWidth = pageRect.width - (margin * 2)
    var y: CGFloat = 46

    let titleAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.boldSystemFont(ofSize: 16),
      .foregroundColor: NSColor.black
    ]
    "Reciprocity Failure Cheat Sheet — \(filmName)".draw(
      at: CGPoint(x: margin, y: y),
      withAttributes: titleAttrs
    )
    y += 22

    let subAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 10, weight: .medium),
      .foregroundColor: NSColor.darkGray
    ]
    model.formulaSummary.draw(
      in: CGRect(x: margin, y: y, width: contentWidth, height: 16),
      withAttributes: subAttrs
    )
    y += 22

    let colMetered:   (x: CGFloat, w: CGFloat) = (margin,       110)
    let colCorrected: (x: CGFloat, w: CGFloat) = (margin + 120, 115)
    let colEV:        (x: CGFloat, w: CGFloat) = (margin + 245, 95)
    let colNotes:     (x: CGFloat, w: CGFloat) = (margin + 350, contentWidth - 350)

    let headerAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.monospacedSystemFont(ofSize: 9, weight: .bold),
      .foregroundColor: NSColor.darkGray
    ]

    let headers: [(String, (x: CGFloat, w: CGFloat))] = [
      ("METERED (Tm)", colMetered),
      ("CORRECTED (Tc)", colCorrected),
      ("STOP GAIN", colEV),
      ("FIELD & DARKROOM NOTES", colNotes)
    ]

    for (label, col) in headers {
      label.draw(at: CGPoint(x: col.x, y: y), withAttributes: headerAttrs)
    }
    y += 14

    context.setStrokeColor(NSColor.black.cgColor)
    context.setLineWidth(1.0)
    context.move(to: CGPoint(x: margin, y: y))
    context.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
    context.strokePath()
    y += 7

    let rowSpacing: CGFloat = rows.count > 16 ? 20.5 : 23.0
    for (idx, row) in rows.enumerated() {
      let isAdjusted = row.evGainText != "0 EV"

      if idx % 2 == 1 {
        context.setFillColor(NSColor.systemGray.withAlphaComponent(0.08).cgColor)
        context.fill(CGRect(x: margin - 4, y: y - 2.5, width: contentWidth + 8, height: rowSpacing - 2))
      }

      let regularMono: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 9.5, weight: .regular),
        .foregroundColor: NSColor.black
      ]
      let boldMono: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 9.5, weight: isAdjusted ? .bold : .regular),
        .foregroundColor: NSColor.black
      ]
      let noteAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 9.0),
        .foregroundColor: NSColor.darkGray
      ]

      row.meteredLabel.draw(in: CGRect(x: colMetered.x, y: y, width: colMetered.w, height: 15), withAttributes: regularMono)
      row.correctedLabel.draw(in: CGRect(x: colCorrected.x, y: y, width: colCorrected.w, height: 15), withAttributes: boldMono)
      row.evGainText.draw(in: CGRect(x: colEV.x, y: y, width: colEV.w, height: 15), withAttributes: regularMono)
      row.note.draw(in: CGRect(x: colNotes.x, y: y, width: colNotes.w, height: 15), withAttributes: noteAttrs)

      y += rowSpacing
    }

    y += 10
    context.setStrokeColor(NSColor.gray.cgColor)
    context.setLineWidth(0.75)
    context.move(to: CGPoint(x: margin, y: y))
    context.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
    context.strokePath()
    y += 9

    let footerAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 8.5),
      .foregroundColor: NSColor.darkGray
    ]
    let footerNote = "Note: Long exposures increase negative contrast because shadows suffer greater reciprocity loss than highlights. For exposures ≥ 60s, consider reducing development time by 10–15% (N-1)."
    (footerNote as NSString).draw(
      with: CGRect(x: margin, y: y, width: contentWidth, height: 42),
      options: [.usesLineFragmentOrigin, .usesFontLeading],
      attributes: footerAttrs,
      context: nil
    )
  }
}

private final class PrintableReciprocityView: NSView {
  let filmName: String
  let model: ReciprocityModel
  let rows: [ReciprocityRow]

  init(filmName: String, model: ReciprocityModel, rows: [ReciprocityRow]) {
    self.filmName = filmName
    self.model = model
    self.rows = rows
    super.init(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    guard let context = NSGraphicsContext.current?.cgContext else { return }
    ReciprocityPDFExporter.drawSheet(in: context, pageRect: bounds, filmName: filmName, model: model, rows: rows)
  }
}
