// -----------------------------------------------------------------------------
// DensityAnalyzerApp.swift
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
//   24/12/2026  Paul Willmott - DensityAnalyzerApp.swift created
//   27/12/2026  Paul Willmott - Added Project New/Open/Save/Close commands,
//                               Darkroom Development Assistant window, Graph
//                               Paper toggle & 2-space indentation
//   28/12/2026  Paul Willmott - Added New Film Workflow…, Export Film Workflow…,
//                               Start Darkroom Timer…, and Tools -> Create Step
//                               Wedge… window
//   30/12/2026  Paul Willmott - Added Settings scene (Process Templates & Camera
//                               Lenses), File -> Open Recent submenu & Finder
//                               file-open delegate wiring
//   30/12/2026  Paul Willmott - Standardized Darkroom Timer, Film Strip &
//                               ProcessTemplateStore naming and wired
//                               pendingSettingsLensID & ManualPDFExporter
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
  weak var store: ProjectStore?

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let store else { return .terminateNow }
    return store.confirmDiscardIfNeeded() ? .terminateNow : .terminateCancel
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    guard let firstURL = urls.first else { return }
    Task { @MainActor in
      store?.openDocument(from: firstURL)
    }
  }
}

struct AnalyzerDocumentState {
  let mode: WedgeStepMode
  let basePlusFog: String
  let rows: [ZoneDensityRow]
  let analysis: CurveAnalysisResult
  let metadata: FilmStripMetadata
  let pinnedCurves: [PinnedCurveTest]
  let onImportCSV: () -> Void
  let onExportFilmWorkflow: () -> Void
}

private struct AnalyzerStateKey: FocusedValueKey {
  typealias Value = AnalyzerDocumentState
}

extension FocusedValues {
  var analyzerState: AnalyzerDocumentState? {
    get { self[AnalyzerStateKey.self] }
    set { self[AnalyzerStateKey.self] = newValue }
  }
}

