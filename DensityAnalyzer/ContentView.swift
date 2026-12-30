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
//   27/12/2026  Paul Willmott - Added Project Launcher, Create Project Assistant,
//                               Parameters/Data 2-tab workspace, toggleable Graph
//                               Paper & 2-space indentation
//   28/12/2026  Paul Willmott - Added FilmWorkflowView routing, New Film
//                               Workflow sheet, Export Film Workflow button &
//                               unified Recent Files launcher
//   30/12/2026  Paul Willmott - Unified right-panel card backdrop, matched
//                               .headline headers, wired dataset & rows to
//                               SensitometricReadoutsCard & simplified welcome
//                               view to minimal Apple-style action card
//   30/12/2026  Paul Willmott - Standardized ProcessTemplateStore &
//                               importFilmStrip naming and restored US Letter
//                               (612:792) aspect ratio on GraphPaperCanvas
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

enum WorkspaceTab: String, CaseIterable, Identifiable {
  case parameters = "Parameters"
  case data = "Data"

  var id: String { rawValue }
}

struct ContentView: View {
  @Bindable var store: ProjectStore
  @Bindable var lensStore: LensLibraryStore
  @Bindable var workflowStore: ProcessTemplateStore
  @Binding var showGraphPaper: Bool

  @State private var selectedTab: WorkspaceTab = .parameters
  @State private var showSidebar: Bool = true
  var body: some View {
    Group {
      if let project = store.project, let dataset = store.activeDataset {
        let computed = DensityAnalyzerEngine.analyze(
          mode: dataset.wedgeMode,
          basePlusFogText: dataset.basePlusFog,
          rawInputs: dataset.rawInputs,
          testedEI: dataset.metadata.testedEI
        )
        let overlays = buildOverlayCurves(project: project, activeDatasetID: dataset.id)

        projectWorkspaceView(
          project: project,
          dataset: dataset,
          analyzedRows: computed.rows,
          analysisResult: computed.result,
          overlayCurves: overlays
        )
        .focusedSceneValue(
          \.analyzerState,
          AnalyzerDocumentState(
            mode: dataset.wedgeMode,
            basePlusFog: dataset.basePlusFog,
            rows: computed.rows,
            analysis: computed.result,
            metadata: dataset.metadata,
            pinnedCurves: overlays,
            onImportCSV: { store.importFilmStrip() },
            onExportFilmWorkflow: {
              let templateSnapshot = workflowStore.recommendedTemplate(for: dataset)
              _ = store.exportCalibrationToFilmWorkflow(
                analysis: computed.result,
                overlayCurves: overlays,
                templateSnapshot: templateSnapshot
              )
            }
          )
        )
      } else if let workflow = store.filmWorkflow {
        FilmWorkflowView(store: store, workflow: workflow)
          .focusedSceneValue(\.analyzerState, nil)
      } else if let strip = store.filmStrip {
        FilmStripEditorView(store: store, strip: strip)
          .focusedSceneValue(\.analyzerState, nil)
      } else {
        projectLauncherView
          .focusedSceneValue(\.analyzerState, nil)
      }
    }
    .frame(minWidth: 1020, minHeight: 660)
    .onChange(of: store.project?.id) {
      selectedTab = .parameters
    }
    .sheet(isPresented: $store.isShowingNewProjectAssistant) {
      NewProjectAssistantView(store: store)
    }
    .sheet(isPresented: $store.isShowingNewFilmWorkflowAssistant) {
      NewFilmWorkflowAssistantView(store: store, workflowStore: workflowStore)
    }
  }

