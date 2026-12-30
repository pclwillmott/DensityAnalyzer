// -----------------------------------------------------------------------------
// ProjectStore.swift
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
//   26/12/2026  Paul Willmott - ProjectStore.swift created
//   27/12/2026  Paul Willmott - Launch on Project Launcher (nil project unless
//                               recovering), added Create Project Assistant
//                               support & 2-space indentation
//   28/12/2026  Paul Willmott - Prompt NSSavePanel during createProject(from:)
//                               and pull wedge/target defaults from template
//   28/12/2026  Paul Willmott - Added .filmworkflow document management,
//                               timer launch context & calibration export
//   28/12/2026  Paul Willmott - Added beginNewFilmWorkflowFlow() &
//                               createNewFilmWorkflow(from:) for interim setup
//   30/12/2026  Paul Willmott - Added standalone .filmstrip document editing,
//                               nearest-temperature workflow cloning, and
//                               self-contained template snapshotting
//   30/12/2026  Paul Willmott - Replaced hyphens with spaces in generated file
//                               names while keeping central " - " divider
//   30/12/2026  Paul Willmott - Standardized Film Strip & ProcessTemplate naming
//                               ("Strip 01", addNewFilmStrip, FilmStripCSVManager)
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
@Observable
final class ProjectStore {
  var project: DensityProject?
  var filmWorkflow: FilmWorkflowDocument?
  var filmStrip: DensityDataset?
  var fileURL: URL?
  var hasUnsavedChanges: Bool = false
  var isShowingNewProjectAssistant: Bool = false
  var isShowingNewFilmWorkflowAssistant: Bool = false
  var pendingTimerContext: FilmWorkflowLaunchContext?

  var hasOpenDocument: Bool {
    project != nil || filmWorkflow != nil || filmStrip != nil
  }

  var activeDocumentTitle: String? {
    if let proj = project { return proj.name }
    if let wf = filmWorkflow { return wf.name }
    if let strip = filmStrip { return strip.displayTitle }
    return nil
  }

