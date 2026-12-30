// -----------------------------------------------------------------------------
// DiagnosticsBarView.swift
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
//   27/12/2026  Paul Willmott - DiagnosticsBarView.swift created with adaptive
//                               task diagnostics & 2-space indentation
//   28/12/2026  Paul Willmott - Removed .developNegative branching (moved to
//                               standalone FilmWorkflowView)
//   30/12/2026  Paul Willmott - Unified Development Time solver showing Kodak
//                               C.I. & Ilford Ḡ solved times side by side and
//                               always including the active dataset in fits
//   30/12/2026  Paul Willmott - Added automatic ballpark Strip Sanity Check
//                               advisories (Base+Fog, monotonicity, range, EI)
// -----------------------------------------------------------------------------

import SwiftUI

struct CalibrationSolutionBanner: View {
  let project: DensityProject
  let dataset: DensityDataset
  let analysis: CurveAnalysisResult
  let overlayCurves: [PinnedCurveTest]

  private var allSelectedCurves: [PinnedCurveTest] {
    var list: [PinnedCurveTest] = []
    if let ci = analysis.contrastIndexData?.contrastIndex,
       let mins = DevTimeFormatter.parseMinutes(from: dataset.metadata.devTime),
       mins > 0 {
      list.append(PinnedCurveTest(
        id: dataset.id,
        label: dataset.displayTitle,
        devTimeMinutes: mins,
        temperatureC: dataset.metadata.temperatureC,
        testedEI: dataset.metadata.testedEI,
        contrastIndex: ci,
        ilfordGBar: analysis.ilfordGBar,
        isoLogEm: analysis.isoPointData?.relativeLogEm,
        isoDeltaD: analysis.isoPointData?.deltaD,
        points: []
      ))
    }
    list.append(contentsOf: overlayCurves)
    return list
  }

