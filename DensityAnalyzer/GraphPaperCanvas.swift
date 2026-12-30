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
// =============================================================================
// IMPORTANT GUARDRAILS FOR AI ASSISTANTS — KODAK CURVE PLOTTING GRAPH PAPER
// =============================================================================
// DO NOT ALTER THE KODAK "CURVE PLOTTING GRAPH PAPER" GEOMETRY, TICKS, OR TABLE:
// 1. Top Header & Top Step Numbers:
//    - Header line: "No. ________" (left), "Curve Plotting Graph Paper" (center),
//      "Date ________" (right).
//    - Directly above y = 3.8, numbers 21 down to 1 sit centered on the 21
//      half-stop vertical lines (x = 0.00 to 3.00 in 0.15 log E steps).
// 2. Main Plot Grid (x: 0.0 ... 3.0, y: 0.0 ... 3.8):
//    - 10 major columns of 0.30 log E (0.0, 0.3, 0.6, ..., 3.0) with solid
//      vertical lines at every 0.15 half-stop (21 lines) and NO interior minor
//      grid lines.
//    - 19 major horizontal rows of 0.20 D (0.0, 0.2, 0.4, ..., 3.8) with labels
//      on BOTH left and right margins.
//    - Square Major Grid Blocks: Each 0.30 log E column width equals one 0.20 D
//      row height (plot aspect ratio = 10 : 19).
//    - Fine Tick Marks:
//      * Horizontal ticks (every 0.03 log E = 5 subdivisions per 0.15 span)
//        along y = 0.0, 1.0, 2.0, 3.0 (upward) and y = 3.8 (downward).
//      * Vertical ticks (every 0.02 D = 10 subdivisions per 0.20 row) extending
//        rightward from x = 0.0 ... 2.7 and leftward from x = 3.0, with the
//        0.10 half-division tick slightly longer than the 0.02 minor ticks.
//      * Half-stop lines (0.15, 0.45, ..., 2.85) also carry a rightward 0.10
//        midpoint tick in every 0.20 row.
// 3. Five-Row Kodak Step-Tablet Lookup Table (Rows A, B, C, D, E) Below y = 0.0:
//    - Row A: Dividers at every 0.15 line; numbers 21..2 placed just to the
//      RIGHT of each 0.15 line (x = 0.00..2.85), and 1 just LEFT of x = 3.00.
//    - Row B: Dividers at every 0.30 line; numbers 11..2 placed just to the
//      RIGHT of each 0.30 line (x = 0.00..2.70), and 1 just LEFT of x = 3.00.
//    - Row C: 20 cells of 0.10 width from x = 1.00 to 3.00 (dividers at 1.00,
//      1.10, ..., 3.00); labels 19, 18, 17, B, 15, 14, 13, 12, 11, 10, 9, 8, M,
//      6, 5, 4, 3, 2, 1, A centered inside each 0.10 cell.
//    - Row D: 10 cells of 0.20 width from x = 1.00 to 3.00 (dividers at 1.00,
//      1.20, ..., 3.00); numbers 10..1 centered inside each 0.20 cell.
//    - Row E: 8 cells of 0.30 width from x = 0.60 to 3.00 (dividers on the
//      major 0.30 lines 0.60, 0.90, ..., 3.00); numbers 8..1 centered inside each
//      0.30 cell.
//    - Bottom X-axis labels below Row E: 0.0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.1, 2.4, 2.7, 3.0
// =============================================================================
//
// Revision History:
//
//   24/12/2026  Paul Willmott - GraphPaperCanvas.swift created
//   27/12/2026  Paul Willmott - Added multi-curve overlay rendering, ISO 6
//                               point m/n markers & 2-space indentation
//   30/12/2026  Paul Willmott - Matched exact Kodak "Curve Plotting Graph Paper"
//                               reference ticks (8 per 0.30 column + 0.10 ticks
//                               on half-stop lines) & compact screen scaling
// -----------------------------------------------------------------------------

import SwiftUI

struct GraphPaperCanvas: View {
  let rows: [ZoneDensityRow]
  let analysis: CurveAnalysisResult
  let metadata: FilmStripMetadata
  var pinnedCurves: [PinnedCurveTest] = []
  var calibrationTask: CalibrationTask = .developmentTime
  var showBlankPaperOnly: Bool = false

