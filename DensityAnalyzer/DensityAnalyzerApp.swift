//
//  DensityAnalyzerApp.swift
//  DensityAnalyzer
//

import SwiftUI
import AppKit

final class AppTerminationDelegate: NSObject, NSApplicationDelegate {
    var onShouldTerminate: (() -> Bool)?
    
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let shouldTerminate = onShouldTerminate else { return .terminateNow }
        return shouldTerminate() ? .terminateNow : .terminateCancel
    }
}

struct AnalyzerDocumentState {
    let mode: WedgeStepMode
    let basePlusFog: String
    let rows: [ZoneDensityRow]
    let analysis: CurveAnalysisResult
    let metadata: RollMetadata
    let pinnedCurves: [PinnedCurveTest]
    let exposureSteps: [ExposureStep]
    let lensName: String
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
    @FocusedValue(\.analyzerState) private var activeState
    @Environment(\.openWindow) private var openWindow
    
    var body: some Scene {
        Window("Film Density & EI Analyzer", id: "main") {
            ContentView(store: store, lensStore: lensStore)
                .navigationTitle(windowTitle)
                .onAppear {
                    appDelegate.onShouldTerminate = {
                        store.confirmDiscardIfNeeded()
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
                Button("New Project") {
                    store.newProject()
                }
                .keyboardShortcut("n", modifiers: .command)
                
                Button("Open Project…") {
                    store.openProject()
                }
                .keyboardShortcut("o", modifiers: .command)
                
                Divider()
                
                Button("New Dataset in Project") {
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
              .disabled(activeState == nil)
          }
          
          CommandGroup(replacing: .printItem) {
              Button("Print Step Wedge…") {
                  if let state = activeState {
                      StepWedgePDFExporter.printSheet(
                          steps: state.exposureSteps,
                          metadata: state.metadata,
                          lensName: state.lensName
                      )
                  }
              }
              .keyboardShortcut("p", modifiers: [.command, .control])
              .disabled(activeState == nil)
              
              Divider()
              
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
              .disabled(activeState == nil)
              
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
              .disabled(activeState == nil)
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
