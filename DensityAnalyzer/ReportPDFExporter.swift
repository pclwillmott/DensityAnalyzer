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
