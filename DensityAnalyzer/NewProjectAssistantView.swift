// -----------------------------------------------------------------------------
// NewProjectAssistantView.swift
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
//   27/12/2026  Paul Willmott - NewProjectAssistantView.swift created to guide
//                               project type selection before project creation
//   28/12/2026  Paul Willmott - Removed Project & Initial Roll Details, removed
//                               Sensitometry Options & sample button, removed
//                               section numbering & fixed sheet height
//   28/12/2026  Paul Willmott - Updated default task to .kodakContrastIndex
//                               after moving negative development to .filmworkflow
//   30/12/2026  Paul Willmott - Updated default task to unified
//                               .developmentTime & sized sheet for 3 tasks
// -----------------------------------------------------------------------------

import SwiftUI

struct NewProjectConfiguration {
  var task: CalibrationTask
}

struct NewProjectAssistantView: View {
  @Bindable var store: ProjectStore
  @Environment(\.dismiss) private var dismiss

  @State private var selectedTask: CalibrationTask = .developmentTime

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image(systemName: selectedTask.systemImage)
          .font(.system(size: 26, weight: .medium))
          .foregroundColor(.accentColor)
          .frame(width: 36, height: 36)

        VStack(alignment: .leading, spacing: 2) {
          Text("New Calibration Project")
            .font(.title3.bold())
          Text("Choose the sensitometric calibration task for this project.")
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Spacer()
      }
      .padding(.horizontal, 18)
      .padding(.vertical, 14)
      .background(Color(NSColor.controlBackgroundColor))

      Divider()

      Form {
        Section("Choose Calibration Task") {
          ForEach(CalibrationTask.allCases) { task in
            let isSelected = selectedTask == task
            HStack(spacing: 10) {
              Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundColor(isSelected ? .accentColor : .secondary)

              Image(systemName: task.systemImage)
                .foregroundColor(isSelected ? .accentColor : .secondary)
                .frame(width: 18)

              VStack(alignment: .leading, spacing: 2) {
                Text(task.menuTitle)
                  .font(.body.weight(isSelected ? .semibold : .regular))
                Text(task.subtitle)
                  .font(.caption)
                  .foregroundColor(.secondary)
              }

              Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
            .onTapGesture {
              selectedTask = task
            }
          }
        }
      }
      .formStyle(.grouped)
      .controlSize(.regular)

      Divider()

      HStack(spacing: 10) {
        Button("Cancel") {
          dismiss()
        }
        .keyboardShortcut(.cancelAction)

        Spacer()

        Button("Create Project…") {
          let config = NewProjectConfiguration(task: selectedTask)
          if store.createProject(from: config) {
            dismiss()
          }
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(Color(NSColor.controlBackgroundColor))
    }
    .frame(width: 560, height: 375)
    .onAppear {
      let remembered = UserDefaultsTemplate.load()
      selectedTask = remembered.calibrationTask
    }
  }
}
