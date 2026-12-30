// -----------------------------------------------------------------------------
// ReportPDFExporter.swift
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
//   24/12/2026  Paul Willmott - ReportPDFExporter.swift created
//   27/12/2026  Paul Willmott - Added Ilford G-bar & ISO 6 point m/n summary
//                               to PDF report & 2-space indentation
//   30/12/2026  Paul Willmott - Standardized FilmStripMetadata & Film Strip
//                               terminology and matched CurveAnalysisResult
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum ReportPDFExporter {
  @MainActor
  static func exportReportPDF(
    rows: [ZoneDensityRow],
    analysis: CurveAnalysisResult,
    metadata: FilmStripMetadata,
    pinnedCurves: [PinnedCurveTest],
    calibrationTask: CalibrationTask
  ) {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.pdf]
    let safeStock = metadata.filmStock.replacingOccurrences(of: "/", with: "-")
    panel.nameFieldStringValue = "H&D Curve Report - \(safeStock).pdf"
    panel.title = "Export H&D Curve PDF"

    guard panel.runModal() == .OK, let url = panel.url else { return }

    let pageSize = CGSize(width: 612, height: 792)
    let reportView = PrintableReportView(
      rows: rows,
      analysis: analysis,
      metadata: metadata,
      pinnedCurves: pinnedCurves,
      calibrationTask: calibrationTask
    )
    .frame(width: pageSize.width, height: pageSize.height)

    renderViewToPDF(reportView, size: pageSize, to: url)
  }

  @MainActor
  static func exportBlankPaperPDF() {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.pdf]
    panel.nameFieldStringValue = "Blank Sensitometry Graph Paper.pdf"
    panel.title = "Export Blank Graph Paper PDF"

    guard panel.runModal() == .OK, let url = panel.url else { return }

    let pageSize = CGSize(width: 612, height: 792)
    let dummyMeta = FilmStripMetadata(
      rollNumber: "",
      testDate: .now,
      filmStock: "",
      testedEI: 125,
      developer: "",
      devTime: "",
      temperatureC: 20.0
    )
    let blankAnalysis = CurveAnalysisResult(
      basePlusFog: 0.0,
      zoneINet: nil,
      zoneVIIINet: nil,
      dMaxNet: nil,
      densityRange: nil,
      averageGradient: nil,
      ilfordGBar: nil,
      shoulderSlope: nil,
      recommendedEI: nil,
      contrastIndexData: nil,
      gammaData: nil,
      isoPointData: nil,
      speedVerdict: "",
      developmentVerdict: "",
      paperGradeVerdict: "",
      shoulderVerdict: ""
    )
    let blankView = GraphPaperCanvas(
      rows: [],
      analysis: blankAnalysis,
      metadata: dummyMeta,
      pinnedCurves: [],
      calibrationTask: .developmentTime,
      showBlankPaperOnly: true
    )
    .frame(width: pageSize.width, height: pageSize.height)

    renderViewToPDF(blankView, size: pageSize, to: url)
  }

  @MainActor
  private static func renderViewToPDF<V: View>(_ view: V, size: CGSize, to url: URL) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0

    var mediaBox = CGRect(origin: .zero, size: size)
    guard let consumer = CGDataConsumer(url: url as CFURL),
          let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
      return
    }

    renderer.render { _, renderCallback in
      pdfContext.beginPDFPage(nil)
      renderCallback(pdfContext)
      pdfContext.endPDFPage()
      pdfContext.closePDF()
    }
  }
}

private struct PrintableReportView: View {
  let rows: [ZoneDensityRow]
  let analysis: CurveAnalysisResult
  let metadata: FilmStripMetadata
  let pinnedCurves: [PinnedCurveTest]
  let calibrationTask: CalibrationTask

  var body: some View {
    let hasBF = rows.first(where: { $0.isBasePlusFog })?.rawDensity != nil

    VStack(spacing: 8) {
      GraphPaperCanvas(
        rows: rows,
        analysis: analysis,
        metadata: metadata,
        pinnedCurves: pinnedCurves,
        calibrationTask: calibrationTask,
        showBlankPaperOnly: false
      )
      .frame(height: 550)

      Divider().padding(.horizontal, 24)

      VStack(alignment: .leading, spacing: 4) {
        Text("SENSITOMETRIC SUMMARY & STEP READINGS")
          .font(.system(size: 9, weight: .bold))
          .foregroundColor(.black)

        HStack(spacing: 16) {
          Text("B+F: \(hasBF ? String(format: "%.2f", analysis.basePlusFog) : "—")")
          Text("Kodak C.I.: \(analysis.contrastIndexData != nil ? String(format: "%.2f", analysis.contrastIndexData!.contrastIndex) : "—")")
          Text("Ilford Ḡ: \(analysis.ilfordGBar != nil ? String(format: "%.2f", analysis.ilfordGBar!) : "—")")
          Text("ISO Speed: \(analysis.recommendedEI != nil ? "EI \(analysis.recommendedEI!)" : "—")")
        }
        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
        .foregroundColor(.black)

        let dataRows = rows.filter { !$0.isBasePlusFog }
        let half = (dataRows.count + 1) / 2
        HStack(alignment: .top, spacing: 20) {
          tableColumn(Array(dataRows.prefix(half)))
          tableColumn(Array(dataRows.dropFirst(half)))
        }
      }
      .padding(.horizontal, 28)
      .padding(.bottom, 16)
    }
    .background(Color.white)
  }

  private func tableColumn(_ slice: [ZoneDensityRow]) -> some View {
    VStack(spacing: 1.5) {
      HStack {
        Text("Step / Zone").frame(width: 78, alignment: .leading)
        Text("log E").frame(width: 38, alignment: .trailing)
        Text("Raw D").frame(width: 44, alignment: .trailing)
        Text("Net D").frame(width: 44, alignment: .trailing)
      }
      .font(.system(size: 7.5, weight: .bold, design: .monospaced))
      .foregroundColor(.black.opacity(0.75))

      ForEach(slice) { r in
        HStack {
          Text(r.stepLabel).frame(width: 78, alignment: .leading)
          Text(String(format: "%.2f", r.logE)).frame(width: 38, alignment: .trailing)
          Text(r.rawDensity != nil ? String(format: "%.2f", r.rawDensity!) : "—").frame(width: 44, alignment: .trailing)
          Text(r.netDensity != nil ? String(format: "%.2f", r.netDensity!) : "—").frame(width: 44, alignment: .trailing)
        }
        .font(.system(size: 7.5, design: .monospaced))
        .foregroundColor(.black)
      }
    }
  }
}

