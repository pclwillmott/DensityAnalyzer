// -----------------------------------------------------------------------------
// GraphPaperCanvas.swift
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
//   24/12/2026  Paul Willmott - GraphPaperCanvas.swift created
//   27/12/2026  Paul Willmott - Added ISO 6 point m/n overlay for ISO Speed
//                               task & converted to 2-space indentation
//   28/12/2026  Paul Willmott - Shared overlayCurveColors palette with sidebar
//                               & drew solid color swatch in overlay legend
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

/// SwiftUI wrapper around the cached vector Curve Plotting Graph Paper view
struct GraphPaperCanvas: NSViewRepresentable {
  let rows: [ZoneDensityRow]
  let analysis: CurveAnalysisResult
  let metadata: RollMetadata
  var pinnedCurves: [PinnedCurveTest] = []
  var calibrationTask: CalibrationTask = .kodakContrastIndex
  let showBlankPaperOnly: Bool

  func makeNSView(context: Context) -> CurveGraphPaperNSView {
    CurveGraphPaperNSView(
      rows: rows,
      analysis: analysis,
      metadata: metadata,
      pinnedCurves: pinnedCurves,
      calibrationTask: calibrationTask,
      blankOnly: showBlankPaperOnly
    )
  }

  func updateNSView(_ nsView: CurveGraphPaperNSView, context: Context) {
    let rowsChanged = nsView.rows.count != rows.count || zip(nsView.rows, rows).contains {
      $0.rawDensity != $1.rawDensity || $0.netDensity != $1.netDensity
    }
    let pinsChanged = nsView.pinnedCurves != pinnedCurves
    let taskChanged = nsView.calibrationTask != calibrationTask
    let metaChanged = nsView.metadata != metadata || nsView.blankOnly != showBlankPaperOnly
    let baseChanged = nsView.analysis.basePlusFog != analysis.basePlusFog
      || nsView.analysis.recommendedEI != analysis.recommendedEI
      || nsView.analysis.contrastIndexData?.contrastIndex != analysis.contrastIndexData?.contrastIndex
      || nsView.analysis.ilfordGBar != analysis.ilfordGBar
      || nsView.analysis.isoPointData?.deltaD != analysis.isoPointData?.deltaD
      || nsView.analysis.gammaData?.gamma != analysis.gammaData?.gamma
      || nsView.analysis.averageGradient != analysis.averageGradient
      || nsView.analysis.densityRange != analysis.densityRange
      || nsView.analysis.dMaxNet != analysis.dMaxNet

    guard rowsChanged || pinsChanged || taskChanged || metaChanged || baseChanged else { return }

    nsView.rows = rows
    nsView.analysis = analysis
    nsView.metadata = metadata
    nsView.pinnedCurves = pinnedCurves
    nsView.calibrationTask = calibrationTask
    nsView.blankOnly = showBlankPaperOnly
    nsView.needsDisplay = true
  }
}

/// High-speed Curve Plotting Graph Paper renderer (caches static grid on screen, full vector on print/PDF)
final class CurveGraphPaperNSView: NSView {
  static let overlayPalette: [NSColor] = [.systemTeal, .systemPurple, .systemOrange]

  var rows: [ZoneDensityRow]
  var analysis: CurveAnalysisResult
  var metadata: RollMetadata
  var pinnedCurves: [PinnedCurveTest]
  var calibrationTask: CalibrationTask
  var blankOnly: Bool

  private var cachedGridImage: CGImage?
  private var cachedGridSize: CGSize = .zero

