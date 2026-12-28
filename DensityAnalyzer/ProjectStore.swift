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
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
@Observable
final class ProjectStore {
  var project: DensityProject?
  var fileURL: URL?
  var hasUnsavedChanges: Bool = false
  var isShowingNewProjectAssistant: Bool = false

  private static var recoveryURL: URL {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = appSupport.appendingPathComponent("DensityAnalyzer", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("RecoveryProject.json")
  }

  init() {
    if let data = try? Data(contentsOf: Self.recoveryURL),
       let recovered = try? JSONDecoder().decode(DensityProject.self, from: data) {
      self.project = recovered
      self.hasUnsavedChanges = true
    } else {
      // Standard macOS multi-template launch: present Open / Create launcher
      self.project = nil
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

  func selectDataset(_ id: UUID) {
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

  func addNewDataset() {
    guard var proj = project else {
      beginNewProjectFlow()
      return
    }
    let nextNum = proj.datasets.count + 1
    var newDS = DensityDataset.makeDefault(index: nextNum)
    if !proj.calibrationTask.isSensitometric {
      newDS.title = String(format: "Roll %02d", nextNum)
    }
    if let current = activeDataset {
      newDS.wedgeMode = current.wedgeMode
      newDS.metadata.filmStock = current.metadata.filmStock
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

  func duplicateDataset(_ dataset: DensityDataset) {
    guard var proj = project else { return }
    var copy = dataset
    copy.id = UUID()
    copy.title = "\(dataset.title) Copy"
    proj.datasets.append(copy)
    proj.activeDatasetID = copy.id
    project = proj
    markDirty()
  }

  func deleteDataset(_ id: UUID) {
    guard var proj = project, proj.datasets.count > 1 else { return }
    proj.datasets.removeAll { $0.id == id }
    if proj.activeDatasetID == id, let first = proj.datasets.first {
      proj.activeDatasetID = first.id
    }
    project = proj
    markDirty()
  }

  func beginNewProjectFlow() {
    guard confirmDiscardIfNeeded() else { return }
    isShowingNewProjectAssistant = true
  }
  @discardableResult
  func createProject(from config: NewProjectConfiguration) -> Bool {
    let panel = NSSavePanel()
    let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
    panel.allowedContentTypes = [densityType]
    panel.allowsOtherFileTypes = false
    let defaultSafeName = config.task.defaultProjectName.replacingOccurrences(of: " ", with: "-")
    panel.nameFieldStringValue = "\(defaultSafeName).densityproj"
    panel.title = "Save New Project"

    guard panel.runModal() == .OK, var url = panel.url else {
      return false
    }
    if url.pathExtension.lowercased() != "densityproj" {
      url = url.deletingPathExtension().appendingPathExtension("densityproj")
    }

    let chosenName = url.deletingPathExtension().lastPathComponent
    let remembered = UserDefaultsTemplate.load()

    var initialDataset = DensityDataset(
      id: UUID(),
      title: config.task == .developNegative ? "Roll 01" : "Test 01",
      isOverlayed: true,
      wedgeMode: remembered.wedgeMode,
      metadata: RollMetadata(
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
    initialDataset.exposureSettings.clampMeteredAperture(for: remembered.wedgeMode)

    let created = DensityProject(
      id: UUID(),
      name: chosenName.isEmpty ? config.task.defaultProjectName : chosenName,
      calibrationTask: config.task,
      enlargerTarget: remembered.enlargerTarget,
      ilfordGBarTarget: remembered.ilfordGBarTarget,
      referenceTempC: remembered.referenceTempC,
      activeDatasetID: initialDataset.id,
      datasets: [initialDataset]
    )

    guard writeProject(created, to: url) else {
      return false
    }

    self.project = created
    UserDefaultsTemplate.save(from: created, activeDataset: initialDataset)
    return true
  }

  func openProject() {
    guard confirmDiscardIfNeeded() else { return }
    let panel = NSOpenPanel()
    let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
    panel.allowedContentTypes = [densityType, .json]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.title = "Open Project"

    guard panel.runModal() == .OK, let url = panel.url else { return }
    loadProject(from: url)
  }

  func openProject(from url: URL) {
    guard confirmDiscardIfNeeded() else { return }
    loadProject(from: url)
  }

  private func loadProject(from url: URL) {
    let didStartAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if didStartAccessing { url.stopAccessingSecurityScopedResource() }
    }

    do {
      let data = try Data(contentsOf: url)
      let loaded = try JSONDecoder().decode(DensityProject.self, from: data)
      self.project = loaded
      self.fileURL = url
      self.hasUnsavedChanges = false
      clearRecoverySnapshot()
      NSDocumentController.shared.noteNewRecentDocumentURL(url)
    } catch {
      presentError(title: "Could Not Open Project", message: error.localizedDescription)
    }
  }

  @discardableResult
  func saveProject() -> Bool {
    guard let proj = project else { return false }
    if let url = fileURL {
      return writeProject(proj, to: url)
    } else {
      return saveProjectAs()
    }
  }

  @discardableResult
  func saveProjectAs() -> Bool {
    guard let proj = project else { return false }
    let panel = NSSavePanel()
    let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
    panel.allowedContentTypes = [densityType]
    panel.allowsOtherFileTypes = false
    let safeName = proj.name.isEmpty ? "Calibration-Project" : proj.name.replacingOccurrences(of: " ", with: "-")
    panel.nameFieldStringValue = "\(safeName).densityproj"
    panel.title = "Save Project"

    guard panel.runModal() == .OK, var url = panel.url else { return false }
    if url.pathExtension.lowercased() != "densityproj" {
      url = url.deletingPathExtension().appendingPathExtension("densityproj")
    }
    return writeProject(proj, to: url)
  }

  func closeProject() {
    guard confirmDiscardIfNeeded() else { return }
    project = nil
    fileURL = nil
    hasUnsavedChanges = false
    clearRecoverySnapshot()
  }

  func importCSVAsDataset() {
    guard let imported = RollCSVManager.importCSV() else { return }
    var proj = project ?? {
      let remembered = UserDefaultsTemplate.load()
      let task = remembered.calibrationTask.isSensitometric ? remembered.calibrationTask : .kodakContrastIndex
      return DensityProject(
        id: UUID(),
        name: "\(imported.filmStock) Calibration",
        calibrationTask: task,
        enlargerTarget: remembered.enlargerTarget,
        ilfordGBarTarget: remembered.ilfordGBarTarget,
        referenceTempC: remembered.referenceTempC,
        activeDatasetID: UUID(),
        datasets: []
      )
    }()

    let title = imported.rollNumber.isEmpty
      ? "\(imported.filmStock) (\(imported.devTime))"
      : "No. \(imported.rollNumber) — \(imported.filmStock) (\(imported.devTime))"

    let newDS = DensityDataset(
      id: UUID(),
      title: title,
      isOverlayed: true,
      wedgeMode: imported.mode,
      metadata: RollMetadata(
        rollNumber: imported.rollNumber,
        testDate: imported.testDate,
        filmStock: imported.filmStock,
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

    proj.datasets.append(newDS)
    proj.activeDatasetID = newDS.id
    project = proj
    markDirty()
  }

  func confirmDiscardIfNeeded() -> Bool {
    guard hasUnsavedChanges, project != nil else {
      clearRecoverySnapshot()
      return true
    }

    let alert = NSAlert()
    alert.messageText = "Do you want to save changes to \"\(project?.name ?? "Untitled")\"?"
    alert.informativeText = "Your changes will be lost if you don't save them."
    alert.addButton(withTitle: "Save")
    alert.addButton(withTitle: "Don't Save")
    alert.addButton(withTitle: "Cancel")
    alert.alertStyle = .warning

    switch alert.runModal() {
    case .alertFirstButtonReturn:
      return saveProject()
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

  private func writeRecoverySnapshot() {
    guard let proj = project, let data = try? JSONEncoder().encode(proj) else { return }
    try? data.write(to: Self.recoveryURL, options: .atomic)
  }

  private func clearRecoverySnapshot() {
    try? FileManager.default.removeItem(at: Self.recoveryURL)
  }

  private func presentError(title: String, message: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .critical
    alert.runModal()
  }

  #if DEBUG
  func createSampleProject(for task: CalibrationTask) {
    let targetTask = task.isSensitometric ? task : .kodakContrastIndex
    project = SampleProjectFixtures.makeSampleProject(for: targetTask)
    fileURL = nil
    hasUnsavedChanges = false
    clearRecoverySnapshot()
  }

  func loadSampleProjectForCurrentTask() {
    let task = project?.calibrationTask ?? .kodakContrastIndex
    createSampleProject(for: task)
  }
  #endif
}
