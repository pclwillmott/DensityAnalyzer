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
//     26/12/2026  Paul Willmott - ProjectStore.swift created
// -----------------------------------------------------------------------------

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
@Observable
final class ProjectStore {
    var project: DensityProject? {
        didSet {
            if project != nil {
                writeRecoverySnapshot()
            }
        }
    }
    var fileURL: URL?
    var hasUnsavedChanges: Bool = false
    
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
            self.project = DensityProject.makeDefault()
            self.hasUnsavedChanges = false
        }
    }
    
    var activeDatasetIndex: Int? {
        guard let proj = project else { return nil }
        return proj.datasets.firstIndex(where: { $0.id == proj.activeDatasetID }) ?? (proj.datasets.isEmpty ? nil : 0)
    }
    
    var activeDataset: DensityDataset? {
        guard let proj = project, let idx = activeDatasetIndex else { return nil }
        return proj.datasets[idx]
    }
    
    func updateActiveDataset(_ transform: (inout DensityDataset) -> Void) {
        guard let idx = activeDatasetIndex, project != nil else { return }
        transform(&project!.datasets[idx])
        hasUnsavedChanges = true
        if let proj = project {
            UserDefaultsTemplate.save(from: proj, activeDataset: proj.datasets[idx])
        }
    }
    
    func updateEnlargerTarget(_ target: EnlargerTarget) {
        guard project != nil else { return }
        project!.enlargerTarget = target
        hasUnsavedChanges = true
        if let proj = project {
            UserDefaultsTemplate.save(from: proj, activeDataset: activeDataset)
        }
    }
    
    func selectDataset(_ id: UUID) {
        guard project != nil else { return }
        project!.activeDatasetID = id
    }
    
    func toggleOverlay(_ id: UUID) {
        guard let idx = project?.datasets.firstIndex(where: { $0.id == id }) else { return }
        project!.datasets[idx].isOverlayed.toggle()
        hasUnsavedChanges = true
    }
    
    func addNewDataset() {
        guard project != nil else {
            newProject()
            return
        }
        let nextNum = project!.datasets.count + 1
        var newDS = DensityDataset.makeDefault(index: nextNum)
        if let current = activeDataset {
            newDS.wedgeMode = current.wedgeMode
            newDS.metadata.filmStock = current.metadata.filmStock
            newDS.metadata.testedEI = current.metadata.testedEI
            newDS.metadata.developer = current.metadata.developer
            newDS.metadata.temperatureC = current.metadata.temperatureC
            newDS.metadata.agitation = current.metadata.agitation
            newDS.exposureSettings = current.exposureSettings
            newDS.basePlusFog = current.basePlusFog
        }
        project!.datasets.append(newDS)
        project!.activeDatasetID = newDS.id
        hasUnsavedChanges = true
    }
  func duplicateDataset(_ dataset: DensityDataset) {
      guard project != nil else { return }
      var copy = dataset
      copy.id = UUID()
      copy.title = "\(dataset.title) Copy"
      project!.datasets.append(copy)
      project!.activeDatasetID = copy.id
      hasUnsavedChanges = true
  }
  
  func deleteDataset(_ id: UUID) {
      guard project != nil, project!.datasets.count > 1 else { return }
      project!.datasets.removeAll { $0.id == id }
      if project!.activeDatasetID == id, let first = project!.datasets.first {
          project!.activeDatasetID = first.id
      }
      hasUnsavedChanges = true
  }
  
  func newProject() {
      guard confirmDiscardIfNeeded() else { return }
      project = DensityProject.makeDefault()
      fileURL = nil
      hasUnsavedChanges = false
      clearRecoverySnapshot()
  }
  
  func openProject() {
      guard confirmDiscardIfNeeded() else { return }
      let panel = NSOpenPanel()
      let densityType = UTType(filenameExtension: "densityproj") ?? .densityProject
      panel.allowedContentTypes = [densityType, .json]
      panel.allowsMultipleSelection = false
      panel.canChooseDirectories = false
      panel.title = "Open Calibration Project"
      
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
          writeRecoverySnapshot()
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
      panel.title = "Save Calibration Project"
      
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
      if project == nil {
          project = DensityProject(
              id: UUID(),
              name: "\(imported.filmStock) Calibration",
              enlargerTarget: UserDefaultsTemplate.load().enlargerTarget,
              activeDatasetID: UUID(),
              datasets: []
          )
      }
      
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
      
      project!.datasets.append(newDS)
      project!.activeDatasetID = newDS.id
      hasUnsavedChanges = true
  }
  
  func confirmDiscardIfNeeded() -> Bool {
      guard hasUnsavedChanges, project != nil else { return true }
      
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
}