  init(
    rows: [ZoneDensityRow],
    analysis: CurveAnalysisResult,
    metadata: RollMetadata,
    pinnedCurves: [PinnedCurveTest] = [],
    calibrationTask: CalibrationTask = .kodakContrastIndex,
    blankOnly: Bool = false
  ) {
    self.rows = rows
    self.analysis = analysis
    self.metadata = metadata
    self.pinnedCurves = pinnedCurves
    self.calibrationTask = calibrationTask
    self.blankOnly = blankOnly
    super.init(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    guard let nsCtx = NSGraphicsContext.current else { return }
    let ctx = nsCtx.cgContext

    let leftMargin: CGFloat = 46
    let rightMargin: CGFloat = 46
    let topMargin: CGFloat = 66
    let bottomScaleHeight: CGFloat = 86

    let gridRect = CGRect(
      x: leftMargin,
      y: topMargin,
      width: bounds.width - leftMargin - rightMargin,
      height: bounds.height - topMargin - bottomScaleHeight
    )

    if nsCtx.isDrawingToScreen {
      if cachedGridImage == nil || cachedGridSize != bounds.size {
        cachedGridImage = renderStaticGridImage(size: bounds.size, gridRect: gridRect)
        cachedGridSize = bounds.size
      }

      if let bgImage = cachedGridImage {
        ctx.saveGState()
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1.0, y: -1.0)
        ctx.draw(bgImage, in: bounds)
        ctx.restoreGState()
      }
    } else {
      NSColor.white.setFill()
      bounds.fill()
      drawGridAndAxes(in: ctx, gridRect: gridRect)
      drawBottomScalesABCDE(in: ctx, gridRect: gridRect)
    }

    drawHeader(in: bounds, gridRect: gridRect)

    if !blankOnly {
      drawPlottedCurveAndCI(in: ctx, gridRect: gridRect)
    }
  }
  private func renderStaticGridImage(size: CGSize, gridRect: CGRect) -> CGImage? {
    let scale: CGFloat = 2.0
    let w = max(1, Int(size.width * scale))
    let h = max(1, Int(size.height * scale))

    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let offscreen = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { return nil }

    offscreen.translateBy(x: 0, y: CGFloat(h))
    offscreen.scaleBy(x: scale, y: -scale)

    let nsOffscreen = NSGraphicsContext(cgContext: offscreen, flipped: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsOffscreen

    offscreen.setFillColor(NSColor.white.cgColor)
    offscreen.fill(CGRect(origin: .zero, size: size))

    drawGridAndAxes(in: offscreen, gridRect: gridRect)
    drawBottomScalesABCDE(in: offscreen, gridRect: gridRect)

    NSGraphicsContext.restoreGraphicsState()
    return offscreen.makeImage()
  }

  private func drawHeader(in rect: CGRect, gridRect: CGRect) {
    let titleAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
      .foregroundColor: NSColor.black
    ]
    let labelAttrs: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(ofSize: 9.5),
      .foregroundColor: NSColor.black
    ]

    let title = "Curve Plotting Graph Paper"
    let titleSize = title.size(withAttributes: titleAttrs)
    title.draw(at: CGPoint(x: (rect.width - titleSize.width) / 2, y: 10), withAttributes: titleAttrs)

    let noText = blankOnly || metadata.rollNumber.isEmpty ? "No. ____________" : "No. \(metadata.rollNumber)"
    noText.draw(at: CGPoint(x: gridRect.minX, y: 12), withAttributes: labelAttrs)

    let dateText = blankOnly ? "Date ____________" : "Date \(metadata.formattedDate)"
    let dateSize = dateText.size(withAttributes: labelAttrs)
    dateText.draw(at: CGPoint(x: gridRect.maxX - dateSize.width, y: 12), withAttributes: labelAttrs)

