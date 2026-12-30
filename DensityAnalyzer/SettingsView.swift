// -----------------------------------------------------------------------------
// SettingsView.swift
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
//   30/12/2026  Paul Willmott - SettingsView.swift created with master-detail
//                               sidebar for Process Templates and Camera Lenses
//   30/12/2026  Paul Willmott - Standardized ProcessTemplateStore &
//                               ProcessTemplateDetailForm naming and wired
//                               LensLibraryStore.pendingSettingsLensID
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

enum SettingsCategory: String, CaseIterable, Identifiable {
  case processTemplates = "Process Templates"
  case cameraLenses = "Camera Lenses"

  var id: String { rawValue }

  var systemImage: String {
    switch self {
    case .processTemplates: return "timer"
    case .cameraLenses:     return "camera.aperture"
    }
  }
}

struct SettingsView: View {
  @Bindable var workflowStore: ProcessTemplateStore
  @Bindable var lensStore: LensLibraryStore

  @State private var selectedCategory: SettingsCategory = .processTemplates
  @State private var selectedWorkflowID: UUID?
  @State private var selectedLensID: UUID?

  var body: some View {
    HSplitView {
      settingsSidebar
        .frame(minWidth: 235, idealWidth: 260, maxWidth: 320)

      detailPane
        .frame(minWidth: 500, idealWidth: 580, maxWidth: .infinity)
    }
    .frame(width: 840, height: 560)
    .onAppear {
      if lensStore.pendingSettingsLensID != nil {
        selectedCategory = .cameraLenses
      }
      if selectedWorkflowID == nil {
        selectedWorkflowID = workflowStore.templates.first?.id
      }
      if selectedLensID == nil {
        selectedLensID = lensStore.pendingSettingsLensID ?? lensStore.lenses.first?.id
      }
      if lensStore.pendingSettingsLensID != nil {
        lensStore.pendingSettingsLensID = nil
      }
    }
    .onChange(of: lensStore.pendingSettingsLensID) {
      if let targetID = lensStore.pendingSettingsLensID {
        selectedCategory = .cameraLenses
        selectedLensID = targetID
        lensStore.pendingSettingsLensID = nil
      }
    }
  }