  private func buildOverlayCurves(project: DensityProject, activeDatasetID: UUID) -> [PinnedCurveTest] {
    project.datasets
      .filter { $0.id != activeDatasetID && $0.isOverlayed }
      .compactMap { ds in
        let out = DensityAnalyzerEngine.analyze(
          mode: ds.wedgeMode,
          basePlusFogText: ds.basePlusFog,
          rawInputs: ds.rawInputs,
          testedEI: ds.metadata.testedEI
        )
        let pts = out.rows.filter { !$0.isBasePlusFog }.compactMap { r -> CGPoint? in
          guard let raw = r.rawDensity else { return nil }
          return CGPoint(x: r.logE, y: raw)
        }
        guard !pts.isEmpty else { return nil }
        let mins = DevTimeFormatter.parseMinutes(from: ds.metadata.devTime) ?? 10.0
        let ci = out.result.contrastIndexData?.contrastIndex ?? 0.56
        return PinnedCurveTest(
          id: ds.id,
          label: ds.displayTitle,
          devTimeMinutes: mins,
          temperatureC: ds.metadata.temperatureC,
          testedEI: ds.metadata.testedEI,
          contrastIndex: ci,
          ilfordGBar: out.result.ilfordGBar,
          isoLogEm: out.result.isoPointData?.relativeLogEm,
          isoDeltaD: out.result.isoPointData?.deltaD,
          points: pts
        )
      }
  }
  private func projectWorkspaceView(
    project: DensityProject,
    dataset: DensityDataset,
    analyzedRows: [ZoneDensityRow],
    analysisResult: CurveAnalysisResult,
    overlayCurves: [PinnedCurveTest]
  ) -> some View {
    VStack(spacing: 0) {
      topActionBar(dataset: dataset)
      Divider()

      HSplitView {
        if showSidebar {
          ProjectSidebarView(store: store, project: project)
            .frame(minWidth: 225, idealWidth: 250, maxWidth: 340)
        }

        VStack(spacing: 0) {
          Picker("Workspace Section", selection: $selectedTab) {
            ForEach(WorkspaceTab.allCases) { tab in
              Text(tab.rawValue).tag(tab)
            }
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
          .background(Color(NSColor.controlBackgroundColor))

          Divider()

          Group {
            switch selectedTab {
            case .parameters:
              ParametersTabView(store: store, project: project, dataset: dataset)
            case .data:
              DensityTableView(
                mode: dataset.wedgeMode,
                basePlusFog: Binding(
                  get: { dataset.basePlusFog },
                  set: { val in store.updateActiveDataset { $0.basePlusFog = val } }
                ),
                rawInputs: Binding(
                  get: { dataset.rawInputs },
                  set: { val in store.updateActiveDataset { $0.rawInputs = val } }
                ),
                rows: analyzedRows
              )
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 420, idealWidth: 465, maxWidth: showGraphPaper ? 560 : .infinity)
        VStack(spacing: 10) {
          CalibrationSolutionBanner(
            project: project,
            dataset: dataset,
            analysis: analysisResult,
            overlayCurves: overlayCurves
          )

          SensitometricReadoutsCard(
            analysis: analysisResult,
            dataset: dataset,
            rows: analyzedRows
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
            .background(Color.white)
            .aspectRatio(612.0 / 792.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
          } else {
            Spacer(minLength: 0)
          }
        }
        .padding(12)
        .background(Color(NSColor.underPageBackgroundColor))
        .frame(minWidth: 460, idealWidth: 580, maxWidth: .infinity)
      }
    }
  }
  private var projectLauncherView: some View {
    VStack(spacing: 0) {
      Spacer()

      VStack(spacing: 20) {
        Image(nsImage: NSApp.applicationIconImage)
          .resizable()
          .interpolation(.high)
          .frame(width: 92, height: 92)
          .shadow(color: .black.opacity(0.14), radius: 6, x: 0, y: 3)

        VStack(spacing: 4) {
          Text("Film Density & EI Analyzer")
            .font(.system(size: 24, weight: .bold))
          Text("Black-and-White Sensitometry & Film Workflows")
            .font(.subheadline)
            .foregroundColor(.secondary)
        }

        VStack(spacing: 0) {
          WelcomeActionRow(
            systemImage: "chart.xyaxis.line",
            tint: .accentColor,
            title: "New Calibration Project…",
            shortcut: "⌘N"
          ) {
            store.beginNewProjectFlow()
          }

          Divider()
            .padding(.leading, 42)

          WelcomeActionRow(
            systemImage: "film.stack",
            tint: .teal,
            title: "New Film Workflow…",
            shortcut: "⇧⌘N"
          ) {
            store.beginNewFilmWorkflowFlow()
          }

          Divider()
            .padding(.leading, 42)

          WelcomeActionRow(
            systemImage: "folder",
            tint: .secondary,
            title: "Open…",
            shortcut: "⌘O"
          ) {
            store.openDocument()
          }
        }
        .frame(width: 360)
        .background(
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(NSColor.controlBackgroundColor))
        )
        .overlay(
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(Color(NSColor.separatorColor), lineWidth: 0.75)
        )
      }

      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(NSColor.windowBackgroundColor))
  }

  private func topActionBar(dataset: DensityDataset) -> some View {
    HStack(spacing: 10) {
      Button {
        withAnimation(.easeInOut(duration: 0.15)) { showSidebar.toggle() }
      } label: {
        Image(systemName: "sidebar.left")
      }
      .help("Toggle Project Sidebar")

      Text(dataset.displayTitle)
        .font(.headline)
        .lineLimit(1)

      Text("•  \(dataset.metadata.formattedSummary)")
        .font(.subheadline)
        .foregroundColor(.secondary)
        .lineLimit(1)

      Spacer(minLength: 0)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
  }
}

private struct WelcomeActionRow: View {
  let systemImage: String
  let tint: Color
  let title: String
  let shortcut: String
  let action: () -> Void

  @State private var isHovering: Bool = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: systemImage)
          .font(.system(size: 15, weight: .semibold))
          .foregroundColor(tint)
          .frame(width: 22, alignment: .center)

        Text(title)
          .font(.body.weight(.medium))
          .foregroundColor(.primary)

        Spacer()

        Text(shortcut)
          .font(.caption.monospaced())
          .foregroundColor(.secondary)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 11)
      .background(isHovering ? Color.primary.opacity(0.05) : Color.clear)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hovering in
      isHovering = hovering
    }
  }
}
private struct DensityTableView: View {
  let mode: WedgeStepMode
  @Binding var basePlusFog: String
  @Binding var rawInputs: [Int: String]
  let rows: [ZoneDensityRow]