  private let xMin: Double = 0.0
  private let xMax: Double = 3.0
  private let yMin: Double = 0.0
  private let yMax: Double = 3.8

  static let overlayColors: [Color] = [
    Color(red: 0.08, green: 0.38, blue: 0.78),
    Color(red: 0.05, green: 0.56, blue: 0.34),
    Color(red: 0.58, green: 0.22, blue: 0.72),
    Color(red: 0.85, green: 0.45, blue: 0.05)
  ]
  var body: some View {
    Canvas { context, size in
      let isCompact = size.height < 520 || size.width < 340
      let marginLeft: CGFloat = isCompact ? 26 : 34
      let marginRight: CGFloat = isCompact ? 26 : 34
      let marginTop: CGFloat = isCompact ? 32 : 44
      let tableRowHeight: CGFloat = isCompact ? 11.0 : 14.5
      let tableTotalHeight: CGFloat = tableRowHeight * 5
      let marginBottom: CGFloat = tableTotalHeight + (isCompact ? 16 : 24)

      let availW = max(20, size.width - marginLeft - marginRight)
      let availH = max(20, size.height - marginTop - marginBottom)

      // 10 major columns (0.30 log E) x 19 major rows (0.20 D) -> square grid blocks
      let blockSize = min(availW / 10.0, availH / 19.0)
      let plotW = blockSize * 10.0
      let plotH = blockSize * 19.0
      let extraX = (availW - plotW) * 0.5
      let extraY = (availH - plotH) * 0.5

      let plotRect = CGRect(
        x: marginLeft + extraX,
        y: marginTop + extraY,
        width: plotW,
        height: plotH
      )

      context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))

      drawHeaderAndTopSteps(context: &context, rect: plotRect, blockSize: blockSize)
      drawKodakGridAndTicks(context: &context, rect: plotRect, blockSize: blockSize)
      drawDualYLabels(context: &context, rect: plotRect, blockSize: blockSize)
      drawBottomTablesAndXLabels(context: &context, rect: plotRect, rowH: tableRowHeight, blockSize: blockSize)

