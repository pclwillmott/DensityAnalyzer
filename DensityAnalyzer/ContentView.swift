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
//     24/12/2026  Paul Willmott - ContentView.swift created
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

enum CenterPanelTab: String, CaseIterable, Identifiable {
    case parameters = "Parameters"
    case exposure = "Camera Exposure"
    case data = "Dataset Data"
    
    var id: String { rawValue }
}

struct ContentView: View {
    @Bindable var store: ProjectStore
    @Bindable var lensStore: LensLibraryStore
    
    let temperaturesC: [Double] = stride(from: 20.0, through: 28.0, by: 0.5).map { $0 }
    
    @State private var showSidebar: Bool = true
    @State private var selectedTab: CenterPanelTab = .data
    @FocusState private var focusedStep: Int?
    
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
            if let project = store.project, let dataset = store.activeDataset {
                VStack(spacing: 0) {
                    topActionBar(dataset: dataset)
                    Divider()
                    
                    HSplitView {
                        if showSidebar {
                            projectSidebar(project: project)
                                .frame(minWidth: 190, idealWidth: 235, maxWidth: 380)
                        }
                        
                        centerPanel(project: project, dataset: dataset)
                            .frame(minWidth: 380, idealWidth: 490, maxWidth: 760)
                        
                        GraphPaperCanvas(
                            rows: analyzedRows,
                            analysis: analysisResult,
                            metadata: dataset.metadata,
                            pinnedCurves: overlayCurves,
                            showBlankPaperOnly: false
                        )
                        .aspectRatio(612.0 / 792.0, contentMode: .fit)
                        .shadow(radius: 3)
                        .padding(12)
                        .frame(minWidth: 420, idealWidth: 620, maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(NSColor.underPageBackgroundColor))
                    }
                }
            } else {
                closedProjectView
            }
        }
        .frame(minWidth: 1080, minHeight: 720)
        .onAppear { recalculateAll() }
        .onChange(of: store.project) { recalculateAll() }
        .focusedSceneValue(\.analyzerState, currentDocumentState)
    }
    
    private func resolvedExposureSettings(for dataset: DensityDataset) -> CameraExposureSettings {
        var resolved = dataset.exposureSettings
        if let liveLens = lensStore.lenses.first(where: { $0.id == resolved.lensID }) {
            resolved.apply(lens: liveLens, wedgeMode: dataset.wedgeMode)
        }
        return resolved
    }
    
    private var currentDocumentState: AnalyzerDocumentState? {
        guard let dataset = store.activeDataset else { return nil }
        let liveSettings = resolvedExposureSettings(for: dataset)
        let steps = StepWedgeCalculator.generate(
            wedgeMode: dataset.wedgeMode,
            settings: liveSettings
        )
        return AnalyzerDocumentState(
            mode: dataset.wedgeMode,
            basePlusFog: dataset.basePlusFog,
            rows: analyzedRows,
            analysis: analysisResult,
            metadata: dataset.metadata,
            pinnedCurves: overlayCurves,
            exposureSteps: steps,
            lensName: liveSettings.lensName,
            onImportCSV: { store.importCSVAsDataset() }
        )
    }
    
    private var closedProjectView: some View {
        VStack(spacing: 16) {
            Image(systemName: "film.stack")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("No Project Open")
                .font(.title2.bold())
            Text("Create a new calibration project or open an existing .densityproj file.")
                .foregroundColor(.secondary)
            HStack(spacing: 12) {
                Button("New Project…") { store.newProject() }
                    .buttonStyle(.borderedProminent)
                Button("Open Project…") { store.openProject() }
            }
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
  private func projectSidebar(project: DensityProject) -> some View {
      VStack(alignment: .leading, spacing: 0) {
          VStack(alignment: .leading, spacing: 6) {
              HStack {
                  Text("PROJECT")
                      .font(.caption2.bold())
                      .foregroundColor(.secondary)
                  Spacer()
                  if store.hasUnsavedChanges {
                      Text("Edited")
                          .font(.caption2)
                          .foregroundColor(.orange)
                  }
              }
              
              TextField("Project Name", text: Binding(
                  get: { store.project?.name ?? "" },
                  set: { newVal in
                      store.project?.name = newVal
                      store.hasUnsavedChanges = true
                  }
              ))
              .textFieldStyle(.roundedBorder)
              .font(.subheadline.weight(.semibold))
          }
          .padding(10)
          
          Divider()
          
          HStack {
              Text("DATASETS (\(project.datasets.count))")
                  .font(.caption2.bold())
                  .foregroundColor(.secondary)
              Spacer()
              Button {
                  store.addNewDataset()
              } label: {
                  Image(systemName: "plus")
              }
              .buttonStyle(.borderless)
              .help("Add New Dataset to Project")
          }
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          
          List {
              ForEach(project.datasets) { ds in
                  let isSelected = ds.id == project.activeDatasetID
                  HStack(spacing: 8) {
                      Button {
                          store.toggleOverlay(ds.id)
                      } label: {
                          Image(systemName: ds.isOverlayed ? "checkmark.circle.fill" : "circle")
                              .foregroundColor(ds.isOverlayed ? .teal : .secondary)
                      }
                      .buttonStyle(.plain)
                      .help("Overlay curve on graph & include in Time/C.I. fit")
                      
                      VStack(alignment: .leading, spacing: 2) {
                          Text(ds.displayTitle)
                              .font(.caption.weight(isSelected ? .bold : .medium))
                              .lineLimit(1)
                          Text("\(ds.metadata.filmStock) • \(ds.metadata.devTime)")
                              .font(.caption2)
                              .foregroundColor(.secondary)
                              .lineLimit(1)
                      }
                      
                      Spacer(minLength: 0)
                  }
                  .padding(.vertical, 4)
                  .padding(.horizontal, 6)
                  .background(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
                  .cornerRadius(6)
                  .contentShape(Rectangle())
                  .onTapGesture {
                      store.selectDataset(ds.id)
                  }
                  .contextMenu {
                      Button("Duplicate Dataset") { store.duplicateDataset(ds) }
                      Button("Delete Dataset", role: .destructive) { store.deleteDataset(ds.id) }
                          .disabled(project.datasets.count <= 1)
                  }
              }
          }
          .listStyle(.sidebar)
          
          Divider()
          
          VStack(spacing: 6) {
              Button {
                  store.addNewDataset()
              } label: {
                  Label("New Dataset", systemImage: "plus.rectangle.on.rectangle")
                      .frame(maxWidth: .infinity)
              }
              
              Button {
                  store.importCSVAsDataset()
              } label: {
                  Label("Import CSV Dataset…", systemImage: "square.and.arrow.down")
                      .frame(maxWidth: .infinity)
              }
          }
          .padding(10)
      }
      .background(Color(NSColor.controlBackgroundColor))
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
                  parametersTab(project: project, dataset: dataset)
              case .exposure:
                  cameraExposureTab(dataset: dataset)
              case .data:
                  densityDataTab(dataset: dataset)
              }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          
          Divider()
          
          diagnosticsBar(project: project, dataset: dataset)
      }
  }
  
  private func densityDataTab(dataset: DensityDataset) -> some View {
      VStack(spacing: 0) {
          densityTable(dataset: dataset)
          
          Divider()
          
          HStack(spacing: 8) {
              Spacer()
              
              #if DEBUG
              Button("Sample") {
                  loadSampleReadings(for: dataset)
              }
              #endif
              
              Button("Clear") {
                  store.updateActiveDataset {
                      $0.basePlusFog = ""
                      $0.rawInputs.removeAll()
                  }
              }
          }
          .padding(.horizontal, 12)
          .padding(.vertical, 6)
          .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
      }
  }
  private func cameraExposureTab(dataset: DensityDataset) -> some View {
      let settings = resolvedExposureSettings(for: dataset)
      let activeLens = settings.effectiveLensProfile
      let availableStops = activeLens.availableApertures(allowHalfStops: dataset.wedgeMode == .twentyOneStep)
      let validShutters = settings.validShutters
      let exposureSteps = StepWedgeCalculator.generate(wedgeMode: dataset.wedgeMode, settings: settings)
      
      return VStack(spacing: 0) {
          Form {
              Section("Camera & Lens") {
                  Picker("Lens Profile", selection: Binding(
                      get: { activeLens.id },
                      set: { newID in
                          if let chosen = lensStore.lenses.first(where: { $0.id == newID }) {
                              store.updateActiveDataset {
                                  $0.exposureSettings.apply(lens: chosen, wedgeMode: dataset.wedgeMode)
                              }
                          }
                      }
                  )) {
                      ForEach(lensStore.lenses) { lens in
                          Text(lens.name).tag(lens.id)
                      }
                      if !lensStore.lenses.contains(where: { $0.id == activeLens.id }) {
                          Text(activeLens.name).tag(activeLens.id)
                      }
                  }
              }
              
              Section("Metered Zone V (0 EV)") {
                  Picker("Metered Aperture", selection: Binding(
                      get: {
                          availableStops.contains(settings.meteredAperture)
                              ? settings.meteredAperture
                              : (availableStops.first ?? .f8)
                      },
                      set: { val in
                          store.updateActiveDataset { $0.exposureSettings.meteredAperture = val }
                      }
                  )) {
                      ForEach(availableStops) { stop in
                          Text(stop.label).tag(stop)
                      }
                  }
                  
                  Picker("Metered Shutter", selection: Binding(
                      get: {
                          validShutters.contains(settings.meteredShutter)
                              ? settings.meteredShutter
                              : (validShutters.last ?? .s1_30)
                      },
                      set: { val in
                          store.updateActiveDataset { $0.exposureSettings.meteredShutter = val }
                      }
                  )) {
                      ForEach(validShutters) { speed in
                          Text(speed.label).tag(speed)
                      }
                  }
              }
              
              Section("Test Shutter Limits & Blank Frames") {
                  Picker("Slowest Allowed Shutter", selection: Binding(
                      get: { settings.slowestShutter },
                      set: { newSlow in
                          store.updateActiveDataset { ds in
                              ds.exposureSettings.slowestShutter = newSlow
                              if ds.exposureSettings.fastestShutter.rawValue < newSlow.rawValue {
                                  ds.exposureSettings.fastestShutter = newSlow
                              }
                          }
                      }
                  )) {
                      ForEach(ShutterSpeed.allCases) { speed in
                          Text(speed.label).tag(speed)
                      }
                  }
                  
                  Picker("Fastest Allowed Shutter", selection: Binding(
                      get: { settings.fastestShutter },
                      set: { newFast in
                          store.updateActiveDataset { ds in
                              ds.exposureSettings.fastestShutter = newFast
                              if ds.exposureSettings.slowestShutter.rawValue > newFast.rawValue {
                                  ds.exposureSettings.slowestShutter = newFast
                              }
                          }
                      }
                  )) {
                      ForEach(ShutterSpeed.allCases) { speed in
                          Text(speed.label).tag(speed)
                      }
                  }
                  
                  Stepper("Base + Fog Blank Frames: \(settings.blankFrames)", value: Binding(
                      get: { settings.blankFrames },
                      set: { val in store.updateActiveDataset { $0.exposureSettings.blankFrames = val } }
                  ), in: 0...4)
              }
          }
          .formStyle(.grouped)
          .frame(height: 335)
          
          Divider()
          
          Table(exposureSteps) {
              TableColumn("Frame") { step in
                  Text(step.frame)
                      .font(.caption)
                      .fontWeight(step.ev == 0 ? .bold : .regular)
              }.width(min: 44, ideal: 52, max: 70)
              
              TableColumn("EV / Zone") { step in
                  Text(step.evDisplay)
                      .font(.caption)
                      .fontWeight(step.ev == 0 ? .bold : .regular)
                      .foregroundColor(step.ev == 0 ? .accentColor : .primary)
              }.width(min: 95, ideal: 112, max: 140)
              
              TableColumn("Aperture") { step in
                  Text(step.aperture)
                      .monospacedDigit()
                      .font(.caption)
                      .fontWeight(step.ev == 0 ? .bold : .regular)
              }.width(min: 54, ideal: 64, max: 80)
              
              TableColumn("Shutter") { step in
                  Text(step.shutterSpeed)
                      .monospacedDigit()
                      .font(.caption)
                      .fontWeight(step.ev == 0 ? .bold : .regular)
              }.width(min: 62, ideal: 76, max: 95)
              
              TableColumn("Notes") { step in
                  Text(step.note)
                      .font(.caption2)
                      .foregroundColor(.secondary)
              }.width(min: 90, ideal: 150)
          }
      }
  }
  private func parametersTab(project: DensityProject, dataset: DensityDataset) -> some View {
      Form {
          Section("Dataset & Wedge") {
              TextField("Dataset Label", text: Binding(
                  get: { dataset.title },
                  set: { val in store.updateActiveDataset { $0.title = val } }
              ))
              
              TextField("Roll / Strip No.", text: Binding(
                  get: { dataset.metadata.rollNumber },
                  set: { val in store.updateActiveDataset { $0.metadata.rollNumber = val } }
              ))
              
              DatePicker("Test Date", selection: Binding(
                  get: { dataset.metadata.testDate },
                  set: { val in store.updateActiveDataset { $0.metadata.testDate = val } }
              ), displayedComponents: .date)
              
              Picker("Step Wedge", selection: Binding(
                  get: { dataset.wedgeMode },
                  set: { val in
                      store.updateActiveDataset {
                          $0.wedgeMode = val
                          $0.exposureSettings.clampMeteredAperture(for: val)
                      }
                  }
              )) {
                  ForEach(WedgeStepMode.allCases) { m in
                      Text(m.rawValue).tag(m)
                  }
              }
          }
          
          Section("Film & Exposure") {
              LabeledContent("Film Stock") {
                  FilmStockComboBox(selection: Binding(
                      get: { dataset.metadata.filmStock },
                      set: { val in store.updateActiveDataset { $0.metadata.filmStock = val } }
                  )) { preset in
                      store.updateActiveDataset { $0.metadata.testedEI = preset.boxISO }
                  }
                  .frame(width: 220)
              }
              
              TextField("Tested EI", value: Binding(
                  get: { dataset.metadata.testedEI },
                  set: { val in store.updateActiveDataset { $0.metadata.testedEI = val } }
              ), format: .number)
          }
          
          Section("Development & Enlarger Target") {
              LabeledContent("Developer") {
                  DeveloperComboBox(selection: Binding(
                      get: { dataset.metadata.developer },
                      set: { val in store.updateActiveDataset { $0.metadata.developer = val } }
                  ))
                  .frame(width: 220)
              }
              
              LabeledContent("Development Time") {
                  let current = DevTimeFormatter.components(from: dataset.metadata.devTime)
                  
                  HStack(spacing: 6) {
                      Picker("Minutes", selection: Binding(
                          get: { current.minutes },
                          set: { newMin in
                              store.updateActiveDataset {
                                  $0.metadata.devTime = DevTimeFormatter.format(minutes: newMin, seconds: current.seconds)
                              }
                          }
                      )) {
                          ForEach(0..<60, id: \.self) { m in
                              Text(String(format: "%02d min", m)).tag(m)
                          }
                      }
                      .labelsHidden()
                      .frame(width: 88)
                      
                      Text(":")
                          .font(.headline.monospacedDigit())
                          .foregroundColor(.secondary)
                      
                      Picker("Seconds", selection: Binding(
                          get: { current.seconds },
                          set: { newSec in
                              store.updateActiveDataset {
                                  $0.metadata.devTime = DevTimeFormatter.format(minutes: current.minutes, seconds: newSec)
                              }
                          }
                      )) {
                          ForEach(0..<60, id: \.self) { s in
                              Text(String(format: "%02d sec", s)).tag(s)
                          }
                      }
                      .labelsHidden()
                      .frame(width: 88)
                  }
              }
              
              Picker("Solution Temperature", selection: Binding(
                  get: { dataset.metadata.temperatureC },
                  set: { val in store.updateActiveDataset { $0.metadata.temperatureC = val } }
              )) {
                  ForEach(temperaturesC, id: \.self) { t in
                      let cStr = t.truncatingRemainder(dividingBy: 1) == 0
                          ? String(format: "%.0f°C", t)
                          : String(format: "%.1f°C", t)
                      Text(cStr).tag(t)
                  }
              }
              
              Picker("Agitation", selection: Binding(
                  get: { dataset.metadata.agitation },
                  set: { val in store.updateActiveDataset { $0.metadata.agitation = val } }
              )) {
                  ForEach(AgitationProtocol.allCases) { protocolItem in
                      Text(protocolItem.rawValue).tag(protocolItem)
                  }
              }
              
              Picker("Project Enlarger Target", selection: Binding(
                  get: { store.project?.enlargerTarget ?? .diffusion },
                  set: { val in
                      store.project?.enlargerTarget = val
                      store.hasUnsavedChanges = true
                  }
              )) {
                  ForEach(EnlargerTarget.allCases) { target in
                      Text(target.rawValue).tag(target)
                  }
              }
          }
      }
      .formStyle(.grouped)
  }
  private func densityTable(dataset: DensityDataset) -> some View {
      Table(analyzedRows) {
          TableColumn("Step / Zone") { row in
              Text(row.stepLabel)
                  .font(row.isBasePlusFog ? .caption.bold() : .caption)
          }.width(min: 105, ideal: 120, max: 155)
          
          TableColumn("log E") { row in
              Text(row.isBasePlusFog ? "—" : String(format: "%.2f", row.logE))
                  .monospacedDigit()
                  .font(.caption)
                  .foregroundColor(row.isBasePlusFog ? .secondary : .primary)
          }.width(min: 40, ideal: 45, max: 60)
          
          TableColumn("Raw D") { row in
              TextField("—", text: Binding(
                  get: {
                      row.isBasePlusFog ? dataset.basePlusFog : (dataset.rawInputs[row.id] ?? "")
                  },
                  set: { newVal in
                      if row.isBasePlusFog {
                          store.updateActiveDataset { $0.basePlusFog = newVal }
                      } else {
                          store.updateActiveDataset { $0.rawInputs[row.id] = newVal }
                      }
                  }
              ))
              .textFieldStyle(.roundedBorder)
              .monospacedDigit()
              .focused($focusedStep, equals: row.id)
              .onSubmit {
                  let next = row.id + 1
                  focusedStep = next < dataset.wedgeMode.stepCount ? next : nil
              }
          }.width(min: 58, ideal: 68, max: 90)
          
          TableColumn("Net D") { row in
              Text(row.netDensity != nil ? String(format: "%.2f", row.netDensity!) : "—")
                  .monospacedDigit()
                  .foregroundColor(row.isBasePlusFog ? .secondary : .primary)
          }.width(min: 45, ideal: 52, max: 75)
          
          TableColumn("Note") { row in
              Text(row.benchmarkNote)
                  .font(.caption2)
                  .foregroundColor(.secondary)
          }.width(min: 110, ideal: 190)
      }
  }
  
  private func diagnosticsBar(project: DensityProject, dataset: DensityDataset) -> some View {
      VStack(alignment: .leading, spacing: 8) {
          if let timeRec = DensityAnalyzerEngine.solveDevelopmentTime(
              currentTimeMMSS: dataset.metadata.devTime,
              currentCI: analysisResult.contrastIndexData?.contrastIndex,
              pinnedTests: overlayCurves,
              target: project.enlargerTarget
          ) {
              HStack(spacing: 6) {
                  Image(systemName: timeRec.isTwoPointExact ? "checkmark.seal.fill" : "clock.arrow.circlepath")
                      .foregroundColor(timeRec.isTwoPointExact ? .green : .accentColor)
                  Text(timeRec.explanation)
                      .font(.caption.bold())
                      .foregroundColor(.primary)
              }
              .padding(.vertical, 2)
              
              Divider()
          }
          
          ScrollView(.horizontal, showsIndicators: false) {
              HStack(spacing: 14) {
                  metricPill(
                      title: "Kodak C.I.",
                      value: analysisResult.contrastIndexData.map { String(format: "%.2f", $0.contrastIndex) } ?? "—",
                      highlight: true
                  )
                  metricPill(
                      title: "Ilford Ḡ",
                      value: analysisResult.ilfordGBar.map { String(format: "%.2f", $0) } ?? "—",
                      highlight: true
                  )
                  metricPill(
                      title: "Gamma (γ)",
                      value: analysisResult.gammaData.map { String(format: "%.2f", $0.gamma) } ?? "—",
                      highlight: false
                  )
                  metricPill(
                      title: "Zone Ḡ",
                      value: analysisResult.averageGradient.map { String(format: "%.2f", $0) } ?? "—",
                      highlight: false
                  )
                  metricPill(
                      title: "Range (ΔD)",
                      value: analysisResult.densityRange.map { String(format: "%.2f", $0) } ?? "—",
                      highlight: false
                  )
                  metricPill(
                      title: "Net D-max",
                      value: analysisResult.dMaxNet.map { String(format: "%.2f", $0) } ?? "—",
                      highlight: false
                  )
              }
          }
          
          Divider()
          
          VStack(alignment: .leading, spacing: 3) {
              Text(analysisResult.speedVerdict)
                  .font(.caption.weight(.medium))
              Text(analysisResult.developmentVerdict)
                  .font(.caption)
              Text(analysisResult.paperGradeVerdict)
                  .font(.caption)
                  .foregroundColor(.secondary)
              Text(analysisResult.shoulderVerdict)
                  .font(.caption)
                  .foregroundColor(.secondary)
          }
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(NSColor.windowBackgroundColor))
  }
  private func metricPill(title: String, value: String, highlight: Bool) -> some View {
      VStack(alignment: .leading, spacing: 2) {
          Text(title)
              .font(.caption2)
              .foregroundColor(.secondary)
          Text(value)
              .font(.system(.callout, design: .monospaced).bold())
              .foregroundColor(highlight ? .accentColor : .primary)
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
                  contrastIndex: ci,
                  points: pts
              )
          }
  }
  
  #if DEBUG
  private func loadSampleReadings(for dataset: DensityDataset) {
      store.updateActiveDataset { ds in
          ds.basePlusFog = "0.11"
          if ds.wedgeMode == .elevenStep {
              ds.rawInputs = [
                  0: "0.13", 1: "0.21", 2: "0.36", 3: "0.57", 4: "0.80",
                  5: "1.02", 6: "1.22", 7: "1.34", 8: "1.43", 9: "1.52", 10: "1.60"
              ]
          } else {
              let vals = [
                  "0.12", "0.13", "0.16", "0.21", "0.28", "0.36", "0.46",
                  "0.57", "0.68", "0.80", "0.91", "1.02", "1.12", "1.22",
                  "1.28", "1.34", "1.39", "1.43", "1.48", "1.52", "1.60"
              ]
              ds.rawInputs = Dictionary(uniqueKeysWithValues: vals.enumerated().map { ($0.offset, $0.element) })
          }
      }
  }
  #endif
}
