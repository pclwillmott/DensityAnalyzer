// -----------------------------------------------------------------------------
// ContentView.swift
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
//   24/12/2026  Paul Willmott - ContentView.swift created
//   27/12/2026  Paul Willmott - Added Project Launcher, Create Project Assistant
//                               sheet, Develop Negative 2-panel mode, and
//                               toggleable Graph Paper canvas
//   28/12/2026  Paul Willmott - Default & reset selectedTab to .parameters and
//                               moved Camera Exposure tab to standalone view
//   28/12/2026  Paul Willmott - Added Timer & Export PDF buttons to top action
//                               bar and field-tool shortcuts on Project Launcher
//   28/12/2026  Paul Willmott - Routed .filmworkflow documents to FilmWorkflowView,
//                               removed .developNegative branching & added
//                               Create Film Workflow export from calibrations
//   28/12/2026  Paul Willmott - Presented NewFilmWorkflowAssistantView sheet
//                               before saving new .filmworkflow files
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

enum CenterPanelTab: String, CaseIterable, Identifiable {
  case parameters = "Parameters"
  case data = "Dataset Data"

  var id: String { rawValue }
}

struct ContentView: View {
  @Bindable var store: ProjectStore
  @Bindable var lensStore: LensLibraryStore
  @Binding var showGraphPaper: Bool

  @Environment(\.openWindow) private var openWindow
  @State private var showSidebar: Bool = true
  @State private var selectedTab: CenterPanelTab = .parameters

  @State private var analyzedRows: [ZoneDensityRow] = []
  @State private var analysisResult: CurveAnalysisResult = DensityAnalyzerEngine.analyze(
    mode: .elevenStep,
    basePlusFogText: "0.11",
    rawInputs: [:],
    testedEI: 125
  ).result
  @State private var overlayCurves: [PinnedCurveTest] = []

  var body: some View {
    Group {
      if let workflow = store.filmWorkflow {
        FilmWorkflowView(store: store, workflow: workflow)
      } else if let project = store.project, let dataset = store.activeDataset {
        VStack(spacing: 0) {
          topActionBar(project: project, dataset: dataset)
          Divider()

          HSplitView {
            if showSidebar {
              ProjectSidebarView(store: store, project: project)
                .frame(minWidth: 235, idealWidth: 265, maxWidth: 380)
            }

            centerPanel(project: project, dataset: dataset)
              .frame(
                minWidth: 380,
                idealWidth: 490,
                maxWidth: showGraphPaper ? 760 : .infinity
              )

            if showGraphPaper {
              GraphPaperCanvas(
                rows: analyzedRows,
                analysis: analysisResult,
                metadata: dataset.metadata,
                pinnedCurves: overlayCurves,
                calibrationTask: project.calibrationTask,
                showBlankPaperOnly: false
              )
              .aspectRatio(612.0 / 792.0, contentMode: .fit)
              .shadow(radius: 3)
              .padding(12)
              .frame(minWidth: 420, idealWidth: 620, maxWidth: .infinity, maxHeight: .infinity)
              .background(Color(NSColor.underPageBackgroundColor))
            }
          }
        }
      } else {
        projectLauncherView
      }
    }
    .frame(minWidth: 960, minHeight: 680)
    .sheet(isPresented: $store.isShowingNewProjectAssistant) {
      NewProjectAssistantView(store: store)
    }
    .sheet(isPresented: $store.isShowingNewFilmWorkflowAssistant) {
      NewFilmWorkflowAssistantView(store: store)
    }
    .onAppear { recalculateAll() }
    .onChange(of: store.project?.id) {
      selectedTab = .parameters
    }
    .onChange(of: store.project) { recalculateAll() }
    .focusedSceneValue(\.analyzerState, currentDocumentState)
  }

