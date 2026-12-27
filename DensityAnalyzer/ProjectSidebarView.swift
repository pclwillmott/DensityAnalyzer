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
//   27/12/2026  Paul Willmott - ProjectSidebarView.swift created with task
//                               selection control & 2-space indentation
//   27/12/2026  Paul Willmott - Replaced interactive task picker with read-only
//                               Project Type badge set at project creation
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct ProjectSidebarView: View {
  @Bindable var store: ProjectStore
  let project: DensityProject

  var body: some View {
    let isSensitometric = project.calibrationTask.isSensitometric

    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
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
          get: { project.name },
          set: { newVal in
            store.updateProject { $0.name = newVal }
          }
        ))
        .textFieldStyle(.roundedBorder)
        .font(.subheadline.weight(.semibold))

        VStack(alignment: .leading, spacing: 3) {
          Text("PROJECT TYPE")
            .font(.caption2.bold())
            .foregroundColor(.secondary)

          HStack(spacing: 6) {
            Image(systemName: project.calibrationTask.systemImage)
              .foregroundColor(.accentColor)
            Text(project.calibrationTask.menuTitle)
              .font(.caption.weight(.semibold))
              .foregroundColor(.primary)
              .lineLimit(1)
          }

          Text(project.calibrationTask.subtitle)
            .font(.caption2)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
      }
      .padding(10)

      Divider()

      HStack {
        Text(isSensitometric ? "DATASETS (\(project.datasets.count))" : "ROLLS (\(project.datasets.count))")
          .font(.caption2.bold())
          .foregroundColor(.secondary)
        Spacer()
        Button {
          store.addNewDataset()
        } label: {
          Image(systemName: "plus")
        }
        .buttonStyle(.borderless)
        .help(isSensitometric ? "Add New Dataset to Project" : "Add New Roll to Project")
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 6)

      List {
        ForEach(project.datasets) { ds in
          let isSelected = ds.id == project.activeDatasetID
          HStack(spacing: 8) {
            if isSensitometric {
              Button {
                store.toggleOverlay(ds.id)
              } label: {
                Image(systemName: ds.isOverlayed ? "checkmark.circle.fill" : "circle")
                  .foregroundColor(ds.isOverlayed ? .teal : .secondary)
              }
              .buttonStyle(.plain)
              .help(overlayHelpText(for: project.calibrationTask))
            } else {
              Image(systemName: "film")
                .font(.caption)
                .foregroundColor(isSelected ? .accentColor : .secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
              Text(ds.displayTitle)
                .font(.caption.weight(isSelected ? .bold : .medium))
                .lineLimit(1)
              Text(datasetSubtitle(for: ds, task: project.calibrationTask))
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
            Button(isSensitometric ? "Duplicate Dataset" : "Duplicate Roll") {
              store.duplicateDataset(ds)
            }
            Button(isSensitometric ? "Delete Dataset" : "Delete Roll", role: .destructive) {
              store.deleteDataset(ds.id)
            }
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
          Label(isSensitometric ? "New Dataset" : "New Roll", systemImage: "plus.rectangle.on.rectangle")
            .frame(maxWidth: .infinity)
        }

        if isSensitometric {
          Button {
            store.importCSVAsDataset()
          } label: {
            Label("Import CSV Dataset…", systemImage: "square.and.arrow.down")
              .frame(maxWidth: .infinity)
          }

          #if DEBUG
          Button {
            store.loadSampleProjectForCurrentTask()
          } label: {
            Label("Load Task Sample", systemImage: "flask")
              .frame(maxWidth: .infinity)
          }
          #endif
        }
      }
      .padding(10)
    }
    .background(Color(NSColor.controlBackgroundColor))
  }

  private func overlayHelpText(for task: CalibrationTask) -> String {
    switch task {
    case .developNegative:
      return ""
    case .kodakContrastIndex:
      return "Overlay curve & include in Time/C.I. fit"
    case .ilfordAverageGradient:
      return "Overlay curve & include in Time/Ḡ fit"
    case .temperatureConstantK:
      return "Overlay curve & include in Temperature (k) fit"
    case .isoFilmSpeed:
      return "Overlay curve & include in ISO 6:1993 Annex A speed fit"
    }
  }

  private func datasetSubtitle(for ds: DensityDataset, task: CalibrationTask) -> String {
    switch task {
    case .developNegative:
      return "\(ds.metadata.filmStock) • \(ds.metadata.developer) • \(ds.metadata.devTime)"
    case .temperatureConstantK:
      return "\(ds.metadata.formattedTemp) • \(ds.metadata.devTime) • \(ds.metadata.developer)"
    default:
      return "\(ds.metadata.filmStock) • \(ds.metadata.devTime)"
    }
  }
}
