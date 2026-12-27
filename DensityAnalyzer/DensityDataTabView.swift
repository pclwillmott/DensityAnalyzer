// -----------------------------------------------------------------------------
// DensityDataTabView.swift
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
//   27/12/2026  Paul Willmott - DensityDataTabView.swift extracted from
//                               ContentView.swift & formatted with 2-space indent
//   27/12/2026  Paul Willmott - Replaced grouped Form padding with compact card
//                               container so all 11 steps fit cleanly on screen
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct DensityDataTabView: View {
  @Bindable var store: ProjectStore
  let dataset: DensityDataset
  let analyzedRows: [ZoneDensityRow]
  @FocusState private var focusedStep: Int?

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          Text("Measured Transmission Densities")
            .font(.headline)
            .padding(.horizontal, 4)

          Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            GridRow {
              Text("Step / Zone")
              Text("log E")
                .gridColumnAlignment(.trailing)
              Text("Raw D")
                .gridColumnAlignment(.center)
              Text("Net D")
                .gridColumnAlignment(.trailing)
              Text("Note")
                .gridColumnAlignment(.leading)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(.secondary)
            .padding(.bottom, 2)

            Divider()
              .gridCellUnsizedAxes([.horizontal, .vertical])

            ForEach(Array(analyzedRows.enumerated()), id: \.element.id) { index, row in
              GridRow {
                Text(row.stepLabel)
                  .font(.callout.weight(row.isBasePlusFog ? .semibold : .regular))
                  .lineLimit(1)

                Text(row.isBasePlusFog ? "—" : String(format: "%.2f", row.logE))
                  .font(.callout.monospacedDigit())
                  .foregroundColor(row.isBasePlusFog ? .secondary : .primary)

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
                .controlSize(.small)
                .font(.callout.monospacedDigit())
                .multilineTextAlignment(.trailing)
                .frame(width: 66)
                .focused($focusedStep, equals: row.id)
                .onSubmit {
                  let next = row.id + 1
                  focusedStep = next < dataset.wedgeMode.stepCount ? next : nil
                }

                Text(row.netDensity != nil ? String(format: "%.2f", row.netDensity!) : "—")
                  .font(.callout.monospacedDigit())
                  .foregroundColor(row.isBasePlusFog ? .secondary : .primary)

                Text(row.benchmarkNote)
                  .font(.caption)
                  .foregroundColor(.secondary)
                  .lineLimit(1)
              }

              if index < analyzedRows.count - 1 {
                Divider()
                  .gridCellUnsizedAxes([.horizontal, .vertical])
              }
            }
          }
          .padding(12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .fill(Color(NSColor.controlBackgroundColor))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .stroke(Color(NSColor.separatorColor), lineWidth: 0.75)
          )
        }
        .padding(14)
      }
      .background(Color(NSColor.windowBackgroundColor).opacity(0.45))

      Divider()

      HStack(spacing: 8) {
        Text("\(dataset.wedgeMode.stepCount)-step wedge")
          .font(.caption)
          .foregroundColor(.secondary)

        Spacer()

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
}
