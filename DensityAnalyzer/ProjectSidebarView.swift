// -----------------------------------------------------------------------------
// ProjectSidebarView.swift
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
//   26/12/2026  Paul Willmott - ProjectSidebarView.swift created
//   27/12/2026  Paul Willmott - Converted to 2-space indentation
//   28/12/2026  Paul Willmott - Added Calibration Task picker to Project section
//                               and Enlarger Target picker inside sidebar
//   30/12/2026  Paul Willmott - Added squared +/- footer buttons, matched
//                               .headline headers to right-hand form sections,
//                               standardized Film Strip terminology & updated
//                               CalibrationTask.temperatureConstantK case
// -----------------------------------------------------------------------------

import SwiftUI
import UniformTypeIdentifiers

struct ProjectSidebarView: View {
  @Bindable var store: ProjectStore
  let project: DensityProject

  private let refTemperatures: [Double] = [18.0, 20.0, 21.0, 22.0, 24.0]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Calibration Project")
            .font(.headline)
          Spacer()
          if store.hasUnsavedChanges {
            Text("Edited")
              .font(.caption)
              .foregroundColor(.orange)
          }
        }

        TextField("Project Name", text: Binding(
          get: { project.name },
          set: { newName in
            store.updateProject { $0.name = newName }
          }
        ))
        .textFieldStyle(.roundedBorder)
        .font(.callout)

        Picker("Calibration Goal", selection: Binding(
          get: { project.calibrationTask },
          set: { newTask in
            store.updateProject { $0.calibrationTask = newTask }
          }
        )) {
          ForEach(CalibrationTask.allCases) { task in
            Text(task.shortTitle).tag(task)
          }
        }
        .labelsHidden()
        .controlSize(.small)

        if project.calibrationTask != .isoFilmSpeed {
          Picker("Enlarger Target", selection: Binding(
            get: { project.enlargerTarget },
            set: { newTarget in
              store.updateProject { $0.enlargerTarget = newTarget }
            }
          )) {
            ForEach(EnlargerTarget.allCases) { target in
              Text(target.rawValue).tag(target)
            }
          }
          .labelsHidden()
          .controlSize(.small)
        }

        if project.calibrationTask == .temperatureConstantK {
          HStack {
            Text("Target Temp:")
              .font(.caption)
              .foregroundColor(.secondary)
            Spacer()
            Picker("Reference Temp", selection: Binding(
              get: { project.referenceTempC },
              set: { newTemp in
                store.updateProject { $0.referenceTempC = newTemp }
              }
            )) {
              ForEach(refTemperatures, id: \.self) { t in
                Text(String(format: "%.0f°C", t)).tag(t)
              }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 72)
          }
        }
      }
      .padding(12)

      Divider()

      HStack {
        Text("Film Strips (\(project.datasets.count))")
          .font(.headline)
        Spacer()
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      List {
        ForEach(Array(project.datasets.enumerated()), id: \.element.id) { index, ds in
          let isActive = ds.id == (store.activeDataset?.id ?? project.activeDatasetID)
          let swatchColor = swatchColorFor(dataset: ds, isActive: isActive, index: index)

          HStack(spacing: 8) {
            Button {
              if !isActive {
                store.toggleOverlay(ds.id)
              }
            } label: {
              Image(systemName: isActive ? "record.circle.fill" : (ds.isOverlayed ? "checkmark.circle.fill" : "circle"))
                .foregroundColor(isActive ? .red : (ds.isOverlayed ? swatchColor : .secondary))
            }
            .buttonStyle(.borderless)
            .help(isActive ? "Active curve (always plotted)" : "Toggle curve overlay on graph")

            VStack(alignment: .leading, spacing: 2) {
              Text(ds.displayTitle)
                .font(.callout.weight(isActive ? .semibold : .regular))
                .lineLimit(1)

              Text("\(ds.metadata.devTime) @ \(ds.metadata.formattedTemp) • EI \(ds.metadata.testedEI)")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
          }
          .padding(.vertical, 3)
          .padding(.horizontal, 6)
          .background(isActive ? Color.accentColor.opacity(0.15) : Color.clear)
          .cornerRadius(6)
          .contentShape(Rectangle())
          .onTapGesture {
            store.selectFilmStrip(ds.id)
          }
          .contextMenu {
            Button("Duplicate Film Strip") {
              store.duplicateFilmStrip(ds)
            }
            Button("Delete Film Strip", role: .destructive) {
              store.deleteFilmStrip(ds.id)
            }
            .disabled(project.datasets.count <= 1)
          }
        }
      }
      .listStyle(.sidebar)
      .onDrop(of: [.fileURL], isTargeted: nil) { providers in
        for provider in providers {
          _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            let ext = url.pathExtension.lowercased()
            if ext == "filmstrip" || ext == "csv" {
              Task { @MainActor in
                store.importFilmStrip(from: url)
              }
            }
          }
        }
        return true
      }

      Divider()

      HStack(spacing: 6) {
        Button {
          store.addNewFilmStrip()
        } label: {
          Image(systemName: "plus")
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 5))
        .controlSize(.small)
        .help("Add New Film Strip to Project")

        Button {
          if let active = store.activeDataset {
            store.deleteFilmStrip(active.id)
          }
        } label: {
          Image(systemName: "minus")
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 5))
        .controlSize(.small)
        .disabled(project.datasets.count <= 1)
        .help("Remove Selected Film Strip")

        Spacer()
      }
      .padding(8)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .background(Color(NSColor.controlBackgroundColor))
  }

  private func swatchColorFor(dataset: DensityDataset, isActive: Bool, index: Int) -> Color {
    if isActive { return .red }
    let overlays = project.datasets.filter { $0.id != store.activeDataset?.id && $0.isOverlayed }
    if let pos = overlays.firstIndex(where: { $0.id == dataset.id }) {
      return GraphPaperCanvas.overlayColors[pos % GraphPaperCanvas.overlayColors.count]
    }
    return .secondary
  }
}
