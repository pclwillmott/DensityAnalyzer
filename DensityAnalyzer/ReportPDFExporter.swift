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
//     24/12/2026  Paul Willmott - ReportPDFExporter.swift created
// -----------------------------------------------------------------------------

import AppKit
import UniformTypeIdentifiers

enum ReportPDFExporter {
    @MainActor
    static func exportGraphPaperPDF(
        rows: [ZoneDensityRow],
        analysis: CurveAnalysisResult,
        metadata: RollMetadata,
        pinnedCurves: [PinnedCurveTest] = [],
        blankOnly: Bool = false
    ) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = blankOnly
            ? "Curve-Plotting-Graph-Paper.pdf"
            : "Plotted-Sensitometry-Curve.pdf"
        panel.title = blankOnly ? "Export Blank Graph Paper PDF" : "Export Plotted Curve PDF"
        
        guard panel.runModal() == .OK, let url = panel.url else { return }
        
        let view = CurveGraphPaperNSView(
            rows: rows,
            analysis: analysis,
            metadata: metadata,
            pinnedCurves: pinnedCurves,
            blankOnly: blankOnly
        )
        let pdfData = view.dataWithPDF(inside: view.bounds)
        try? pdfData.write(to: url)
    }
    
    @MainActor
    static func printGraphPaper(
        rows: [ZoneDensityRow],
        analysis: CurveAnalysisResult,
        metadata: RollMetadata,
        pinnedCurves: [PinnedCurveTest] = [],
        blankOnly: Bool = false
    ) {
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.paperSize = NSSize(width: 612, height: 792) // US Letter
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .fit
        
        let view = CurveGraphPaperNSView(
            rows: rows,
            analysis: analysis,
            metadata: metadata,
            pinnedCurves: pinnedCurves,
            blankOnly: blankOnly
        )
        let operation = NSPrintOperation(view: view, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            operation.run()
        }
    }
}