  private var settingsSidebar: some View {
    VStack(spacing: 0) {
      Picker("Settings Category", selection: $selectedCategory) {
        ForEach(SettingsCategory.allCases) { category in
          Text(category.rawValue).tag(category)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .padding(10)

      Divider()

      Group {
        switch selectedCategory {
        case .processTemplates:
          processTemplatesList
        case .cameraLenses:
          cameraLensesList
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      Divider()

      sidebarFooter
    }
    .background(Color(NSColor.controlBackgroundColor))
  }
  private var processTemplatesList: some View {
    List(selection: $selectedWorkflowID) {
      ForEach(workflowStore.templates) { tpl in
        VStack(alignment: .leading, spacing: 2) {
          Text(tpl.name.isEmpty ? "Untitled Template" : tpl.name)
            .font(.callout.weight(.medium))
            .lineLimit(1)
          Text("\(tpl.steps.count) steps • \(tpl.fixerPreset.name)")
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 3)
        .tag(tpl.id)
        .contextMenu {
          Button("Duplicate Template") {
            let copy = workflowStore.duplicateTemplate(tpl)
            selectedWorkflowID = copy.id
          }
          Button("Delete Template", role: .destructive) {
            workflowStore.deleteTemplate(tpl.id)
            if selectedWorkflowID == tpl.id {
              selectedWorkflowID = workflowStore.templates.first?.id
            }
          }
          .disabled(workflowStore.templates.count <= 1)
        }
      }
    }
    .listStyle(.sidebar)
  }

  private var cameraLensesList: some View {
    List(selection: $selectedLensID) {
      ForEach(lensStore.lenses) { lens in
        VStack(alignment: .leading, spacing: 2) {
          Text(lens.name.isEmpty ? "Untitled Lens" : lens.name)
            .font(.callout.weight(.medium))
            .lineLimit(1)
          Text("\(lens.widestAperture.label) – \(lens.narrowestAperture.label) • \(lens.supportsHalfStops ? "1/2-Stop" : "Full-Stop")")
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 3)
        .tag(lens.id)
        .contextMenu {
          Button("Duplicate Lens") {
            let copy = lensStore.duplicateLens(lens)
            selectedLensID = copy.id
          }
          Button("Delete Lens", role: .destructive) {
            lensStore.deleteLens(lens.id)
            if selectedLensID == lens.id {
              selectedLensID = lensStore.lenses.first?.id
            }
          }
          .disabled(lensStore.lenses.count <= 1)
        }
      }
    }
    .listStyle(.sidebar)
  }

  private var sidebarFooter: some View {
    HStack(spacing: 6) {
      Button {
        switch selectedCategory {
        case .processTemplates:
          let created = workflowStore.addTemplate()
          selectedWorkflowID = created.id
        case .cameraLenses:
          let created = lensStore.addLens()
          selectedLensID = created.id
        }
      } label: {
        Image(systemName: "plus")
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.bordered)
      .buttonBorderShape(.roundedRectangle(radius: 5))
      .controlSize(.small)
      .help(selectedCategory == .processTemplates ? "Add Process Template" : "Add Camera Lens")

      Button {
        switch selectedCategory {
        case .processTemplates:
          if let id = selectedWorkflowID {
            workflowStore.deleteTemplate(id)
            selectedWorkflowID = workflowStore.templates.first?.id
          }
        case .cameraLenses:
          if let id = selectedLensID {
            lensStore.deleteLens(id)
            selectedLensID = lensStore.lenses.first?.id
          }
        }
      } label: {
        Image(systemName: "minus")
          .frame(width: 24, height: 24)
          .contentShape(Rectangle())
      }
      .buttonStyle(.bordered)
      .buttonBorderShape(.roundedRectangle(radius: 5))
      .controlSize(.small)
      .disabled(
        selectedCategory == .processTemplates
          ? workflowStore.templates.count <= 1
          : lensStore.lenses.count <= 1
      )
      .help(selectedCategory == .processTemplates ? "Delete Selected Template" : "Delete Selected Lens")

      Spacer()

      Button("Reset Defaults…") {
        confirmResetDefaults()
      }
      .controlSize(.small)
    }
    .padding(8)
    .background(Color(NSColor.controlBackgroundColor))
  }

  @ViewBuilder
  private var detailPane: some View {
    switch selectedCategory {
    case .processTemplates:
      processTemplateDetailPane
    case .cameraLenses:
      cameraLensDetailPane
    }
  }

  @ViewBuilder
  private var processTemplateDetailPane: some View {
    let resolvedID = selectedWorkflowID ?? workflowStore.templates.first?.id
    if let id = resolvedID,
       let index = workflowStore.templates.firstIndex(where: { $0.id == id }) {
      ProcessTemplateDetailForm(template: $workflowStore.templates[index])
    } else {
      Text("Select a Process Template")
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
  @ViewBuilder
  private var cameraLensDetailPane: some View {
    let resolvedID = selectedLensID ?? lensStore.lenses.first?.id
    if let id = resolvedID,
       let index = lensStore.lenses.firstIndex(where: { $0.id == id }) {
      let lens = lensStore.lenses[index]

      Form {
        Section {
          SettingsHeaderCard(
            systemImage: "camera.aperture",
            tint: .accentColor,
            title: "Camera Lens Library",
            subtitle: "Configure your lenses, maximum/minimum apertures, and half-stop aperture clicks for step-wedge exposure sheets."
          )
        }

        Section("Lens Specifications") {
          TextField("Lens Name", text: $lensStore.lenses[index].name, prompt: Text("e.g., 50mm f/1.4 Planar"))

          Picker("Maximum Aperture (Widest)", selection: Binding(
            get: { lensStore.lenses[index].widestAperture },
            set: { newWide in
              lensStore.lenses[index].widestAperture = newWide
              if newWide.rawValue > lensStore.lenses[index].narrowestAperture.rawValue {
                lensStore.lenses[index].narrowestAperture = newWide
              }
            }
          )) {
            ForEach(LensApertureValue.allCases) { ap in
              Text(ap.label).tag(ap)
            }
          }

          Picker("Minimum Aperture (Narrowest)", selection: Binding(
            get: { lensStore.lenses[index].narrowestAperture },
            set: { newNarrow in
              lensStore.lenses[index].narrowestAperture = newNarrow
              if newNarrow.rawValue < lensStore.lenses[index].widestAperture.rawValue {
                lensStore.lenses[index].widestAperture = newNarrow
              }
            }
          )) {
            ForEach(LensApertureValue.allCases) { ap in
              Text(ap.label).tag(ap)
            }
          }

          Toggle("Supports Half-Stop Aperture Clicks", isOn: $lensStore.lenses[index].supportsHalfStops)
        }

        Section("Usable Aperture Scale") {
          let fullStops = lens.availableApertures(allowHalfStops: false)
          let halfStops = lens.availableApertures(allowHalfStops: true)

          LabeledContent("1-Stop Clicks (11-Step)") {
            Text(fullStops.map(\.label).joined(separator: ", "))
              .font(.caption.monospacedDigit())
              .foregroundColor(.secondary)
              .multilineTextAlignment(.trailing)
          }

          if lens.supportsHalfStops {
            LabeledContent("1/2-Stop Clicks (21-Step)") {
              Text(halfStops.map(\.label).joined(separator: ", "))
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
            }
          } else {
            Text("Enable half-stop clicks if this lens has intermediate detents or an unclicked aperture ring.")
              .font(.caption)
              .foregroundColor(.secondary)
          }
        }
      }
      .formStyle(.grouped)
      .controlSize(.regular)
    } else {
      Text("Select a Camera Lens")
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private func confirmResetDefaults() {
    let alert = NSAlert()
    switch selectedCategory {
    case .processTemplates:
      alert.messageText = "Reset Process Templates to Defaults?"
      alert.informativeText = "This will replace your custom templates with the built-in darkroom process templates."
    case .cameraLenses:
      alert.messageText = "Reset Camera Lenses to Defaults?"
      alert.informativeText = "This will replace your lens library with the default preset lenses."
    }
    alert.addButton(withTitle: "Reset")
    alert.addButton(withTitle: "Cancel")
    alert.alertStyle = .warning

    if alert.runModal() == .alertFirstButtonReturn {
      switch selectedCategory {
      case .processTemplates:
        workflowStore.resetToDefaults()
        selectedWorkflowID = workflowStore.templates.first?.id
      case .cameraLenses:
        lensStore.resetToDefaults()
        selectedLensID = lensStore.lenses.first?.id
      }
    }
  }
}

struct SettingsHeaderCard: View {
  let systemImage: String
  let tint: Color
  let title: String
  let subtitle: String

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: systemImage)
        .font(.system(size: 24))
        .foregroundColor(tint)
        .frame(width: 34)

      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.headline)
        Text(subtitle)
          .font(.caption)
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.vertical, 2)
  }
}
