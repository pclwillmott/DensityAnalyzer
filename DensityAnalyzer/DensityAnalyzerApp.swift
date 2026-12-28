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
//   27/12/2026  Paul Willmott - Wired Create Project Assistant, Graph Paper
//                               toggle, Development Assistant & Workflow
//                               Assistant in Tools menu & Light Mode lock
//   28/12/2026  Paul Willmott - Moved Step Wedge generator & print action to
//                               standalone Tools -> Create Step Wedge window
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

final class AppTerminationDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  var onShouldTerminate: (() -> Bool)?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.appearance = NSAppearance(named: .aqua)
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let shouldTerminate = onShouldTerminate else { return .terminateNow }
    return shouldTerminate() ? .terminateNow : .terminateCancel
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    guard let shouldTerminate = onShouldTerminate else { return true }
    return shouldTerminate()
  }
}

struct AnalyzerDocumentState {
  let isSensitometric: Bool
  let mode: WedgeStepMode
  let basePlusFog: String
  let rows: [ZoneDensityRow]
  let analysis: CurveAnalysisResult
  let metadata: RollMetadata
  let pinnedCurves: [PinnedCurveTest]
  let onImportCSV: () -> Void
}

struct AnalyzerStateKey: FocusedValueKey {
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
  @NSApplicationDelegateAdaptor(AppTerminationDelegate.self) private var appDelegate
  @State private var store = ProjectStore()
  @State private var lensStore = LensLibraryStore()
  @State private var workflowStore = DevelopmentWorkflowStore()
  @State private var showGraphPaper: Bool = true
  @FocusedValue(\.analyzerState) private var activeState
  @Environment(\.openWindow) private var openWindow