  @FocusState private var focusedRowID: Int?

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("Transmission Density Readings")
          .font(.headline)
        Spacer()
        Button("Clear Readings") {
          basePlusFog = ""
          rawInputs = [:]
        }
        .controlSize(.small)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      HStack {
        Text("Step / Zone").frame(width: 135, alignment: .leading)
        Text("Rel. log E").frame(width: 75, alignment: .trailing)
        Text("Raw D").frame(width: 90, alignment: .trailing)
        Text("Net D").frame(width: 75, alignment: .trailing)
        Spacer()
      }
      .font(.caption.weight(.semibold))
      .foregroundColor(.secondary)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(rows) { row in
            HStack {
              Text(row.stepLabel)
                .font(.callout.monospacedDigit())
                .fontWeight(row.isBasePlusFog ? .semibold : .regular)
                .frame(width: 135, alignment: .leading)

              Text(row.isBasePlusFog ? "—" : String(format: "%.2f", row.logE))
                .font(.callout.monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: 75, alignment: .trailing)

              TextField("0.00", text: Binding(
                get: {
                  row.isBasePlusFog ? basePlusFog : (rawInputs[row.id] ?? "")
                },
                set: { newVal in
                  if row.isBasePlusFog {
                    basePlusFog = newVal
                  } else {
                    rawInputs[row.id] = newVal
                  }
                }
              ))
              .textFieldStyle(.roundedBorder)
              .multilineTextAlignment(.trailing)
              .font(.callout.monospacedDigit())
              .frame(width: 90)
              .focused($focusedRowID, equals: row.id)
              .onSubmit {
                if row.id == -1 {
                  focusedRowID = 0
                } else if row.id + 1 < mode.stepCount {
                  focusedRowID = row.id + 1
                } else {
                  focusedRowID = nil
                }
              }

              Text(row.netDensity != nil ? String(format: "%.2f", row.netDensity!) : "—")
                .font(.callout.monospacedDigit())
                .fontWeight(.medium)
                .foregroundColor(row.isBasePlusFog ? .secondary : .primary)
                .frame(width: 75, alignment: .trailing)

              Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(
              row.isBasePlusFog
                ? Color.accentColor.opacity(0.08)
                : (row.id % 2 == 0 ? Color.clear : Color.gray.opacity(0.04))
            )
          }
        }
      }
    }
  }
}