    if !blankOnly && !metadata.filmStock.isEmpty {
      let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 8.2, weight: .medium),
        .foregroundColor: NSColor.darkGray
      ]
      let summary = metadata.formattedSummary
      let subSize = summary.size(withAttributes: subAttrs)
      summary.draw(at: CGPoint(x: (rect.width - subSize.width) / 2, y: 28), withAttributes: subAttrs)

      let agAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 7.6, weight: .regular),
        .foregroundColor: NSColor.darkGray
      ]
      let agText = "Agitation: \(metadata.agitation.fullDescription)"
      let agSize = agText.size(withAttributes: agAttrs)
      agText.draw(at: CGPoint(x: (rect.width - agSize.width) / 2, y: 40), withAttributes: agAttrs)
    }
  }

  private func drawGridAndAxes(in ctx: CGContext, gridRect: CGRect) {
    let maxD: CGFloat = 3.8
    let maxLogE: CGFloat = 3.0

    ctx.setStrokeColor(NSColor.black.cgColor)
    ctx.setLineWidth(0.9)
    ctx.stroke(gridRect)

    let axisFont = NSFont.monospacedSystemFont(ofSize: 7.5, weight: .regular)
    let axisAttrs: [NSAttributedString.Key: Any] = [.font: axisFont, .foregroundColor: NSColor.black]

    // 1. Y-Axis: 0.0 to 3.8 in 0.02 D increments (10 ticks per 0.2 D, larger tick at 5th = 0.1 D)
    let totalMinorY = 190
    for m in 0...totalMinorY {
      let d = CGFloat(m) * 0.02
      let y = gridRect.maxY - (d / maxD) * gridRect.height

      if m % 10 == 0 {
        let isWholeUnit = (m % 50 == 0)
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(isWholeUnit ? 0.85 : 0.70).cgColor)
        ctx.setLineWidth(isWholeUnit ? 0.8 : 0.5)
        ctx.move(to: CGPoint(x: gridRect.minX, y: y))
        ctx.addLine(to: CGPoint(x: gridRect.maxX, y: y))
        ctx.strokePath()

        let label = String(format: "%.1f", d)
        label.draw(at: CGPoint(x: gridRect.minX - 21, y: y - 4.5), withAttributes: axisAttrs)
        label.draw(at: CGPoint(x: gridRect.maxX + 6, y: y - 4.5), withAttributes: axisAttrs)
      } else {
        let isFifth = (m % 5 == 0)
        let tickHalf: CGFloat = isFifth ? 3.8 : 2.1
        let borderInward: CGFloat = isFifth ? 4.8 : 2.8

        ctx.setStrokeColor(NSColor.black.withAlphaComponent(isFifth ? 0.85 : 0.65).cgColor)
        ctx.setLineWidth(isFifth ? 0.55 : 0.4)

        ctx.move(to: CGPoint(x: gridRect.minX, y: y))
        ctx.addLine(to: CGPoint(x: gridRect.minX + borderInward, y: y))
        ctx.move(to: CGPoint(x: gridRect.maxX - borderInward, y: y))
        ctx.addLine(to: CGPoint(x: gridRect.maxX, y: y))

        for col in 1..<10 {
          let colX = gridRect.minX + (CGFloat(col) / 10.0) * gridRect.width
          ctx.move(to: CGPoint(x: colX - tickHalf, y: y))
          ctx.addLine(to: CGPoint(x: colX + tickHalf, y: y))
        }
        ctx.strokePath()
      }
    }

    // 2. X-Axis: 0.0 to 3.0 in 0.02 log E increments (15 ticks per 0.3 log E, larger ticks at 5, 10, 15)
    let totalMinorX = 150
    for m in 0...totalMinorX {
      let logE = CGFloat(m) * 0.02
      let x = gridRect.minX + (logE / maxLogE) * gridRect.width
      let mod15 = m % 15

      if mod15 == 0 {
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.8).cgColor)
        ctx.setLineWidth(0.65)
        ctx.move(to: CGPoint(x: x, y: gridRect.minY))
        ctx.addLine(to: CGPoint(x: x, y: gridRect.maxY))
        ctx.strokePath()
      } else {
        let isFifthOrTenth = (mod15 == 5 || mod15 == 10)
        let tickHalf: CGFloat = isFifthOrTenth ? 3.8 : 2.1
        let borderInward: CGFloat = isFifthOrTenth ? 4.8 : 2.8

        ctx.setStrokeColor(NSColor.black.withAlphaComponent(isFifthOrTenth ? 0.85 : 0.65).cgColor)
        ctx.setLineWidth(isFifthOrTenth ? 0.55 : 0.4)

        ctx.move(to: CGPoint(x: x, y: gridRect.minY))
        ctx.addLine(to: CGPoint(x: x, y: gridRect.minY + borderInward))
        ctx.move(to: CGPoint(x: x, y: gridRect.maxY - borderInward))
        ctx.addLine(to: CGPoint(x: x, y: gridRect.maxY))

        for wholeD in [1.0, 2.0, 3.0] as [CGFloat] {
          let rowY = gridRect.maxY - (wholeD / maxD) * gridRect.height
          ctx.move(to: CGPoint(x: x, y: rowY - tickHalf))
          ctx.addLine(to: CGPoint(x: x, y: rowY + tickHalf))
        }
        ctx.strokePath()
      }
    }

    // 3. All 21 Step-Wedge Vertical Grid Lines (every 0.15 log E) & Top Numbers (21 -> 1)
    for stepIdx in 0...20 {
      let logE = CGFloat(stepIdx) * 0.15
      let x = gridRect.minX + (logE / maxLogE) * gridRect.width
      let isOddHalfStep = (stepIdx % 2 == 1)

      if isOddHalfStep {
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.65).cgColor)
        ctx.setLineWidth(0.5)
        ctx.move(to: CGPoint(x: x, y: gridRect.minY))
        ctx.addLine(to: CGPoint(x: x, y: gridRect.maxY))
        ctx.strokePath()
      }

      let topNum = "\(21 - stepIdx)"
      let numSize = topNum.size(withAttributes: axisAttrs)
      var drawX = x - (numSize.width / 2.0)
      if stepIdx == 0 { drawX = max(gridRect.minX - 2.0, drawX) }
      if stepIdx == 20 { drawX = min(gridRect.maxX - numSize.width + 2.0, drawX) }
      topNum.draw(at: CGPoint(x: drawX, y: gridRect.minY - 12), withAttributes: axisAttrs)
    }
  }
  private func drawBottomScalesABCDE(in ctx: CGContext, gridRect: CGRect) {
    let rowHeight: CGFloat = 11.5
    let startY = gridRect.maxY + 2
    let font = NSFont.monospacedSystemFont(ofSize: 7.2, weight: .regular)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]

    func drawCentered(_ text: String, atLogE logE: CGFloat, y: CGFloat, clampToBox: Bool = true) {
      let size = text.size(withAttributes: attrs)
      let rawX = gridRect.minX + (logE / 3.0) * gridRect.width - (size.width / 2.0)
      let drawX: CGFloat
      if clampToBox {
        drawX = min(gridRect.maxX - size.width - 1.5, max(gridRect.minX + 1.5, rawX))
      } else {
        drawX = rawX
      }
      text.draw(at: CGPoint(x: drawX, y: y), withAttributes: attrs)
    }

    let rowLabels = ["A", "B", "C", "D", "E"]
    ctx.setStrokeColor(NSColor.black.cgColor)
    ctx.setLineWidth(0.6)

    for (idx, letter) in rowLabels.enumerated() {
      let y = startY + CGFloat(idx) * rowHeight
      letter.draw(at: CGPoint(x: gridRect.minX - 18, y: y + 1.5), withAttributes: attrs)
      ctx.stroke(CGRect(x: gridRect.minX, y: y, width: gridRect.width, height: rowHeight))
    }

    // Row A: 21-Step Wedge (0.15 log E per step, 0.00 -> 3.00)
    for step in 0...20 {
      let logE = CGFloat(step) * 0.15
      drawCentered("\(21 - step)", atLogE: logE, y: startY + 1.5)
    }

    // Row B: 11-Step Wedge (0.30 log E per step, 0.00 -> 3.00)
    for z in 0...10 {
      let logE = CGFloat(z) * 0.30
      drawCentered("\(11 - z)", atLogE: logE, y: startY + rowHeight + 1.5)
    }

    // Row C: Kodak Projection Print Scale (0.10 log E per step = every 5th X-tick, 1.10 -> 3.00)
    let rowCLabels = ["19", "18", "17", "B", "15", "14", "13", "12", "11", "10", "9", "8", "M", "6", "5", "4", "3", "2", "1", "A"]
    for (i, lbl) in rowCLabels.enumerated() {
      let logE = 1.10 + CGFloat(i) * 0.10
      drawCentered(lbl, atLogE: logE, y: startY + rowHeight * 2 + 1.5)
    }

    // Row D: 10-Step Scale (0.20 log E per step = every 10th X-tick, 1.20 -> 3.00)
    for i in 0..<10 {
      let logE = 1.20 + CGFloat(i) * 0.20
      drawCentered("\(10 - i)", atLogE: logE, y: startY + rowHeight * 3 + 1.5)
    }

    // Row E: 8-Step Scale (0.30 log E per step = every 15th X-tick, 0.90 -> 3.00)
    for i in 0..<8 {
      let logE = 0.90 + CGFloat(i) * 0.30
      drawCentered("\(8 - i)", atLogE: logE, y: startY + rowHeight * 4 + 1.5)
    }

    // Bottom log E Axis Labels (0.0 -> 3.0, aligned directly under major 0.30 vertical lines)
    let logEY = startY + rowHeight * 5 + 3
    for z in 0...10 {
      let logE = CGFloat(z) * 0.30
      drawCentered(String(format: "%.1f", logE), atLogE: logE, y: logEY, clampToBox: false)
    }
  }

  private func drawPlottedCurveAndCI(in ctx: CGContext, gridRect: CGRect) {
    let maxD: CGFloat = 3.8
    let maxLogE: CGFloat = 3.0

    func toScreen(_ pt: CGPoint) -> CGPoint {
      CGPoint(
        x: gridRect.minX + (pt.x / maxLogE) * gridRect.width,
        y: gridRect.maxY - (min(maxD, pt.y) / maxD) * gridRect.height
      )
    }

    // 1. Base + Fog dashed line
    let dMinY = gridRect.maxY - (CGFloat(analysis.basePlusFog) / maxD) * gridRect.height
    ctx.saveGState()
    ctx.setStrokeColor(NSColor.systemBlue.withAlphaComponent(0.55).cgColor)
    ctx.setLineWidth(1.0)
    ctx.setLineDash(phase: 0, lengths: [4.0, 3.0])
    ctx.move(to: CGPoint(x: gridRect.minX, y: dMinY))
    ctx.addLine(to: CGPoint(x: gridRect.maxX, y: dMinY))
    ctx.strokePath()
    ctx.restoreGState()

    // 2. Overlaid Comparison Curves (Teal, Purple, Orange dashed lines + pure white legend boxes)
    let maxLegendWidth = gridRect.width - 16

    for (cIdx, pinned) in pinnedCurves.enumerated() {
      let color = Self.overlayPalette[cIdx % Self.overlayPalette.count].darkerColor
      let screenPts = pinned.points.map { toScreen($0) }
      guard !screenPts.isEmpty else { continue }

      ctx.saveGState()
      ctx.setStrokeColor(color.withAlphaComponent(0.85).cgColor)
      ctx.setLineWidth(1.5)
      ctx.setLineDash(phase: 0, lengths: [5.0, 3.0])
      for (i, pt) in screenPts.enumerated() {
        if i == 0 {
          ctx.move(to: pt)
        } else {
          ctx.addLine(to: pt)
        }
      }
      ctx.strokePath()
      ctx.restoreGState()

      let legendY = gridRect.minY + 23 + CGFloat(cIdx) * 11.5
      let legendAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 6.2, weight: .medium),
        .foregroundColor: color
      ]
      let legendText = pinned.label as NSString
      let rawSize = legendText.size(withAttributes: legendAttrs)
      let swatchWidth: CGFloat = 12
      let boxWidth = min(maxLegendWidth, ceil(rawSize.width) + swatchWidth + 8)
      let boxHeight = ceil(rawSize.height) + 2
      let bgRect = CGRect(x: gridRect.minX + 7, y: legendY - 1, width: boxWidth, height: boxHeight)

      ctx.setFillColor(NSColor.white.cgColor)
      ctx.fill(bgRect)

      ctx.saveGState()
      ctx.setStrokeColor(color.cgColor)
      ctx.setLineWidth(1.5)
      ctx.setLineDash(phase: 0, lengths: [3.0, 2.0])
      let lineY = legendY + rawSize.height * 0.5
      ctx.move(to: CGPoint(x: gridRect.minX + 10, y: lineY))
      ctx.addLine(to: CGPoint(x: gridRect.minX + 10 + swatchWidth, y: lineY))
      ctx.strokePath()
      ctx.restoreGState()

      let textRect = CGRect(
        x: gridRect.minX + 12 + swatchWidth,
        y: legendY,
        width: maxLegendWidth - swatchWidth - 8,
        height: boxHeight
      )
      legendText.draw(
        with: textRect,
        options: [.truncatesLastVisibleLine, .usesLineFragmentOrigin],
        attributes: legendAttrs,
        context: nil
      )
    }

    // 3. Active Measured Total Density curve (Red) — exclude Base + Fog row
    let pts = rows.filter { !$0.isBasePlusFog }.compactMap { r -> CGPoint? in
      guard let raw = r.rawDensity else { return nil }
      return toScreen(CGPoint(x: r.logE, y: raw))
    }

    if !pts.isEmpty {
      ctx.setStrokeColor(NSColor.systemRed.cgColor)
      ctx.setLineWidth(2.0)
      for (idx, p) in pts.enumerated() {
        if idx == 0 {
          ctx.move(to: p)
        } else {
          ctx.addLine(to: p)
        }
      }
      ctx.strokePath()

      ctx.setFillColor(NSColor.systemRed.cgColor)
      for p in pts {
        ctx.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
      }
    }

    // 4. Straight-Line Gamma (γ) Tangent (Green dashed line)
    if let g = analysis.gammaData {
      let g1 = toScreen(g.startPoint)
      let g2 = toScreen(g.endPoint)

      ctx.saveGState()
      ctx.setStrokeColor(NSColor.systemGreen.darkerColor.cgColor)
      ctx.setLineWidth(1.4)
      ctx.setLineDash(phase: 0, lengths: [3.0, 2.0])
      ctx.move(to: g1)
      ctx.addLine(to: g2)
      ctx.strokePath()
      ctx.restoreGState()
    }

    // 5. Task-Specific Overlay: ISO 6 m/n Triangle vs. Kodak SE-1 Contrast Index Chord
    var badgeParts: [String] = []

    if calibrationTask == .isoFilmSpeed, let iso = analysis.isoPointData {
      let pM = toScreen(iso.pointM)
      let pN = toScreen(iso.pointN)
      let pCorner = CGPoint(x: pN.x, y: pM.y)

      ctx.saveGState()
      ctx.setStrokeColor(NSColor.systemPurple.cgColor)
      ctx.setLineWidth(1.5)
      ctx.setLineDash(phase: 0, lengths: [4.0, 2.0])
      ctx.move(to: pM)
      ctx.addLine(to: pCorner)
      ctx.addLine(to: pN)
      ctx.strokePath()

      ctx.setFillColor(NSColor.systemPurple.cgColor)
      ctx.fillEllipse(in: CGRect(x: pM.x - 3.5, y: pM.y - 3.5, width: 7, height: 7))
      ctx.fillEllipse(in: CGRect(x: pN.x - 3.5, y: pN.y - 3.5, width: 7, height: 7))

      let ptAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 7.5),
        .foregroundColor: NSColor.systemPurple
      ]
      "m".draw(at: CGPoint(x: pM.x - 3, y: pM.y - 13), withAttributes: ptAttrs)
      "n".draw(at: CGPoint(x: pN.x - 3, y: pN.y - 13), withAttributes: ptAttrs)
      ctx.restoreGState()

      badgeParts.append(String(format: "ISO ΔD %.2f (1.30 log E)", iso.deltaD))
    }

    if let ci = analysis.contrastIndexData {
      if calibrationTask != .isoFilmSpeed {
        let p0 = toScreen(ci.center)
        let p1 = toScreen(ci.innerPoint)
        let p2 = toScreen(ci.outerPoint)

        ctx.saveGState()
        ctx.setStrokeColor(NSColor.systemBlue.cgColor)
        ctx.setLineWidth(1.5)
        ctx.move(to: p0)
        ctx.addLine(to: p2)
        ctx.strokePath()

        ctx.setFillColor(NSColor.systemBlue.cgColor)
        ctx.fillEllipse(in: CGRect(x: p1.x - 3.5, y: p1.y - 3.5, width: 7, height: 7))
        ctx.fillEllipse(in: CGRect(x: p2.x - 3.5, y: p2.y - 3.5, width: 7, height: 7))
        ctx.restoreGState()
      }

      badgeParts.append(String(format: "Kodak C.I. %.2f", ci.contrastIndex))
    }

    if let gIlford = analysis.ilfordGBar {
      badgeParts.append(String(format: "Ilford Ḡ %.2f", gIlford))
    }
    if let g = analysis.gammaData {
      badgeParts.append(String(format: "γ %.2f", g.gamma))
    }
    if let zg = analysis.averageGradient {
      badgeParts.append(String(format: "Zone Ḡ %.2f", zg))
    }
    if let dr = analysis.densityRange {
      badgeParts.append(String(format: "ΔD %.2f", dr))
    }
    if let dMax = analysis.dMaxNet {
      badgeParts.append(String(format: "Net D-max %.2f", dMax))
    }
    badgeParts.append("EI \(analysis.recommendedEI ?? metadata.testedEI)")

    if !badgeParts.isEmpty {
      let badgeText = badgeParts.joined(separator: "  ") as NSString
      let badgeAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 6.5),
        .foregroundColor: NSColor.systemBlue
      ]
      let rawSize = badgeText.size(withAttributes: badgeAttrs)
      let boxWidth = min(maxLegendWidth, ceil(rawSize.width) + 6)
      let boxHeight = ceil(rawSize.height) + 2
      let bgRect = CGRect(x: gridRect.minX + 7, y: gridRect.minY + 7, width: boxWidth, height: boxHeight)

      ctx.setFillColor(NSColor.white.cgColor)
      ctx.fill(bgRect)

      let textRect = CGRect(x: gridRect.minX + 10, y: gridRect.minY + 8, width: maxLegendWidth - 6, height: boxHeight)
      badgeText.draw(
        with: textRect,
        options: [.truncatesLastVisibleLine, .usesLineFragmentOrigin],
        attributes: badgeAttrs,
        context: nil
      )
    }
  }
}

private extension NSColor {
  var darkerColor: NSColor {
    usingColorSpace(.sRGB)?.blended(withFraction: 0.35, of: .black) ?? self
  }
}

