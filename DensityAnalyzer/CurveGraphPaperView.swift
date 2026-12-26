import SwiftUI
import AppKit
/*
/// SwiftUI wrapper around the cached vector Curve Plotting Graph Paper view
struct GraphPaperCanvas: NSViewRepresentable {
    let rows: [ZoneDensityRow]
    let analysis: CurveAnalysisResult
    let metadata: RollMetadata
    var pinnedCurves: [PinnedCurveTest] = []
    let showBlankPaperOnly: Bool
    
    func makeNSView(context: Context) -> CurveGraphPaperNSView {
        CurveGraphPaperNSView(
            rows: rows,
            analysis: analysis,
            metadata: metadata,
            pinnedCurves: pinnedCurves,
            blankOnly: showBlankPaperOnly
        )
    }
    
    func updateNSView(_ nsView: CurveGraphPaperNSView, context: Context) {
        let rowsChanged = nsView.rows.count != rows.count || zip(nsView.rows, rows).contains {
            $0.rawDensity != $1.rawDensity || $0.netDensity != $1.netDensity
        }
        let pinsChanged = nsView.pinnedCurves != pinnedCurves
        let metaChanged = nsView.metadata != metadata || nsView.blankOnly != showBlankPaperOnly
      
      let baseChanged = nsView.analysis.basePlusFog != analysis.basePlusFog
          || nsView.analysis.recommendedEI != analysis.recommendedEI
          || nsView.analysis.contrastIndexData?.contrastIndex != analysis.contrastIndexData?.contrastIndex
          || nsView.analysis.ilfordGBar != analysis.ilfordGBar
          || nsView.analysis.densityRange != analysis.densityRange
          || nsView.analysis.gammaData?.gamma != analysis.gammaData?.gamma

        guard rowsChanged || pinsChanged || metaChanged || baseChanged else { return }
        
        nsView.rows = rows
        nsView.analysis = analysis
        nsView.metadata = metadata
        nsView.pinnedCurves = pinnedCurves
        nsView.blankOnly = showBlankPaperOnly
        nsView.needsDisplay = true
    }
}

/// High-speed Curve Plotting Graph Paper renderer (caches static grid on screen, full vector on print/PDF)
final class CurveGraphPaperNSView: NSView {
    var rows: [ZoneDensityRow]
    var analysis: CurveAnalysisResult
    var metadata: RollMetadata
    var pinnedCurves: [PinnedCurveTest]
    var blankOnly: Bool
    
    private var cachedGridImage: CGImage?
    private var cachedGridSize: CGSize = .zero
    
    init(
        rows: [ZoneDensityRow],
        analysis: CurveAnalysisResult,
        metadata: RollMetadata,
        pinnedCurves: [PinnedCurveTest] = [],
        blankOnly: Bool = false
    ) {
        self.rows = rows
        self.analysis = analysis
        self.metadata = metadata
        self.pinnedCurves = pinnedCurves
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
        let topMargin: CGFloat = 58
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
      title.draw(at: CGPoint(x: (rect.width - titleSize.width) / 2, y: 12), withAttributes: titleAttrs)
      
      let noText = blankOnly || metadata.rollNumber.isEmpty ? "No. ____________" : "No. \(metadata.rollNumber)"
      noText.draw(at: CGPoint(x: gridRect.minX, y: 14), withAttributes: labelAttrs)
      
      let dateText = blankOnly ? "Date ____________" : "Date \(metadata.formattedDate)"
      let dateSize = dateText.size(withAttributes: labelAttrs)
      dateText.draw(at: CGPoint(x: gridRect.maxX - dateSize.width, y: 14), withAttributes: labelAttrs)
      
      if !blankOnly && !metadata.filmStock.isEmpty {
          let subAttrs: [NSAttributedString.Key: Any] = [
              .font: NSFont.systemFont(ofSize: 8.5, weight: .medium),
              .foregroundColor: NSColor.darkGray
          ]
          let summary = metadata.formattedSummary
          let subSize = summary.size(withAttributes: subAttrs)
          summary.draw(at: CGPoint(x: (rect.width - subSize.width) / 2, y: 31), withAttributes: subAttrs)
      }
  }
  
  private func drawGridAndAxes(in ctx: CGContext, gridRect: CGRect) {
      let maxD: CGFloat = 3.8
      let maxLogE: CGFloat = 3.0
      
      ctx.setStrokeColor(NSColor.black.cgColor)
      ctx.setLineWidth(1.0)
      ctx.stroke(gridRect)
      
      let axisFont = NSFont.monospacedSystemFont(ofSize: 7.5, weight: .regular)
      let axisAttrs: [NSAttributedString.Key: Any] = [.font: axisFont, .foregroundColor: NSColor.black]
      
      let totalMinorY = 95
      for m in 0...totalMinorY {
          let d = CGFloat(m) * 0.04
          let y = gridRect.maxY - (d / maxD) * gridRect.height
          
          if m % 5 == 0 {
              ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.75).cgColor)
              ctx.setLineWidth(m % 25 == 0 ? 0.9 : 0.5)
              ctx.move(to: CGPoint(x: gridRect.minX, y: y))
              ctx.addLine(to: CGPoint(x: gridRect.maxX, y: y))
              ctx.strokePath()
              
              let label = String(format: "%.1f", d)
              label.draw(at: CGPoint(x: gridRect.minX - 20, y: y - 4.5), withAttributes: axisAttrs)
              label.draw(at: CGPoint(x: gridRect.maxX + 6, y: y - 4.5), withAttributes: axisAttrs)
          } else {
              ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.6).cgColor)
              ctx.setLineWidth(0.4)
              ctx.move(to: CGPoint(x: gridRect.minX, y: y))
              ctx.addLine(to: CGPoint(x: gridRect.minX + 4, y: y))
              ctx.move(to: CGPoint(x: gridRect.maxX - 4, y: y))
              ctx.addLine(to: CGPoint(x: gridRect.maxX, y: y))
              ctx.strokePath()
          }
      }
      
      let totalMinorX = 100
      for m in 0...totalMinorX {
          let logE = CGFloat(m) * 0.03
          let x = gridRect.minX + (logE / maxLogE) * gridRect.width
          
          if m % 5 == 0 {
              let stepIdx = m / 5
              let isMajor = (stepIdx % 2 == 0)
              ctx.setStrokeColor(NSColor.black.withAlphaComponent(isMajor ? 0.8 : 0.45).cgColor)
              ctx.setLineWidth(isMajor ? 0.75 : 0.4)
              ctx.move(to: CGPoint(x: x, y: gridRect.minY))
              ctx.addLine(to: CGPoint(x: x, y: gridRect.maxY))
              ctx.strokePath()
              
              let topNum = "\(21 - stepIdx)"
              topNum.draw(at: CGPoint(x: x - 4, y: gridRect.minY - 11), withAttributes: axisAttrs)
          } else {
              ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.6).cgColor)
              ctx.setLineWidth(0.4)
              ctx.move(to: CGPoint(x: x, y: gridRect.minY))
              ctx.addLine(to: CGPoint(x: x, y: gridRect.minY + 4))
              ctx.move(to: CGPoint(x: x, y: gridRect.maxY - 4))
              ctx.addLine(to: CGPoint(x: x, y: gridRect.maxY))
              ctx.strokePath()
          }
      }
  }
  
  private func drawBottomScalesABCDE(in ctx: CGContext, gridRect: CGRect) {
      let rowHeight: CGFloat = 11.5
      let startY = gridRect.maxY + 2
      let font = NSFont.monospacedSystemFont(ofSize: 7.2, weight: .regular)
      let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
      
      let rowLabels = ["A", "B", "C", "D", "E"]
      ctx.setStrokeColor(NSColor.black.cgColor)
      ctx.setLineWidth(0.6)
      
      for (idx, letter) in rowLabels.enumerated() {
          let y = startY + CGFloat(idx) * rowHeight
          letter.draw(at: CGPoint(x: gridRect.minX - 18, y: y + 1.5), withAttributes: attrs)
          ctx.stroke(CGRect(x: gridRect.minX, y: y, width: gridRect.width, height: rowHeight))
      }
      
      for step in 0...20 {
          let x = gridRect.minX + (CGFloat(step) / 20.0) * gridRect.width
          "\(21 - step)".draw(at: CGPoint(x: x - 4, y: startY + 1.5), withAttributes: attrs)
      }
      
      for z in 0...10 {
          let x = gridRect.minX + (CGFloat(z) / 10.0) * gridRect.width
          "\(11 - z)".draw(at: CGPoint(x: x - 4, y: startY + rowHeight + 1.5), withAttributes: attrs)
      }
      
      let rowCLabels = ["19","18","17","B","15","14","13","12","11","10","9","8","M","6","5","4","3","2","1","A"]
      for (i, lbl) in rowCLabels.enumerated() {
          let logE = 1.05 + Double(i) * 0.102
          if logE <= 3.02 {
              let x = gridRect.minX + (CGFloat(logE) / 3.0) * gridRect.width
              lbl.draw(at: CGPoint(x: x - 3.5, y: startY + rowHeight * 2 + 1.5), withAttributes: attrs)
          }
      }
      
      for i in 0..<10 {
          let logE = 1.05 + Double(i) * 0.216
          let x = gridRect.minX + (CGFloat(logE) / 3.0) * gridRect.width
          "\(10 - i)".draw(at: CGPoint(x: x - 3.5, y: startY + rowHeight * 3 + 1.5), withAttributes: attrs)
      }
      
      for i in 0..<8 {
          let logE = 0.90 + Double(i) * 0.30
          let x = gridRect.minX + (CGFloat(logE) / 3.0) * gridRect.width
          "\(8 - i)".draw(at: CGPoint(x: x - 3, y: startY + rowHeight * 4 + 1.5), withAttributes: attrs)
      }
      
      let logEY = startY + rowHeight * 5 + 3
      for z in 0...10 {
          let logE = Double(z) * 0.3
          let x = gridRect.minX + (CGFloat(z) / 10.0) * gridRect.width
          String(format: "%.1f", logE).draw(at: CGPoint(x: x - 6, y: logEY), withAttributes: attrs)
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
      
      // 2. Pinned Comparison Curves (Teal, Purple, Orange dashed lines + legend)
      let overlayColors: [NSColor] = [.systemTeal, .systemPurple, .systemOrange]
      for (cIdx, pinned) in pinnedCurves.enumerated() {
          let color = overlayColors[cIdx % overlayColors.count].darkerColor
          let screenPts = pinned.points.map { toScreen($0) }
          guard !screenPts.isEmpty else { continue }
          
          ctx.saveGState()
          ctx.setStrokeColor(color.withAlphaComponent(0.8).cgColor)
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
          
          let legendY = gridRect.minY + 26 + CGFloat(cIdx) * 12
          let legendAttrs: [NSAttributedString.Key: Any] = [
              .font: NSFont.systemFont(ofSize: 8.5, weight: .medium),
              .foregroundColor: color
          ]
          "— Pinned: \(pinned.label)".draw(at: CGPoint(x: gridRect.minX + 10, y: legendY), withAttributes: legendAttrs)
      }
      
      // 3. Active Measured Total Density curve (Red)
      let pts = rows.compactMap { r -> CGPoint? in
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
      
      // 5. Kodak SE-1 Contrast Index Chord (Blue solid line) & Summary Badge
      var badgeParts: [String] = []
      if let ci = analysis.contrastIndexData {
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
          
          badgeParts.append(String(format: "C.I. %.2f", ci.contrastIndex))
      }
      
      if let gIlford = analysis.ilfordGBar {
          badgeParts.append(String(format: "Ilford Ḡ %.2f", gIlford))
      }
      if let g = analysis.gammaData {
          badgeParts.append(String(format: "γ %.2f", g.gamma))
      }
      if let dr = analysis.densityRange {
          badgeParts.append(String(format: "ΔD %.2f", dr))
      }
      badgeParts.append("EI \(analysis.recommendedEI ?? metadata.testedEI)")
      
      if !badgeParts.isEmpty {
          let badgeText = badgeParts.joined(separator: "  |  ")
          badgeText.draw(
              at: CGPoint(x: gridRect.minX + 10, y: gridRect.minY + 10),
              withAttributes: [.font: NSFont.boldSystemFont(ofSize: 9.5), .foregroundColor: NSColor.systemBlue]
          )
      }
  }
}

private extension NSColor {
  var darkerColor: NSColor {
      usingColorSpace(.sRGB)?.blended(withFraction: 0.35, of: .black) ?? self
  }
}
*/