  var body: some Scene {
    Window("Film Density & EI Analyzer", id: "main") {
      ContentView(store: store, lensStore: lensStore, showGraphPaper: $showGraphPaper)
        .navigationTitle(windowTitle)
        .onAppear {
          NSApp.appearance = NSAppearance(named: .aqua)
          appDelegate.onShouldTerminate = {
            store.confirmDiscardIfNeeded()
          }
          if let mainWindow = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" }) ?? NSApp.mainWindow {
            mainWindow.delegate = appDelegate
          }
        }
        .onOpenURL { url in
          if url.pathExtension.lowercased() == "densityproj" {
            store.openProject(from: url)
          }
        }
    }
    .defaultSize(width: 1360, height: 740)
    .commands {
      CommandGroup(replacing: .appInfo) {
        Button("About Film Density & EI Analyzer") {
          openWindow(id: "about")
        }
      }

      CommandGroup(replacing: .newItem) {
        Button("New Project…") {
          store.beginNewProjectFlow()
        }
        .keyboardShortcut("n", modifiers: .command)

        Button("Open Project…") {
          store.openProject()
        }
        .keyboardShortcut("o", modifiers: .command)

        Divider()

        Button(store.project?.calibrationTask.isSensitometric == false ? "New Roll in Project" : "New Dataset in Project") {
          store.addNewDataset()
        }
        .keyboardShortcut("t", modifiers: .command)
        .disabled(store.project == nil)
      }

      CommandGroup(replacing: .saveItem) {
        Button("Close Project") {
          store.closeProject()
        }
        .keyboardShortcut("w", modifiers: [.command, .shift])
        .disabled(store.project == nil)

        Divider()

        Button("Save Project") {
          store.saveProject()
        }
        .keyboardShortcut("s", modifiers: .command)
        .disabled(store.project == nil)

        Button("Save Project As…") {
          store.saveProjectAs()
        }
        .keyboardShortcut("s", modifiers: [.command, .shift])
        .disabled(store.project == nil)

        Divider()

        Button("Import CSV Dataset…") {
          store.importCSVAsDataset()
        }
        .keyboardShortcut("i", modifiers: [.command, .shift])
        .disabled(store.project?.calibrationTask.isSensitometric == false)

        Button("Export Active Dataset CSV…") {
          if let state = activeState {
            RollCSVManager.exportCSV(
              mode: state.mode,
              metadata: state.metadata,
              basePlusFog: state.basePlusFog,
              rows: state.rows,
              analysis: state.analysis
            )
          }
        }
        .disabled(activeState?.isSensitometric != true)
      }
      CommandGroup(replacing: .printItem) {
        Button("Print Plotted Sheet…") {
          if let state = activeState {
            ReportPDFExporter.printGraphPaper(
              rows: state.rows,
              analysis: state.analysis,
              metadata: state.metadata,
              pinnedCurves: state.pinnedCurves,
              blankOnly: false
            )
          }
        }
        .keyboardShortcut("p", modifiers: .command)
        .disabled(activeState?.isSensitometric != true)

        Button("Print Blank Graph Paper…") {
          if let state = activeState {
            ReportPDFExporter.printGraphPaper(
              rows: state.rows,
              analysis: state.analysis,
              metadata: state.metadata,
              pinnedCurves: [],
              blankOnly: true
            )
          }
        }
        .keyboardShortcut("p", modifiers: [.command, .option])
        .disabled(activeState?.isSensitometric != true)
      }

      CommandGroup(after: .toolbar) {
        Toggle("Show Graph Paper", isOn: $showGraphPaper)
          .keyboardShortcut("g", modifiers: [.command, .option])
          .disabled(store.project?.calibrationTask.isSensitometric != true)
      }

      CommandMenu("Tools") {
        Button("Create Step Wedge…") {
          openWindow(id: "create-step-wedge")
        }
        .keyboardShortcut("w", modifiers: [.command, .option])

        Divider()

        Button("Development Assistant…") {
          openWindow(id: "dev-assistant")
        }
        .keyboardShortcut("d", modifiers: [.command, .shift])

        Button("Development Workflow Assistant…") {
          openWindow(id: "workflow-editor")
        }
        .keyboardShortcut("d", modifiers: [.command, .option])

        Divider()

        Button("Reciprocity Cheat Sheet…") {
          openWindow(id: "reciprocity")
        }
        .keyboardShortcut("r", modifiers: [.command, .shift])
      }

      CommandGroup(after: .windowList) {
        Button("Show Main Window") {
          openWindow(id: "main")
        }
        .keyboardShortcut("0", modifiers: .command)
      }

      CommandGroup(replacing: .help) {
        Button("Film Density & EI Analyzer Help") {
          ManualPDFExporter.openManualInPreview()
        }
        .keyboardShortcut("?", modifiers: .command)
      }
    }

    Settings {
      LensManagerView(lensStore: lensStore)
    }

    Window("Create Step Wedge", id: "create-step-wedge") {
      CreateStepWedgeView(lensStore: lensStore)
    }
    .windowResizability(.contentSize)

    Window("Darkroom Development Assistant", id: "dev-assistant") {
      DevelopmentAssistantView(workflowStore: workflowStore, projectStore: store)
    }
    .windowResizability(.contentSize)

    Window("Development Workflow Assistant", id: "workflow-editor") {
      DevelopmentWorkflowEditorView(workflowStore: workflowStore, projectStore: store)
    }
    .windowResizability(.contentSize)

    Window("Reciprocity Failure Cheat Sheet", id: "reciprocity") {
      ReciprocityCheatSheetView(
        initialFilmStock: store.activeDataset?.metadata.filmStock ?? "Ilford FP4 Plus 125"
      )
    }
    .windowResizability(.contentSize)

    Window("About Film Density & EI Analyzer", id: "about") {
      AboutView()
    }
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentSize)
  }

  private var windowTitle: String {
    guard let proj = store.project else {
      return "Film Density & EI Analyzer"
    }
    let editedSuffix = store.hasUnsavedChanges ? " — Edited" : ""
    return "\(proj.name)\(editedSuffix)"
  }
}