  private static var appSupportDir: URL {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = appSupport.appendingPathComponent("DensityAnalyzer", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  private static var recoveryProjectURL: URL {
    appSupportDir.appendingPathComponent("RecoveryProject.json")
  }

  private static var recoveryWorkflowURL: URL {
    appSupportDir.appendingPathComponent("RecoveryFilmWorkflow.json")
  }

  private static var recoveryFilmStripURL: URL {
    appSupportDir.appendingPathComponent("RecoveryFilmStrip.json")
  }

  init() {
    if let data = try? Data(contentsOf: Self.recoveryProjectURL),
       let recovered = try? JSONDecoder().decode(DensityProject.self, from: data) {
      self.project = recovered
      self.hasUnsavedChanges = true
    } else if let wfData = try? Data(contentsOf: Self.recoveryWorkflowURL),
              let recoveredWF = try? JSONDecoder().decode(FilmWorkflowDocument.self, from: wfData) {
      self.filmWorkflow = recoveredWF
      self.hasUnsavedChanges = true
    } else if let stripData = try? Data(contentsOf: Self.recoveryFilmStripURL),
              let recoveredStrip = try? JSONDecoder().decode(DensityDataset.self, from: stripData) {
      self.filmStrip = recoveredStrip
      self.hasUnsavedChanges = true
    } else {
      self.project = nil
      self.filmWorkflow = nil
      self.filmStrip = nil
      self.hasUnsavedChanges = false
    }
  }

  private func markDirty() {
    hasUnsavedChanges = true
    writeRecoverySnapshot()
  }

  var activeDatasetIndex: Int? {
    guard let proj = project else { return nil }
    return proj.datasets.firstIndex(where: { $0.id == proj.activeDatasetID }) ?? (proj.datasets.isEmpty ? nil : 0)
  }

  var activeDataset: DensityDataset? {
    guard let proj = project, let idx = activeDatasetIndex else { return nil }
    return proj.datasets[idx]
  }

  // MARK: - Calibration Project Mutations

  func updateProject(_ transform: (inout DensityProject) -> Void) {
    guard var proj = project else { return }
    let previous = proj
    transform(&proj)
    guard proj != previous else { return }
    project = proj
    markDirty()
    UserDefaultsTemplate.save(from: proj, activeDataset: activeDataset)
  }

  func updateActiveDataset(_ transform: (inout DensityDataset) -> Void) {
    guard var proj = project, let idx = activeDatasetIndex else { return }
    let previous = proj.datasets[idx]
    transform(&proj.datasets[idx])
    guard proj.datasets[idx] != previous else { return }
    project = proj
    markDirty()
    UserDefaultsTemplate.save(from: proj, activeDataset: proj.datasets[idx])
  }

  func selectFilmStrip(_ id: UUID) {
    guard project != nil, project?.activeDatasetID != id else { return }
    project?.activeDatasetID = id
  }

  func toggleOverlay(_ id: UUID) {
    guard var proj = project,
          let idx = proj.datasets.firstIndex(where: { $0.id == id }) else { return }
    proj.datasets[idx].isOverlayed.toggle()
    project = proj
    markDirty()
  }

  func addNewFilmStrip() {
    guard var proj = project else {
      beginNewProjectFlow()
      return
    }
    let nextNum = proj.datasets.count + 1
    var newDS = DensityDataset.makeDefault(index: nextNum)
    if let current = activeDataset {
      newDS.wedgeMode = current.wedgeMode
      newDS.metadata.filmStock = current.metadata.filmStock
      newDS.metadata.filmBatchNumber = current.metadata.filmBatchNumber
      newDS.metadata.filmExpiryDate = current.metadata.filmExpiryDate
      newDS.metadata.testedEI = current.metadata.testedEI
      newDS.metadata.developer = current.metadata.developer
      newDS.metadata.devTime = current.metadata.devTime
      newDS.metadata.temperatureC = current.metadata.temperatureC
      newDS.metadata.agitation = current.metadata.agitation
      newDS.exposureSettings = current.exposureSettings
      newDS.basePlusFog = current.basePlusFog
    }
    proj.datasets.append(newDS)
    proj.activeDatasetID = newDS.id
    project = proj
    markDirty()
  }

  func duplicateFilmStrip(_ strip: DensityDataset) {
    guard var proj = project else { return }
    var copy = strip
    copy.id = UUID()
    copy.title = "\(strip.title) Copy"
    proj.datasets.append(copy)
    project = proj
    project?.activeDatasetID = copy.id
    markDirty()
  }

  func deleteFilmStrip(_ id: UUID) {
    guard var proj = project, proj.datasets.count > 1 else { return }
    proj.datasets.removeAll { $0.id == id }
    if proj.activeDatasetID == id, let first = proj.datasets.first {
      proj.activeDatasetID = first.id
    }
    project = proj
    markDirty()
  }
  // MARK: - Film Strip (.filmstrip) Mutations

  func updateFilmStrip(_ transform: (inout DensityDataset) -> Void) {
    guard var strip = filmStrip else { return }
    let previous = strip
    transform(&strip)
    guard strip != previous else { return }
    filmStrip = strip
    markDirty()
  }

  func promoteFilmStripToProject() {
    guard let strip = filmStrip else { return }
    guard confirmDiscardIfNeeded() else { return }

    let remembered = UserDefaultsTemplate.load()
    var ds = strip
    ds.id = UUID()
    ds.isOverlayed = true

    let proj = DensityProject(
      id: UUID(),
      name: "\(strip.metadata.filmStock) Calibration",
      calibrationTask: remembered.calibrationTask,
      enlargerTarget: remembered.enlargerTarget,
      referenceTempC: remembered.referenceTempC,
      activeDatasetID: ds.id,
      datasets: [ds]
    )

    self.filmStrip = nil
    self.filmWorkflow = nil
    self.project = proj
    self.fileURL = nil
    self.hasUnsavedChanges = true
    writeRecoverySnapshot()
  }

  // MARK: - Film Workflow (.filmworkflow) Mutations

  func updateFilmWorkflow(_ transform: (inout FilmWorkflowDocument) -> Void) {
    guard var wf = filmWorkflow else { return }
    let previous = wf
    transform(&wf)
    guard wf != previous else { return }
    filmWorkflow = wf
    markDirty()
    UserDefaultsTemplate.save(fromWorkflow: wf)
  }

  func selectTemperatureProfile(_ id: UUID) {
    guard filmWorkflow != nil, filmWorkflow?.activeTemperatureID != id else { return }
    filmWorkflow?.activeTemperatureID = id
  }

  func addTemperatureProfile() {
    guard var wf = filmWorkflow else { return }
    let existingTemps = Set(wf.temperatureProfiles.map { ($0.temperatureC * 10.0).rounded() })
    let candidates: [Double] = [20.0, 22.0, 18.0, 24.0, 21.0, 19.0, 23.0, 16.0, 25.0]
    let nextTemp = candidates.first(where: { !existingTemps.contains(($0 * 10.0).rounded()) })
      ?? min(28.0, (wf.temperatureProfiles.map(\.temperatureC).max() ?? 20.0) + 1.0)

    let closest = wf.temperatureProfiles.min(by: {
      abs($0.temperatureC - nextTemp) < abs($1.temperatureC - nextTemp)
    }) ?? wf.activeProfile

    let scaledTime: String = {
      if let closest,
         let baseMins = DevTimeFormatter.parseMinutes(from: closest.devTime),
         baseMins > 0,
         !closest.devTime.contains("+") {
        let scaled = baseMins * exp(-wf.thermalConstantK * (nextTemp - closest.temperatureC))
        return DevTimeFormatter.formatMMSS(minutes: scaled, roundToFiveSeconds: true)
      }
      return wf.predictedTime(at: nextTemp)
    }()

    let clonedCustomSteps = closest?.customSteps?.map { step in
      var s = step
      s.id = UUID()
      return s
    }

    let created = FilmTemperatureProfile(
      id: UUID(),
      temperatureC: nextTemp,
      ratedEI: closest?.ratedEI,
      devTime: scaledTime,
      agitation: closest?.agitation ?? .ilfordStandard,
      notes: closest?.notes ?? "",
      customSteps: clonedCustomSteps
    )
    wf.temperatureProfiles.append(created)
    wf.temperatureProfiles.sort { $0.temperatureC < $1.temperatureC }
    wf.activeTemperatureID = created.id
    filmWorkflow = wf
    markDirty()
  }

  func duplicateTemperatureProfile(_ profile: FilmTemperatureProfile) {
    guard var wf = filmWorkflow else { return }
    var copy = profile
    copy.id = UUID()
    copy.temperatureC = min(28.0, profile.temperatureC + 0.5)
    copy.customSteps = profile.customSteps?.map { step in
      var s = step
      s.id = UUID()
      return s
    }
    wf.temperatureProfiles.append(copy)
    wf.temperatureProfiles.sort { $0.temperatureC < $1.temperatureC }
    wf.activeTemperatureID = copy.id
    filmWorkflow = wf
    markDirty()
  }

  func deleteTemperatureProfile(_ id: UUID) {
    guard var wf = filmWorkflow, wf.temperatureProfiles.count > 1 else { return }
    wf.temperatureProfiles.removeAll { $0.id == id }
    if wf.activeTemperatureID == id, let first = wf.temperatureProfiles.first {
      wf.activeTemperatureID = first.id
    }
    filmWorkflow = wf
    markDirty()
  }

  func launchDarkroomTimer(with context: FilmWorkflowLaunchContext) {
    pendingTimerContext = context
  }
  // MARK: - Create / Open / Save / Close

  private static func sanitizeFilenameComponent(_ raw: String) -> String {
    raw
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func beginNewProjectFlow() {
    guard confirmDiscardIfNeeded() else { return }
    isShowingNewProjectAssistant = true
  }

  func beginNewFilmWorkflowFlow() {
    guard confirmDiscardIfNeeded() else { return }
    isShowingNewFilmWorkflowAssistant = true
  }

  @discardableResult
  func createProject(from config: NewProjectConfiguration) -> Bool {
    let panel = NSSavePanel()
    let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
    panel.allowedContentTypes = [densityType]
    panel.allowsOtherFileTypes = false
    let defaultSafeName = Self.sanitizeFilenameComponent(config.task.defaultProjectName)
    panel.nameFieldStringValue = "\(defaultSafeName).densityproj"
    panel.title = "Save New Calibration Project"

    guard panel.runModal() == .OK, var url = panel.url else {
      return false
    }
    if url.pathExtension.lowercased() != "densityproj" {
      url = url.deletingPathExtension().appendingPathExtension("densityproj")
    }

    let chosenName = url.deletingPathExtension().lastPathComponent
    let remembered = UserDefaultsTemplate.load()

    var initialStrip = DensityDataset(
      id: UUID(),
      title: "Strip 01",
      isOverlayed: true,
      wedgeMode: remembered.wedgeMode,
      metadata: FilmStripMetadata(
        rollNumber: "01",
        testDate: Calendar.current.startOfDay(for: Date.now),
        filmStock: remembered.filmStock,
        testedEI: remembered.testedEI,
        developer: remembered.developer,
        devTime: remembered.devTime,
        temperatureC: remembered.temperatureC,
        agitation: remembered.agitation
      ),
      exposureSettings: remembered.exposureSettings,
      basePlusFog: remembered.basePlusFog,
      rawInputs: [:]
    )
    initialStrip.exposureSettings.clampMeteredAperture(for: remembered.wedgeMode)

    let created = DensityProject(
      id: UUID(),
      name: chosenName.isEmpty ? config.task.defaultProjectName : chosenName,
      calibrationTask: config.task,
      enlargerTarget: remembered.enlargerTarget,
      referenceTempC: remembered.referenceTempC,
      activeDatasetID: initialStrip.id,
      datasets: [initialStrip]
    )

    guard writeProject(created, to: url) else {
      return false
    }

    self.filmWorkflow = nil
    self.filmStrip = nil
    self.project = created
    UserDefaultsTemplate.save(from: created, activeDataset: initialStrip)
    return true
  }

  @discardableResult
  func createNewFilmWorkflow(from config: NewFilmWorkflowConfiguration) -> Bool {
    let panel = NSSavePanel()
    let workflowType = UTType(filenameExtension: "filmworkflow") ?? .filmWorkflow
    panel.allowedContentTypes = [workflowType]
    panel.allowsOtherFileTypes = false
    let safeFilm = Self.sanitizeFilenameComponent(config.filmStock)
    let safeDev = Self.sanitizeFilenameComponent(config.developer)
    panel.nameFieldStringValue = "\(safeFilm) - \(safeDev).filmworkflow"
    panel.title = "Save New Film Workflow"

    guard panel.runModal() == .OK, var url = panel.url else { return false }
    if url.pathExtension.lowercased() != "filmworkflow" {
      url = url.deletingPathExtension().appendingPathExtension("filmworkflow")
    }

    let chosenName = url.deletingPathExtension().lastPathComponent
    let created = FilmWorkflowDocument.make(
      from: config,
      name: chosenName.isEmpty ? "\(config.filmStock) Workflow" : chosenName
    )

    guard writeFilmWorkflow(created, to: url) else { return false }

    self.project = nil
    self.filmStrip = nil
    self.filmWorkflow = created
    UserDefaultsTemplate.save(fromWorkflow: created)
    return true
  }

  @discardableResult
  func exportCalibrationToFilmWorkflow(
    analysis: CurveAnalysisResult,
    overlayCurves: [PinnedCurveTest],
    templateSnapshot: ProcessTemplate
  ) -> Bool {
    guard let proj = project, let ds = activeDataset else { return false }
    let panel = NSSavePanel()
    let workflowType = UTType(filenameExtension: "filmworkflow") ?? .filmWorkflow
    panel.allowedContentTypes = [workflowType]
    panel.allowsOtherFileTypes = false
    let safeFilm = Self.sanitizeFilenameComponent(ds.metadata.filmStock)
    let safeDev = Self.sanitizeFilenameComponent(ds.metadata.developer)
    panel.nameFieldStringValue = "\(safeFilm) - \(safeDev).filmworkflow"
    panel.title = "Create Film Workflow from Calibration"

    guard panel.runModal() == .OK, var url = panel.url else { return false }
    if url.pathExtension.lowercased() != "filmworkflow" {
      url = url.deletingPathExtension().appendingPathExtension("filmworkflow")
    }

    let chosenName = url.deletingPathExtension().lastPathComponent
    let workflowDoc = FilmWorkflowDocument.makeFromCalibration(
      project: proj,
      activeDataset: ds,
      analysis: analysis,
      overlayCurves: overlayCurves,
      templateSnapshot: templateSnapshot,
      name: chosenName.isEmpty ? "\(ds.metadata.filmStock) Workflow" : chosenName
    )

    guard writeFilmWorkflow(workflowDoc, to: url) else { return false }
    guard confirmDiscardIfNeeded() else { return true }

    self.project = nil
    self.filmStrip = nil
    self.filmWorkflow = workflowDoc
    self.fileURL = url
    self.hasUnsavedChanges = false
    clearRecoverySnapshot()
    return true
  }

  func openDocument() {
    guard confirmDiscardIfNeeded() else { return }
    let panel = NSOpenPanel()
    let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
    let workflowType = UTType(filenameExtension: "filmworkflow") ?? .filmWorkflow
    let stripType = UTType(filenameExtension: "filmstrip") ?? .filmStrip
    panel.allowedContentTypes = [densityType, workflowType, stripType, .json]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.title = "Open Calibration Project, Film Workflow, or Film Strip"

    guard panel.runModal() == .OK, let url = panel.url else { return }
    loadDocument(from: url)
  }

  func openDocument(from url: URL) {
    guard confirmDiscardIfNeeded() else { return }
    loadDocument(from: url)
  }

  private func loadDocument(from url: URL) {
    let didStartAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if didStartAccessing { url.stopAccessingSecurityScopedResource() }
    }

    do {
      let ext = url.pathExtension.lowercased()
      if ext == "filmstrip" || ext == "csv" {
        guard let imported = FilmStripCSVManager.importCSV(from: url) else {
          presentError(title: "Could Not Open Film Strip", message: "The selected .filmstrip file could not be parsed.")
          return
        }
        let stripDataset = makeDataset(from: imported)
        self.project = nil
        self.filmWorkflow = nil
        self.filmStrip = stripDataset
      } else {
        let data = try Data(contentsOf: url)
        if ext == "filmworkflow" {
          let loadedWF = try JSONDecoder().decode(FilmWorkflowDocument.self, from: data)
          self.project = nil
          self.filmStrip = nil
          self.filmWorkflow = loadedWF
        } else if ext == "densityproj" {
          let loadedProj = try JSONDecoder().decode(DensityProject.self, from: data)
          self.filmWorkflow = nil
          self.filmStrip = nil
          self.project = loadedProj
        } else if let loadedWF = try? JSONDecoder().decode(FilmWorkflowDocument.self, from: data) {
          self.project = nil
          self.filmStrip = nil
          self.filmWorkflow = loadedWF
        } else {
          let loadedProj = try JSONDecoder().decode(DensityProject.self, from: data)
          self.filmWorkflow = nil
          self.filmStrip = nil
          self.project = loadedProj
        }
      }

      self.fileURL = url
      self.hasUnsavedChanges = false
      clearRecoverySnapshot()
      NSDocumentController.shared.noteNewRecentDocumentURL(url)
    } catch {
      presentError(title: "Could Not Open File", message: error.localizedDescription)
    }
  }
  @discardableResult
  func saveDocument() -> Bool {
    if let proj = project {
      if let url = fileURL {
        return writeProject(proj, to: url)
      } else {
        return saveDocumentAs()
      }
    } else if let wf = filmWorkflow {
      if let url = fileURL {
        return writeFilmWorkflow(wf, to: url)
      } else {
        return saveDocumentAs()
      }
    } else if let strip = filmStrip {
      if let url = fileURL {
        return writeFilmStrip(strip, to: url)
      } else {
        return saveDocumentAs()
      }
    }
    return false
  }

  @discardableResult
  func saveDocumentAs() -> Bool {
    if let proj = project {
      let panel = NSSavePanel()
      let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
      panel.allowedContentTypes = [densityType]
      panel.allowsOtherFileTypes = false
      let cleanedName = Self.sanitizeFilenameComponent(proj.name)
      let safeName = cleanedName.isEmpty ? "Calibration Project" : cleanedName
      panel.nameFieldStringValue = "\(safeName).densityproj"
      panel.title = "Save Calibration Project"

      guard panel.runModal() == .OK, var url = panel.url else { return false }
      if url.pathExtension.lowercased() != "densityproj" {
        url = url.deletingPathExtension().appendingPathExtension("densityproj")
      }
      return writeProject(proj, to: url)
    } else if let wf = filmWorkflow {
      let panel = NSSavePanel()
      let workflowType = UTType(filenameExtension: "filmworkflow") ?? .filmWorkflow
      panel.allowedContentTypes = [workflowType]
      panel.allowsOtherFileTypes = false
      let cleanedName = Self.sanitizeFilenameComponent(wf.name)
      let safeName = cleanedName.isEmpty ? "Film Workflow" : cleanedName
      panel.nameFieldStringValue = "\(safeName).filmworkflow"
      panel.title = "Save Film Workflow"

      guard panel.runModal() == .OK, var url = panel.url else { return false }
      if url.pathExtension.lowercased() != "filmworkflow" {
        url = url.deletingPathExtension().appendingPathExtension("filmworkflow")
      }
      return writeFilmWorkflow(wf, to: url)
    } else if let strip = filmStrip {
      let panel = NSSavePanel()
      let stripType = UTType(filenameExtension: "filmstrip") ?? .filmStrip
      panel.allowedContentTypes = [stripType]
      panel.allowsOtherFileTypes = false
      let cleanedNo = Self.sanitizeFilenameComponent(strip.metadata.rollNumber)
      let safeNo = cleanedNo.isEmpty ? "Strip" : "No\(cleanedNo)"
      let cleanedStock = Self.sanitizeFilenameComponent(strip.metadata.filmStock)
      let safeStock = cleanedStock.isEmpty ? "Film Strip" : cleanedStock
      panel.nameFieldStringValue = "\(safeNo) - \(safeStock).filmstrip"
      panel.title = "Save Film Strip"

      guard panel.runModal() == .OK, var url = panel.url else { return false }
      if url.pathExtension.lowercased() != "filmstrip" {
        url = url.deletingPathExtension().appendingPathExtension("filmstrip")
      }
      return writeFilmStrip(strip, to: url)
    }
    return false
  }

  func closeDocument() {
    guard confirmDiscardIfNeeded() else { return }
    project = nil
    filmWorkflow = nil
    filmStrip = nil
    fileURL = nil
    hasUnsavedChanges = false
    clearRecoverySnapshot()
  }

  func importFilmStrip(from url: URL? = nil) {
    guard filmWorkflow == nil && filmStrip == nil else { return }
    let importedRecord: ImportedFilmStripRecord?
    if let url {
      importedRecord = FilmStripCSVManager.importCSV(from: url)
    } else {
      importedRecord = FilmStripCSVManager.importCSV()
    }
    guard let imported = importedRecord else { return }

    var proj = project ?? {
      let remembered = UserDefaultsTemplate.load()
      return DensityProject(
        id: UUID(),
        name: "\(imported.filmStock) Calibration",
        calibrationTask: remembered.calibrationTask,
        enlargerTarget: remembered.enlargerTarget,
        referenceTempC: remembered.referenceTempC,
        activeDatasetID: UUID(),
        datasets: []
      )
    }()

    let newDS = makeDataset(from: imported)
    proj.datasets.append(newDS)
    proj.activeDatasetID = newDS.id
    project = proj
    markDirty()
  }

  private func makeDataset(from imported: ImportedFilmStripRecord) -> DensityDataset {
    let title = imported.rollNumber.isEmpty
      ? "\(imported.filmStock) (\(imported.devTime))"
      : "No. \(imported.rollNumber) — \(imported.filmStock) (\(imported.devTime))"

    return DensityDataset(
      id: UUID(),
      title: title,
      isOverlayed: true,
      wedgeMode: imported.mode,
      metadata: FilmStripMetadata(
        rollNumber: imported.rollNumber,
        testDate: imported.testDate,
        filmStock: imported.filmStock,
        filmBatchNumber: imported.filmBatchNumber,
        filmExpiryDate: imported.filmExpiryDate,
        testedEI: imported.testedEI,
        developer: imported.developer,
        devTime: imported.devTime,
        temperatureC: imported.temperatureC,
        agitation: imported.agitation
      ),
      exposureSettings: UserDefaultsTemplate.load().exposureSettings,
      basePlusFog: imported.basePlusFog,
      rawInputs: imported.rawInputs
    )
  }

  func confirmDiscardIfNeeded() -> Bool {
    guard hasUnsavedChanges, hasOpenDocument else {
      clearRecoverySnapshot()
      return true
    }

    let alert = NSAlert()
    alert.messageText = "Do you want to save changes to \"\(activeDocumentTitle ?? "Untitled")\"?"
    alert.informativeText = "Your changes will be lost if you don't save them."
    alert.addButton(withTitle: "Save")
    alert.addButton(withTitle: "Don't Save")
    alert.addButton(withTitle: "Cancel")
    alert.alertStyle = .warning

    switch alert.runModal() {
    case .alertFirstButtonReturn:
      return saveDocument()
    case .alertSecondButtonReturn:
      clearRecoverySnapshot()
      return true
    default:
      return false
    }
  }

  private func writeProject(_ proj: DensityProject, to url: URL) -> Bool {
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      let data = try encoder.encode(proj)
      try data.write(to: url, options: .atomic)
      self.fileURL = url
      self.hasUnsavedChanges = false
      clearRecoverySnapshot()
      NSDocumentController.shared.noteNewRecentDocumentURL(url)
      return true
    } catch {
      presentError(title: "Could Not Save Project", message: error.localizedDescription)
      return false
    }
  }

  private func writeFilmWorkflow(_ wf: FilmWorkflowDocument, to url: URL) -> Bool {
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      let data = try encoder.encode(wf)
      try data.write(to: url, options: .atomic)
      self.fileURL = url
      self.hasUnsavedChanges = false
      clearRecoverySnapshot()
      NSDocumentController.shared.noteNewRecentDocumentURL(url)
      return true
    } catch {
      presentError(title: "Could Not Save Film Workflow", message: error.localizedDescription)
      return false
    }
  }