  private var currentDocumentState: AnalyzerDocumentState? {
    guard store.filmWorkflow == nil,
          let dataset = store.activeDataset else { return nil }
    return AnalyzerDocumentState(
      mode: dataset.wedgeMode,
      basePlusFog: dataset.basePlusFog,
      rows: analyzedRows,
      analysis: analysisResult,
      metadata: dataset.metadata,
      pinnedCurves: overlayCurves,
      onImportCSV: { store.importCSVAsDataset() }
    )
  }
  private var projectLauncherView: some View {
    let recentURLs = NSDocumentController.shared.recentDocumentURLs.filter { url in
      let ext = url.pathExtension.lowercased()
      return (ext == "densityproj" || ext == "filmworkflow") && FileManager.default.fileExists(atPath: url.path)
    }

    return VStack(spacing: 22) {
      Spacer()

      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .interpolation(.high)
        .aspectRatio(contentMode: .fit)
        .frame(width: 240, height: 240)

      VStack(spacing: 6) {
        Text("Film Density & EI Analyzer")
          .font(.largeTitle.bold())
        Text("Black-and-white sensitometry, film workflows, and darkroom development timer.")
          .font(.subheadline)
          .foregroundColor(.secondary)
      }

      HStack(spacing: 12) {
        Button {
          store.beginNewProjectFlow()
        } label: {
          Label("New Calibration Project…", systemImage: "chart.xyaxis.line")
            .frame(minWidth: 185)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)

        Button {
          store.beginNewFilmWorkflowFlow()
        } label: {
          Label("New Film Workflow…", systemImage: "film.stack")
            .frame(minWidth: 175)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)

        Button {
          store.openDocument()
        } label: {
          Label("Open…", systemImage: "folder")
            .frame(minWidth: 115)
        }
        .controlSize(.large)
      }

      HStack(spacing: 12) {
        Button {
          openWindow(id: "create-step-wedge")
        } label: {
          Label("Create Step Wedge…", systemImage: "camera.aperture")
        }
        .controlSize(.regular)

        Button {
          openWindow(id: "reciprocity")
        } label: {
          Label("Reciprocity Cheat Sheet…", systemImage: "clock.arrow.circlepath")
        }
        .controlSize(.regular)
      }

      if !recentURLs.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          Text("RECENT FILES")
            .font(.caption2.bold())
            .foregroundColor(.secondary)
            .padding(.horizontal, 4)

          VStack(spacing: 4) {
            ForEach(recentURLs.prefix(5), id: \.self) { url in
              let isWorkflow = url.pathExtension.lowercased() == "filmworkflow"
              Button {
                store.openDocument(from: url)
              } label: {
                HStack(spacing: 8) {
                  Image(systemName: isWorkflow ? "film.stack" : "doc.text")
                    .foregroundColor(isWorkflow ? .teal : .accentColor)
                  Text(url.deletingPathExtension().lastPathComponent)
                    .font(.callout.weight(.medium))
                  Spacer()
                  Text(isWorkflow ? "Film Workflow" : "Calibration")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                  RoundedRectangle(cornerRadius: 6)
                    .fill(Color(NSColor.controlBackgroundColor))
                )
              }
              .buttonStyle(.plain)
            }
          }
        }
        .frame(width: 440)
        .padding(.top, 6)
      }

      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(NSColor.windowBackgroundColor))
  }
  private func topActionBar(project: DensityProject, dataset: DensityDataset) -> some View {
    HStack(spacing: 10) {
      Button {
        withAnimation(.easeInOut(duration: 0.15)) { showSidebar.toggle() }
      } label: {
        Image(systemName: "sidebar.left")
      }
      .help("Toggle Project Sidebar")

      Label(project.calibrationTask.shortTitle, systemImage: project.calibrationTask.systemImage)
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.accentColor.opacity(0.14))
        .foregroundColor(.accentColor)
        .cornerRadius(5)

      Text(dataset.displayTitle)
        .font(.headline)
        .lineLimit(1)

      Text("•  \(dataset.metadata.formattedSummary)")
        .font(.subheadline)
        .foregroundColor(.secondary)
        .lineLimit(1)

      Spacer(minLength: 0)

      Button {
        _ = store.exportCalibrationToFilmWorkflow(
          analysis: analysisResult,
          overlayCurves: overlayCurves
        )
      } label: {
        Label("Create Film Workflow…", systemImage: "film.stack")
          .font(.caption.weight(.medium))
      }
      .help("Save calibrated EI, time & temperature curve as a .filmworkflow file")

      Button {
        ReportPDFExporter.exportGraphPaperPDF(
          rows: analyzedRows,
          analysis: analysisResult,
          metadata: dataset.metadata,
          pinnedCurves: overlayCurves,
          blankOnly: false
        )
      } label: {
        Label("Export PDF…", systemImage: "arrow.down.doc")
          .font(.caption.weight(.medium))
      }
      .help("Export Plotted Curve as PDF (⇧⌘E)")

      Toggle(isOn: $showGraphPaper) {
        Label("Graph Paper", systemImage: "chart.xyaxis.line")
          .font(.caption.weight(.medium))
      }
      .toggleStyle(.button)
      .help("Show or hide the Curve Plotting Graph Paper")
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
  }

  private func centerPanel(project: DensityProject, dataset: DensityDataset) -> some View {
    VStack(spacing: 0) {
      Picker("Center Tab", selection: $selectedTab) {
        ForEach(CenterPanelTab.allCases) { tab in
          Text(tab.rawValue).tag(tab)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .padding(.horizontal, 12)
      .padding(.vertical, 8)

      Divider()

      Group {
        switch selectedTab {
        case .parameters:
          ParametersTabView(store: store, project: project, dataset: dataset)
        case .data:
          DensityDataTabView(store: store, dataset: dataset, analyzedRows: analyzedRows)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      Divider()

      DiagnosticsBarView(
        project: project,
        dataset: dataset,
        analysisResult: analysisResult,
        overlayCurves: overlayCurves
      )
    }
  }
  private func recalculateAll() {
    guard let project = store.project, let active = store.activeDataset else {
      analyzedRows = []
      overlayCurves = []
      return
    }

    let output = DensityAnalyzerEngine.analyze(
      mode: active.wedgeMode,
      basePlusFogText: active.basePlusFog,
      rawInputs: active.rawInputs,
      testedEI: active.metadata.testedEI
    )
    analyzedRows = output.rows
    analysisResult = output.result

    overlayCurves = project.datasets
      .filter { $0.id != active.id && $0.isOverlayed }
      .compactMap { ds -> PinnedCurveTest? in
        let res = DensityAnalyzerEngine.analyze(
          mode: ds.wedgeMode,
          basePlusFogText: ds.basePlusFog,
          rawInputs: ds.rawInputs,
          testedEI: ds.metadata.testedEI
        )
        let pts = res.rows.filter { !$0.isBasePlusFog }.compactMap { r -> CGPoint? in
          guard let raw = r.rawDensity else { return nil }
          return CGPoint(x: r.logE, y: raw)
        }.sorted { $0.x < $1.x }

        guard !pts.isEmpty else { return nil }
        let ci = res.result.contrastIndexData?.contrastIndex ?? 0.0
        let mins = DevTimeFormatter.parseMinutes(from: ds.metadata.devTime) ?? 0.0
        let summary = ds.metadata.formattedSummary
        let label = summary.isEmpty ? ds.displayTitle : summary

        return PinnedCurveTest(
          id: ds.id,
          label: label,
          devTimeMinutes: mins,
          temperatureC: ds.metadata.temperatureC,
          testedEI: ds.metadata.testedEI,
          contrastIndex: ci,
          ilfordGBar: res.result.ilfordGBar,
          isoLogEm: res.result.isoPointData?.relativeLogEm,
          isoDeltaD: res.result.isoPointData?.deltaD,
          points: pts
        )
      }
  }
}