      if !showBlankPaperOnly {
        drawPinnedOverlayCurves(context: &context, rect: plotRect)
        drawActiveCurveAndMarkers(context: &context, rect: plotRect)
        drawCompactLegendBox(context: &context, rect: plotRect)
      }
    }
  }

  private func pt(logE: Double, density: Double, in rect: CGRect) -> CGPoint {
    let nx = (logE - xMin) / (xMax - xMin)
    let ny = (density - yMin) / (yMax - yMin)
    return CGPoint(
      x: rect.minX + CGFloat(nx) * rect.width,
      y: rect.maxY - CGFloat(ny) * rect.height
    )
  }

  private func drawHeaderAndTopSteps(context: inout GraphicsContext, rect: CGRect, blockSize: CGFloat) {
    let ink = Color.black
    let headerY = max(11, rect.minY - (blockSize < 22 ? 21 : 29))
    let titleSize: CGFloat = blockSize < 22 ? 9.0 : 11.5

    if rect.width >= 260 {
      let leftText = showBlankPaperOnly
        ? "No. ___________"
        : "No. \(metadata.rollNumber.isEmpty ? "—" : metadata.rollNumber)"
      context.draw(
        Text(leftText).font(.system(size: 8.5, weight: .medium)).foregroundColor(ink),
        at: CGPoint(x: rect.minX, y: headerY),
        anchor: .leading
      )

      let rightText = showBlankPaperOnly
        ? "Date __________"
        : "Date \(metadata.formattedDate)"
      context.draw(
        Text(rightText).font(.system(size: 8.5, weight: .medium)).foregroundColor(ink),
        at: CGPoint(x: rect.maxX, y: headerY),
        anchor: .trailing
      )
    }

    context.draw(
      Text("Curve Plotting Graph Paper").font(.system(size: titleSize, weight: .semibold)).foregroundColor(ink),
      at: CGPoint(x: rect.midX, y: headerY),
      anchor: .center
    )

    let topLabelY = rect.minY - (blockSize < 22 ? 6 : 8)
    let stepFontSize: CGFloat = blockSize < 22 ? 6.0 : 7.5
    let strideVal = blockSize < 18 ? 2 : 1
    for idx in stride(from: 0, through: 20, by: strideVal) {
      let logE = Double(idx) * 0.15
      let stepNum = 21 - idx
      let x = pt(logE: logE, density: yMax, in: rect).x
      context.draw(
        Text("\(stepNum)").font(.system(size: stepFontSize, design: .monospaced)).foregroundColor(ink),
        at: CGPoint(x: x, y: topLabelY),
        anchor: .center
      )
    }
  }
  private func drawKodakGridAndTicks(context: inout GraphicsContext, rect: CGRect, blockSize: CGFloat) {
    let majorStroke = Color.black.opacity(0.85)
    let halfStroke = Color.black.opacity(0.55)
    let minorTickLen = max(1.8, min(3.8, blockSize * 0.10))
    let halfTickLen = minorTickLen * 1.45

    // 21 vertical lines (every 0.15 log E; heavier every 0.30 log E)
    for idx in 0...20 {
      let logE = Double(idx) * 0.15
      let x = pt(logE: logE, density: 0, in: rect).x
      var vPath = Path()
      vPath.move(to: CGPoint(x: x, y: rect.minY))
      vPath.addLine(to: CGPoint(x: x, y: rect.maxY))
      let isMajor = (idx % 2 == 0)
      context.stroke(vPath, with: .color(isMajor ? majorStroke : halfStroke), lineWidth: isMajor ? 0.85 : 0.55)
    }

    // 20 horizontal lines (every 0.20 D from 0.0 to 3.8)
    for row in 0...19 {
      let d = Double(row) * 0.20
      let y = pt(logE: 0, density: d, in: rect).y
      var hPath = Path()
      hPath.move(to: CGPoint(x: rect.minX, y: y))
      hPath.addLine(to: CGPoint(x: rect.maxX, y: y))
      let isMajorOne = (row == 0 || row == 5 || row == 10 || row == 15 || row == 19)
      context.stroke(hPath, with: .color(majorStroke), lineWidth: isMajorOne ? 0.95 : 0.65)
    }

    // 1. Horizontal minor ticks: 4 ticks per 0.15 half-column (8 ticks per 0.30 column = 0.03 log E spacing)
    var hTicks = Path()
    let baseDensities: [Double] = [0.0, 1.0, 2.0, 3.0]
    for halfCol in 0..<20 {
      let halfStart = Double(halfCol) * 0.15
      for sub in 1...4 {
        let logE = halfStart + Double(sub) * 0.03
        let x = pt(logE: logE, density: 0, in: rect).x
        for baseD in baseDensities {
          let y = pt(logE: logE, density: baseD, in: rect).y
          hTicks.move(to: CGPoint(x: x, y: y))
          hTicks.addLine(to: CGPoint(x: x, y: y - minorTickLen))
        }
        let yTop = pt(logE: logE, density: 3.8, in: rect).y
        hTicks.move(to: CGPoint(x: x, y: yTop))
        hTicks.addLine(to: CGPoint(x: x, y: yTop + minorTickLen))
      }
    }
    context.stroke(hTicks, with: .color(majorStroke), lineWidth: 0.55)

    // 2. Vertical ticks across ALL 21 vertical lines:
    //    - Full-stop lines (even idx): 9 ticks per 0.20 row (0.02 D spacing; 0.10 half-tick longer)
    //    - Half-stop lines (odd idx): rightward 0.10 midpoint tick in every 0.20 row
    var vTicks = Path()
    for majorRow in 0..<19 {
      let rowStart = Double(majorRow) * 0.20
      for sub in 1...9 {
        let d = rowStart + Double(sub) * 0.02
        let y = pt(logE: 0, density: d, in: rect).y
        let isHalfD = (sub == 5)
        let len = isHalfD ? halfTickLen : minorTickLen

        for lineIdx in 0...20 {
          let logE = Double(lineIdx) * 0.15
          let x = pt(logE: logE, density: d, in: rect).x
          if lineIdx % 2 == 0 {
            if lineIdx < 20 {
              vTicks.move(to: CGPoint(x: x, y: y))
              vTicks.addLine(to: CGPoint(x: x + len, y: y))
            } else {
              vTicks.move(to: CGPoint(x: x, y: y))
              vTicks.addLine(to: CGPoint(x: x - len, y: y))
            }
          } else if isHalfD {
            vTicks.move(to: CGPoint(x: x, y: y))
            vTicks.addLine(to: CGPoint(x: x + halfTickLen, y: y))
          }
        }
      }
    }
    context.stroke(vTicks, with: .color(majorStroke), lineWidth: 0.55)

    context.stroke(Path(rect), with: .color(Color.black), lineWidth: 1.1)
  }

  private func drawDualYLabels(context: inout GraphicsContext, rect: CGRect, blockSize: CGFloat) {
    let fontSize: CGFloat = blockSize < 22 ? 6.0 : 7.5
    let rowStride = blockSize < 14 ? 2 : 1
    for row in stride(from: 0, through: 19, by: rowStride) {
      let d = Double(row) * 0.20
      let y = pt(logE: 0, density: d, in: rect).y
      let label = String(format: "%.1f", d)
      context.draw(
        Text(label).font(.system(size: fontSize, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: rect.minX - 4, y: y),
        anchor: .trailing
      )
      context.draw(
        Text(label).font(.system(size: fontSize, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: rect.maxX + 4, y: y),
        anchor: .leading
      )
    }
  }
  private func drawBottomTablesAndXLabels(context: inout GraphicsContext, rect: CGRect, rowH: CGFloat, blockSize: CGFloat) {
    let rowNames: [String] = ["A", "B", "C", "D", "E"]
    let borderStroke = Color.black.opacity(0.8)
    let cellFont: CGFloat = blockSize < 22 ? 5.2 : 6.8

    for rIdx in 0..<5 {
      let topY = rect.maxY + CGFloat(rIdx) * rowH
      let rowRect = CGRect(x: rect.minX, y: topY, width: rect.width, height: rowH)
      context.stroke(Path(rowRect), with: .color(borderStroke), lineWidth: 0.7)

      context.draw(
        Text(rowNames[rIdx]).font(.system(size: cellFont + 0.5, weight: .semibold, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: rect.minX - 6, y: rowRect.midY),
        anchor: .trailing
      )
    }

    // Row A: Dividers at every 0.15 line; 21..2 placed just RIGHT of each line, 1 just LEFT of 3.00
    let rowAMidY = rect.maxY + rowH * 0.5
    var rowADividers = Path()
    let rowAStride = blockSize < 18 ? 2 : 1
    for idx in 0...20 {
      let logE = Double(idx) * 0.15
      let x = pt(logE: logE, density: 0, in: rect).x
      if idx > 0 && idx < 20 {
        rowADividers.move(to: CGPoint(x: x, y: rect.maxY))
        rowADividers.addLine(to: CGPoint(x: x, y: rect.maxY + rowH))
      }
      if idx < 20 {
        if idx % rowAStride == 0 {
          context.draw(
            Text("\(21 - idx)").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
            at: CGPoint(x: x + 2.0, y: rowAMidY),
            anchor: .leading
          )
        }
      } else {
        context.draw(
          Text("1").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
          at: CGPoint(x: x - 2.0, y: rowAMidY),
          anchor: .trailing
        )
      }
    }
    context.stroke(rowADividers, with: .color(borderStroke.opacity(0.55)), lineWidth: 0.5)

    // Row B: Dividers at every 0.30 line; 11..2 placed just RIGHT of each 0.30 line, 1 just LEFT of 3.00
    let rowBMidY = rect.maxY + rowH * 1.5
    var rowBDividers = Path()
    for idx in 0...10 {
      let logE = Double(idx) * 0.30
      let x = pt(logE: logE, density: 0, in: rect).x
      if idx > 0 && idx < 10 {
        rowBDividers.move(to: CGPoint(x: x, y: rect.maxY + rowH))
        rowBDividers.addLine(to: CGPoint(x: x, y: rect.maxY + rowH * 2))
      }
      if idx < 10 {
        context.draw(
          Text("\(11 - idx)").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
          at: CGPoint(x: x + 2.5, y: rowBMidY),
          anchor: .leading
        )
      } else {
        context.draw(
          Text("1").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
          at: CGPoint(x: x - 2.5, y: rowBMidY),
          anchor: .trailing
        )
      }
    }
    context.stroke(rowBDividers, with: .color(borderStroke.opacity(0.65)), lineWidth: 0.55)

    // Row C: 20 equal 0.10 cells from x = 1.00 to 3.00; labels centered inside each cell
    let rowCMidY = rect.maxY + rowH * 2.5
    let rowCLabels: [String] = ["19", "18", "17", "B", "15", "14", "13", "12", "11", "10", "9", "8", "M", "6", "5", "4", "3", "2", "1", "A"]
    var rowCDividers = Path()
    let rowCStride = blockSize < 18 ? 2 : 1
    for idx in 0...20 {
      let divLogE = 1.00 + Double(idx) * 0.10
      let divX = pt(logE: divLogE, density: 0, in: rect).x
      if idx < 20 {
        rowCDividers.move(to: CGPoint(x: divX, y: rect.maxY + rowH * 2))
        rowCDividers.addLine(to: CGPoint(x: divX, y: rect.maxY + rowH * 3))
        if idx % rowCStride == 0 || rowCLabels[idx] == "B" || rowCLabels[idx] == "M" || rowCLabels[idx] == "A" {
          let cellCenterX = pt(logE: divLogE + 0.05, density: 0, in: rect).x
          let lbl = rowCLabels[idx]
          context.draw(
            Text(lbl).font(.system(size: max(4.8, cellFont - 0.3), weight: (lbl == "B" || lbl == "M" || lbl == "A") ? .bold : .regular, design: .monospaced)).foregroundColor(.black),
            at: CGPoint(x: cellCenterX, y: rowCMidY),
            anchor: .center
          )
        }
      }
    }
    context.stroke(rowCDividers, with: .color(borderStroke.opacity(0.6)), lineWidth: 0.5)

    // Row D: 10 equal 0.20 cells from x = 1.00 to 3.00; numbers 10..1 centered inside each cell
    let rowDMidY = rect.maxY + rowH * 3.5
    var rowDDividers = Path()
    for idx in 0..<10 {
      let leftLogE = 1.00 + Double(idx) * 0.20
      let divX = pt(logE: leftLogE, density: 0, in: rect).x
      rowDDividers.move(to: CGPoint(x: divX, y: rect.maxY + rowH * 3))
      rowDDividers.addLine(to: CGPoint(x: divX, y: rect.maxY + rowH * 4))
      let cellCenterX = pt(logE: leftLogE + 0.10, density: 0, in: rect).x
      context.draw(
        Text("\(10 - idx)").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: cellCenterX, y: rowDMidY),
        anchor: .center
      )
    }
    context.stroke(rowDDividers, with: .color(borderStroke.opacity(0.6)), lineWidth: 0.55)

    // Row E: 8 equal 0.30 cells from x = 0.60 to 3.00; numbers 8..1 centered inside each 0.30 cell
    let rowEMidY = rect.maxY + rowH * 4.5
    var rowEDividers = Path()
    for idx in 0..<8 {
      let leftLogE = 0.60 + Double(idx) * 0.30
      let divX = pt(logE: leftLogE, density: 0, in: rect).x
      rowEDividers.move(to: CGPoint(x: divX, y: rect.maxY + rowH * 4))
      rowEDividers.addLine(to: CGPoint(x: divX, y: rect.maxY + rowH * 5))
      let cellCenterX = pt(logE: leftLogE + 0.15, density: 0, in: rect).x
      context.draw(
        Text("\(8 - idx)").font(.system(size: cellFont, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: cellCenterX, y: rowEMidY),
        anchor: .center
      )
    }
    context.stroke(rowEDividers, with: .color(borderStroke.opacity(0.65)), lineWidth: 0.55)

    // Bottom X-axis labels: 0.0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.1, 2.4, 2.7, 3.0
    let bottomLabelY = rect.maxY + rowH * 5 + (blockSize < 22 ? 8 : 10)
    let xTickStride = blockSize < 16 ? 2 : 1
    for col in stride(from: 0, through: 10, by: xTickStride) {
      let logE = Double(col) * 0.30
      let x = pt(logE: logE, density: 0, in: rect).x
      context.draw(
        Text(String(format: "%.1f", logE)).font(.system(size: cellFont + 0.3, design: .monospaced)).foregroundColor(.black),
        at: CGPoint(x: x, y: bottomLabelY),
        anchor: .center
      )
    }
  }
  private func drawPinnedOverlayCurves(context: inout GraphicsContext, rect: CGRect) {
    for (idx, test) in pinnedCurves.enumerated() {
      let color = Self.overlayColors[idx % Self.overlayColors.count]
      let sorted = test.points.sorted { $0.x < $1.x }
      guard sorted.count >= 2 else { continue }

      var curvePath = Path()
      for (i, p) in sorted.enumerated() {
        let screenPt = pt(logE: Double(p.x), density: Double(p.y), in: rect)
        if i == 0 {
          curvePath.move(to: screenPt)
        } else {
          curvePath.addLine(to: screenPt)
        }
      }
      context.stroke(curvePath, with: .color(color), lineWidth: 1.6)

      for p in sorted {
        let screenPt = pt(logE: Double(p.x), density: Double(p.y), in: rect)
        let dotRect = CGRect(x: screenPt.x - 2.5, y: screenPt.y - 2.5, width: 5.0, height: 5.0)
        context.fill(Path(ellipseIn: dotRect), with: .color(color))
      }
    }
  }

  private func drawActiveCurveAndMarkers(context: inout GraphicsContext, rect: CGRect) {
    let activeColor = Color(red: 0.84, green: 0.12, blue: 0.12)
    let bfDash: [CGFloat] = [4.0, 3.0]
    let smallDash: [CGFloat] = [3.0, 2.0]
    let chordDash: [CGFloat] = [6.0, 3.0]
    let isoDash: [CGFloat] = [4.0, 2.0]

    if let bfRow = rows.first(where: { $0.isBasePlusFog }), bfRow.rawDensity != nil {
      let bf = analysis.basePlusFog
      let yBF = pt(logE: xMin, density: bf, in: rect).y
      var bfPath = Path()
      bfPath.move(to: CGPoint(x: rect.minX, y: yBF))
      bfPath.addLine(to: CGPoint(x: rect.maxX, y: yBF))
      context.stroke(
        bfPath,
        with: .color(Color(red: 0.10, green: 0.35, blue: 0.75)),
        style: StrokeStyle(lineWidth: 1.0, dash: bfDash)
      )
      context.draw(
        Text(String(format: "B+F %.2f", bf)).font(.system(size: 7.0, weight: .semibold)).foregroundColor(Color(red: 0.10, green: 0.35, blue: 0.75)),
        at: CGPoint(x: rect.minX + 4, y: yBF - 6),
        anchor: .leading
      )
    }

    if let ciData = analysis.contrastIndexData {
      let pCenter = pt(logE: Double(ciData.center.x), density: Double(ciData.center.y), in: rect)
      let p1 = pt(logE: Double(ciData.innerPoint.x), density: Double(ciData.innerPoint.y), in: rect)
      let p2 = pt(logE: Double(ciData.outerPoint.x), density: Double(ciData.outerPoint.y), in: rect)
      let arcColor = Color(red: 0.85, green: 0.45, blue: 0.05)

      let rLow = CGFloat(0.20 / (xMax - xMin)) * rect.width
      let rHigh = CGFloat(2.20 / (xMax - xMin)) * rect.width

      var lowArc = Path()
      lowArc.addArc(center: pCenter, radius: rLow, startAngle: .degrees(-65), endAngle: .degrees(5), clockwise: false)
      context.stroke(lowArc, with: .color(arcColor.opacity(0.65)), style: StrokeStyle(lineWidth: 0.9, dash: smallDash))

      var highArc = Path()
      highArc.addArc(center: pCenter, radius: rHigh, startAngle: .degrees(-55), endAngle: .degrees(-15), clockwise: false)
      context.stroke(highArc, with: .color(arcColor.opacity(0.65)), style: StrokeStyle(lineWidth: 0.9, dash: smallDash))

      var chord = Path()
      chord.move(to: pCenter)
      chord.addLine(to: p2)
      context.stroke(chord, with: .color(arcColor), style: StrokeStyle(lineWidth: 1.4, dash: chordDash))

      for marker in [p1, p2] {
        let box = CGRect(x: marker.x - 3.0, y: marker.y - 3.0, width: 6.0, height: 6.0)
        context.stroke(Path(ellipseIn: box), with: .color(arcColor), lineWidth: 1.4)
      }
    }
    if let isoPt = analysis.isoPointData {
      let pm = pt(logE: Double(isoPt.pointM.x), density: Double(isoPt.pointM.y), in: rect)
      let pn = pt(logE: Double(isoPt.pointN.x), density: Double(isoPt.pointN.y), in: rect)
      let isoColor = Color(red: 0.05, green: 0.50, blue: 0.55)

      var triangle = Path()
      triangle.move(to: pm)
      triangle.addLine(to: CGPoint(x: pn.x, y: pm.y))
      triangle.addLine(to: pn)
      context.stroke(triangle, with: .color(isoColor), style: StrokeStyle(lineWidth: 1.1, dash: isoDash))

      for (label, pos) in [("m", pm), ("n", pn)] {
        let box = CGRect(x: pos.x - 3.0, y: pos.y - 3.0, width: 6.0, height: 6.0)
        context.fill(Path(box), with: .color(isoColor))
        context.draw(
          Text(label).font(.system(size: 7.5, weight: .bold)).foregroundColor(isoColor),
          at: CGPoint(x: pos.x - 5, y: pos.y - 6),
          anchor: .trailing
        )
      }
    }

    let validPoints = rows.filter { !$0.isBasePlusFog && $0.rawDensity != nil }
    guard !validPoints.isEmpty else { return }

    var curvePath = Path()
    for (idx, r) in validPoints.enumerated() {
      let screenPt = pt(logE: r.logE, density: r.rawDensity!, in: rect)
      if idx == 0 {
        curvePath.move(to: screenPt)
      } else {
        curvePath.addLine(to: screenPt)
      }
    }
    context.stroke(curvePath, with: .color(activeColor), lineWidth: 2.2)

    for r in validPoints {
      let screenPt = pt(logE: r.logE, density: r.rawDensity!, in: rect)
      let dotRect = CGRect(x: screenPt.x - 2.8, y: screenPt.y - 2.8, width: 5.6, height: 5.6)
      context.fill(Path(ellipseIn: dotRect), with: .color(activeColor))
      context.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 0.9)
    }
  }

  private func drawCompactLegendBox(context: inout GraphicsContext, rect: CGRect) {
    let isNarrow = rect.width < 240
    var entries: [(color: Color, text: String)] = []

    let activeCI = analysis.contrastIndexData != nil ? String(format: "C.I. %.2f", analysis.contrastIndexData!.contrastIndex) : ""
    let activeGBar = analysis.ilfordGBar != nil ? String(format: "Ḡ %.2f", analysis.ilfordGBar!) : ""
    let activeText = isNarrow
      ? "\(metadata.devTime) @ \(metadata.formattedTemp) (\(activeCI))"
      : "Active: \(metadata.devTime) @ \(metadata.formattedTemp) • \(activeCI) • \(activeGBar)"
    entries.append((color: Color(red: 0.84, green: 0.12, blue: 0.12), text: activeText))

    for (idx, test) in pinnedCurves.enumerated() {
      let color = Self.overlayColors[idx % Self.overlayColors.count]
      let shortLabel = isNarrow ? "\(DevTimeFormatter.formatMMSS(minutes: test.devTimeMinutes))" : test.label
      entries.append((
        color: color,
        text: "\(shortLabel): C.I. \(String(format: "%.2f", test.contrastIndex))"
      ))
    }

    let boxWidth: CGFloat = max(80, rect.width - 12)
    let rowHeight: CGFloat = isNarrow ? 11.5 : 13.0
    let boxHeight: CGFloat = CGFloat(entries.count) * rowHeight + 7
    let boxRect = CGRect(x: rect.minX + 6, y: rect.minY + 6, width: boxWidth, height: boxHeight)

    context.fill(Path(boxRect), with: .color(.white.opacity(0.95)))
    context.stroke(Path(boxRect), with: .color(.black.opacity(0.35)), lineWidth: 0.7)

    context.drawLayer { layerCtx in
      layerCtx.clip(to: Path(boxRect.insetBy(dx: 2, dy: 1)))
      for (idx, item) in entries.enumerated() {
        let y = boxRect.minY + 8.5 + CGFloat(idx) * rowHeight
        var swatch = Path()
        swatch.move(to: CGPoint(x: boxRect.minX + 5, y: y))
        swatch.addLine(to: CGPoint(x: boxRect.minX + 14, y: y))
        layerCtx.stroke(swatch, with: .color(item.color), lineWidth: 1.8)

        layerCtx.draw(
          Text(item.text).font(.system(size: isNarrow ? 6.4 : 7.2, weight: idx == 0 ? .bold : .regular)).foregroundColor(.black),
          at: CGPoint(x: boxRect.minX + 18, y: y),
          anchor: .leading
        )
      }
    }
  }
}