  private func confidenceColor(for percent: Int) -> Color {
    if percent >= 95 { return .green }
    if percent >= 75 { return .teal }
    return .orange
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Calibration Solution")
        .font(.headline)

      switch project.calibrationTask {
      case .developmentTime:
        let ciEval = DensityAnalyzerEngine.evaluateTimeForTargetCI(
          curves: allSelectedCurves,
          targetCI: project.enlargerTarget.targetCI
        )
        let gEval = DensityAnalyzerEngine.evaluateTimeForTargetIlfordGBar(
          curves: allSelectedCurves,
          targetGBar: project.enlargerTarget.targetGBar
        )

        if case .solved(let ciRec) = ciEval, case .solved(let gRec) = gEval {
          VStack(alignment: .leading, spacing: 10) {
            solutionRow(
              targetTitle: String(format: "Kodak C.I. Target (%.2f %@)", project.enlargerTarget.targetCI, project.enlargerTarget.shortName),
              result: ciRec
            )
            Divider()
            solutionRow(
              targetTitle: String(format: "Ilford Ḡ Target (%.2f %@)", project.enlargerTarget.targetGBar, project.enlargerTarget.shortName),
              result: gRec
            )
          }
        } else if case .solved(let ciRec) = ciEval {
          solutionRow(
            targetTitle: String(format: "Kodak C.I. Target (%.2f %@)", project.enlargerTarget.targetCI, project.enlargerTarget.shortName),
            result: ciRec
          )
        } else if case .solved(let gRec) = gEval {
          solutionRow(
            targetTitle: String(format: "Ilford Ḡ Target (%.2f %@)", project.enlargerTarget.targetGBar, project.enlargerTarget.shortName),
            result: gRec
          )
        } else if case .invalidData(let reason) = ciEval {
          HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
              .foregroundColor(.orange)
              .padding(.top, 2)
            Text(reason)
              .font(.callout)
              .foregroundColor(.orange)
              .fixedSize(horizontal: false, vertical: true)
          }
        } else if case .invalidData(let reason) = gEval {
          HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
              .foregroundColor(.orange)
              .padding(.top, 2)
            Text(reason)
              .font(.callout)
              .foregroundColor(.orange)
              .fixedSize(horizontal: false, vertical: true)
          }
        } else {
          HStack(spacing: 8) {
            Image(systemName: "chart.line.uptrend.xyaxis")
              .foregroundColor(.secondary)
            Text("Enter density readings for 2+ test strips (and check comparison strips in the sidebar) to solve Kodak C.I. and Ilford Ḡ development times.")
              .font(.callout)
              .foregroundColor(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

      case .temperatureConstantK:
        if let kRes = DensityAnalyzerEngine.fitTemperatureConstantK(curves: allSelectedCurves) {
          HStack(spacing: 10) {
            Image(systemName: "thermometer.medium")
              .font(.title3)
              .foregroundColor(.green)
            VStack(alignment: .leading, spacing: 2) {
              Text(kRes.headline)
                .font(.title3.bold().monospacedDigit())
                .foregroundColor(.primary)
              Text(kRes.detail)
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer()
          }
        } else {
          HStack(spacing: 8) {
            Image(systemName: "thermometer.medium")
              .foregroundColor(.secondary)
            Text("Check 2 or more datasets developed at different temperatures (18°C–24°C) to solve Arrhenius k.")
              .font(.callout)
              .foregroundColor(.secondary)
          }
        }

      case .isoFilmSpeed:
        if let isoRes = DensityAnalyzerEngine.solveISOSpeed(
          curves: allSelectedCurves,
          meteredReferenceEI: dataset.metadata.testedEI
        ) {
          HStack(spacing: 10) {
            Image(systemName: isoRes.isAnnexAInterpolated ? "checkmark.seal.fill" : "camera.metering.spot")
              .font(.title3)
              .foregroundColor(isoRes.isAnnexAInterpolated ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
              Text(isoRes.headline)
                .font(.title3.bold().monospacedDigit())
                .foregroundColor(.primary)
              Text(isoRes.detail)
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer()
          }
        } else {
          HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
              .foregroundColor(.secondary)
            Text("Enter Base + Fog and step densities reaching B+F + 0.90 to compute ISO 6:1993 speed.")
              .font(.callout)
              .foregroundColor(.secondary)
          }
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
        .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
    )
  }

  private func solutionRow(targetTitle: String, result: ContrastTimeFitResult) -> some View {
    let formatted = DevTimeFormatter.formatMMSS(minutes: result.recommendedMinutes, roundToFiveSeconds: true)
    let badgeColor = confidenceColor(for: result.confidencePercent)
    let iconName = result.isTargetConverged
      ? "checkmark.seal.fill"
      : (result.isExtrapolated ? "exclamationmark.triangle.fill" : "timer")

    return HStack(spacing: 10) {
      Image(systemName: iconName)
        .font(.title3)
        .foregroundColor(badgeColor)

      VStack(alignment: .leading, spacing: 2) {
        Text(targetTitle)
          .font(.caption)
          .foregroundColor(.secondary)

        HStack(alignment: .center, spacing: 8) {
          Text(formatted)
            .font(.title2.bold().monospacedDigit())
            .foregroundColor(.primary)

          Text("\(result.confidencePercent)% Confidence")
            .font(.caption.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(badgeColor.opacity(0.15))
            .foregroundColor(badgeColor)
            .cornerRadius(5)
        }

        Text(result.confidenceSummary)
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Spacer()
    }
  }
}

struct SensitometricReadoutsCard: View {
  let analysis: CurveAnalysisResult
  var dataset: DensityDataset? = nil
  var rows: [ZoneDensityRow] = []

  private var fullPaperGrade: String {
    guard analysis.densityRange != nil else { return "—" }
    let verdict = analysis.paperGradeVerdict
    if let arrowRange = verdict.range(of: "→ ") {
      return String(verdict[arrowRange.upperBound...])
    }
    return verdict
  }

  private var sanityWarnings: [String] {
    var warnings: [String] = []
    let stockLower = (dataset?.metadata.filmStock ?? "").lowercased()
    let isPolyester = stockLower.contains("ortho")
      || stockLower.contains("retro")
      || stockLower.contains("superpan")
      || stockLower.contains("hr-50")
      || stockLower.contains("cms")

    if let fog = rows.first(where: { $0.isBasePlusFog })?.rawDensity {
      let maxNormalFog = isPolyester ? 0.14 : 0.24
      if fog > maxNormalFog {
        warnings.append(
          String(
            format: "Base + Fog (%.2f D) is higher than typical %@ film (0.06–%.2f D) — check densitometer zero, exhausted fixer, or age/heat fog.",
            fog,
            isPolyester ? "polyester" : "acetate",
            maxNormalFog
          )
        )
      } else if fog < 0.03 {
        warnings.append(
          String(format: "Base + Fog (%.2f D) is unusually low — verify densitometer zero calibration on clear air.", fog)
        )
      }
    }

    let measuredSteps = rows.filter { !$0.isBasePlusFog && $0.rawDensity != nil }
    if measuredSteps.count >= 2 {
      for i in 1..<measuredSteps.count {
        let prev = measuredSteps[i - 1]
        let curr = measuredSteps[i]
        if let dPrev = prev.rawDensity, let dCurr = curr.rawDensity, dCurr < dPrev - 0.03 {
          warnings.append(
            String(
              format: "%@ (%.2f D) drops below %@ (%.2f D) — check for a reading typo or swapped step.",
              curr.stepLabel, dCurr, prev.stepLabel, dPrev
            )
          )
          break
        }
      }
    }

    if measuredSteps.count >= 5, let range = analysis.densityRange, range < 0.40 {
      warnings.append(
        String(format: "Very low density range (ΔD = %.2f) — check shutter/aperture progression or developer activity.", range)
      )
    }

    if let recEI = analysis.recommendedEI, let ds = dataset {
      let boxISO = FilmStockPreset.catalog.first(where: { $0.name == ds.metadata.filmStock })?.boxISO ?? ds.metadata.testedEI
      if boxISO > 0 && Double(recEI) < Double(boxISO) * 0.35 {
        warnings.append(
          "Effective EI (\(recEI)) is >1.5 stops below box ISO (\(boxISO)) — verify Zone I reading or developer strength."
        )
      }
    }

    return warnings
  }

  var body: some View {
    let advisories = sanityWarnings

    VStack(alignment: .leading, spacing: 10) {
      Text("Sensitometric Readouts (Active Strip)")
        .font(.headline)

      Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
        GridRow {
          metricCell(
            title: "Effective EI",
            value: analysis.recommendedEI != nil ? "EI \(analysis.recommendedEI!)" : "—"
          )
          metricCell(
            title: "Kodak C.I.",
            value: analysis.contrastIndexData != nil ? String(format: "%.2f", analysis.contrastIndexData!.contrastIndex) : "—"
          )
          metricCell(
            title: "Ilford Ḡ",
            value: analysis.ilfordGBar != nil ? String(format: "%.2f", analysis.ilfordGBar!) : "—"
          )
          metricCell(
            title: "Gamma (γ)",
            value: analysis.gammaData != nil ? String(format: "%.2f", analysis.gammaData!.gamma) : "—"
          )
        }

        GridRow {
          metricCell(
            title: "Zone I Net D",
            value: analysis.zoneINet != nil ? String(format: "%.2f", analysis.zoneINet!) : "—"
          )
          metricCell(
            title: "Zone VIII Net D",
            value: analysis.zoneVIIINet != nil ? String(format: "%.2f", analysis.zoneVIIINet!) : "—"
          )
          metricCell(
            title: "Range (ΔD)",
            value: analysis.densityRange != nil ? String(format: "%.2f", analysis.densityRange!) : "—"
          )
          metricCell(
            title: "Net D-max",
            value: analysis.dMaxNet != nil ? String(format: "%.2f", analysis.dMaxNet!) : "—"
          )
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Divider()

      HStack(spacing: 6) {
        Text("Paper Grade:")
          .font(.caption)
          .foregroundColor(.secondary)
        Text(fullPaperGrade)
          .font(.callout.weight(.semibold))
          .foregroundColor(.primary)
          .lineLimit(1)
        Spacer(minLength: 0)
      }

      if !advisories.isEmpty {
        Divider()

        VStack(alignment: .leading, spacing: 4) {
          ForEach(advisories, id: \.self) { msg in
            HStack(alignment: .top, spacing: 6) {
              Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundColor(.orange)
                .padding(.top, 2)
              Text(msg)
                .font(.caption)
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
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
        .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
    )
  }

  private func metricCell(title: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .font(.caption)
        .foregroundColor(.secondary)
      Text(value)
        .font(.title3.weight(.semibold).monospacedDigit())
        .foregroundColor(.primary)
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