  private func writeFilmStrip(_ strip: DensityDataset, to url: URL) -> Bool {
    let analyzed = DensityAnalyzerEngine.analyze(
      mode: strip.wedgeMode,
      basePlusFogText: strip.basePlusFog,
      rawInputs: strip.rawInputs,
      testedEI: strip.metadata.testedEI
    )
    do {
      try FilmStripCSVManager.writeCSV(
        to: url,
        mode: strip.wedgeMode,
        metadata: strip.metadata,
        basePlusFog: strip.basePlusFog,
        rows: analyzed.rows,
        analysis: analyzed.result
      )
      self.fileURL = url
      self.hasUnsavedChanges = false
      clearRecoverySnapshot()
      NSDocumentController.shared.noteNewRecentDocumentURL(url)
      return true
    } catch {
      presentError(title: "Could Not Save Film Strip", message: error.localizedDescription)
      return false
    }
  }

  private func writeRecoverySnapshot() {
    if let proj = project, let data = try? JSONEncoder().encode(proj) {
      try? data.write(to: Self.recoveryProjectURL, options: .atomic)
      try? FileManager.default.removeItem(at: Self.recoveryWorkflowURL)
      try? FileManager.default.removeItem(at: Self.recoveryFilmStripURL)
    } else if let wf = filmWorkflow, let data = try? JSONEncoder().encode(wf) {
      try? data.write(to: Self.recoveryWorkflowURL, options: .atomic)
      try? FileManager.default.removeItem(at: Self.recoveryProjectURL)
      try? FileManager.default.removeItem(at: Self.recoveryFilmStripURL)
    } else if let strip = filmStrip, let data = try? JSONEncoder().encode(strip) {
      try? data.write(to: Self.recoveryFilmStripURL, options: .atomic)
      try? FileManager.default.removeItem(at: Self.recoveryProjectURL)
      try? FileManager.default.removeItem(at: Self.recoveryWorkflowURL)
    }
  }

  private func clearRecoverySnapshot() {
    try? FileManager.default.removeItem(at: Self.recoveryProjectURL)
    try? FileManager.default.removeItem(at: Self.recoveryWorkflowURL)
    try? FileManager.default.removeItem(at: Self.recoveryFilmStripURL)
  }

  private func presentError(title: String, message: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .critical
    alert.runModal()
  }
}