@main
struct DensityAnalyzerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
  @State private var store = ProjectStore()
  @State private var lensStore = LensLibraryStore()
  @State private var workflowStore = ProcessTemplateStore()
  @State private var showGraphPaper: Bool = true
  @State private var recentURLs: [URL] = NSDocumentController.shared.recentDocumentURLs

  @FocusedValue(\.analyzerState) private var analyzerState
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  var body: some Scene {
    WindowGroup(id: "main-workspace") {
      ContentView(
        store: store,
        lensStore: lensStore,
        workflowStore: workflowStore,
        showGraphPaper: $showGraphPaper
      )
      .navigationTitle(windowTitle)
      .onAppear {
        appDelegate.store = store
        recentURLs = NSDocumentController.shared.recentDocumentURLs
        if lensStore.pendingSettingsLensID != nil {
          openSettings()
        }
      }
      .onChange(of: lensStore.pendingSettingsLensID) {
        if lensStore.pendingSettingsLensID != nil {
          openSettings()
        }
      }
      .onChange(of: store.fileURL) {
        recentURLs = NSDocumentController.shared.recentDocumentURLs
      }
      .onOpenURL { url in
        store.openDocument(from: url)
        recentURLs = NSDocumentController.shared.recentDocumentURLs
      }
    }
    .defaultSize(width: 1380, height: 840)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Calibration Project…") {
          store.beginNewProjectFlow()
        }
        .keyboardShortcut("n", modifiers: [.command])

        Button("New Film Workflow…") {
          store.beginNewFilmWorkflowFlow()
        }
        .keyboardShortcut("n", modifiers: [.command, .shift])

        Button("New Film Strip in Project") {
          store.addNewFilmStrip()
        }
        .keyboardShortcut("t", modifiers: [.command])
        .disabled(store.project == nil)

        Divider()

        Button("Open…") {
          store.openDocument()
          recentURLs = NSDocumentController.shared.recentDocumentURLs
        }
        .keyboardShortcut("o", modifiers: [.command])

        Menu("Open Recent") {
          if recentURLs.isEmpty {
            Text("No Recent Files")
              .disabled(true)
          } else {
            ForEach(recentURLs, id: \.self) { url in
              Button(url.lastPathComponent) {
                store.openDocument(from: url)
                recentURLs = NSDocumentController.shared.recentDocumentURLs
              }
            }

            Divider()

            Button("Clear Menu") {
              NSDocumentController.shared.clearRecentDocuments(nil)
              recentURLs = []
            }
          }
        }
      }

      CommandGroup(replacing: .saveItem) {
        Button("Save") {
          _ = store.saveDocument()
          recentURLs = NSDocumentController.shared.recentDocumentURLs
        }
        .keyboardShortcut("s", modifiers: [.command])
        .disabled(!store.hasOpenDocument)

        Button("Save As…") {
          _ = store.saveDocumentAs()
          recentURLs = NSDocumentController.shared.recentDocumentURLs
        }
        .keyboardShortcut("s", modifiers: [.command, .shift])
        .disabled(!store.hasOpenDocument)

        Button("Close Document") {
          store.closeDocument()
        }
        .keyboardShortcut("w", modifiers: [.command])
        .disabled(!store.hasOpenDocument)

        Divider()

        Button("Export Film Workflow…") {
          analyzerState?.onExportFilmWorkflow()
        }
        .keyboardShortcut("e", modifiers: [.command, .option])
        .disabled(store.project == nil || analyzerState == nil)
      }

      CommandGroup(replacing: .importExport) {
        Button("Import Film Strip…") {
          if let state = analyzerState {
            state.onImportCSV()
          } else {
            store.importFilmStrip()
          }
        }
        .keyboardShortcut("i", modifiers: [.command])
        .disabled(store.filmWorkflow != nil || store.filmStrip != nil)

        Button("Export Film Strip…") {
          guard let state = analyzerState else { return }
          FilmStripCSVManager.exportCSV(
            mode: state.mode,
            metadata: state.metadata,
            basePlusFog: state.basePlusFog,
            rows: state.rows,
            analysis: state.analysis
          )
        }
        .keyboardShortcut("e", modifiers: [.command])
        .disabled(analyzerState == nil)

        Divider()

        Button("Export H&D Curve PDF…") {
          guard let state = analyzerState else { return }
          ReportPDFExporter.exportReportPDF(
            rows: state.rows,
            analysis: state.analysis,
            metadata: state.metadata,
            pinnedCurves: state.pinnedCurves,
            calibrationTask: store.project?.calibrationTask ?? .developmentTime
          )
        }
        .keyboardShortcut("p", modifiers: [.command])
        .disabled(analyzerState == nil)

        Button("Export Blank Graph Paper PDF…") {
          ReportPDFExporter.exportBlankPaperPDF()
        }
        .keyboardShortcut("b", modifiers: [.command, .shift])
      }

      CommandGroup(after: .toolbar) {
        Toggle("Show H&D Graph Paper", isOn: $showGraphPaper)
          .keyboardShortcut("g", modifiers: [.command, .option])
          .disabled(store.project == nil)
      }

      CommandMenu("Tools") {
        Button("Create Step Wedge…") {
          openWindow(id: "create-step-wedge")
        }
        .keyboardShortcut("k", modifiers: [.command, .shift])

        Divider()

        Button("Open Darkroom Timer…") {
          openWindow(id: "darkroom-timer")
        }
        .keyboardShortcut("d", modifiers: [.command, .shift])
      }

      CommandGroup(replacing: .help) {
        Button("Export User Manual PDF…") {
          ManualPDFExporter.exportManualPDF()
        }
        .keyboardShortcut("?", modifiers: [.command])
      }
    }

    Settings {
      SettingsView(workflowStore: workflowStore, lensStore: lensStore)
    }

    Window("Create Step Wedge", id: "create-step-wedge") {
      CreateStepWedgeView(lensStore: lensStore)
    }
    .defaultSize(width: 920, height: 640)

    Window("Darkroom Timer", id: "darkroom-timer") {
      DarkroomTimerView(workflowStore: workflowStore, projectStore: store)
    }
    .defaultSize(width: 920, height: 580)
  }

  private var windowTitle: String {
    guard let docTitle = store.activeDocumentTitle else {
      return "Film Density & EI Analyzer"
    }
    let edited = store.hasUnsavedChanges ? " — Edited" : ""
    return "\(docTitle)\(edited)"
  }
}

