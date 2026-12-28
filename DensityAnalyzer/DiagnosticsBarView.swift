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
//   27/12/2026  Paul Willmott - Aligned CurveAnalysisResult property names
//                               (zoneINet, developmentVerdict & paperGradeVerdict)
//   28/12/2026  Paul Willmott - Removed .developNegative case from banner switch
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct DiagnosticsBarView: View {
  let project: DensityProject
  let dataset: DensityDataset
  let analysisResult: CurveAnalysisResult
  let overlayCurves: [PinnedCurveTest]

  private var allSelectedCurves: [PinnedCurveTest] {
    var list: [PinnedCurveTest] = []
    if dataset.isOverlayed, let ci = analysisResult.contrastIndexData?.contrastIndex,
       let mins = DevTimeFormatter.parseMinutes(from: dataset.metadata.devTime), mins > 0 {
      list.append(PinnedCurveTest(
        id: dataset.id,
        label: dataset.displayTitle,
        devTimeMinutes: mins,
        temperatureC: dataset.metadata.temperatureC,
        testedEI: dataset.metadata.testedEI,
        contrastIndex: ci,
        ilfordGBar: analysisResult.ilfordGBar,
        isoLogEm: analysisResult.isoPointData?.relativeLogEm,
        isoDeltaD: analysisResult.isoPointData?.deltaD,
        points: []
      ))
    }
    list.append(contentsOf: overlayCurves)
    return list
  }

  private var shortPaperGradeText: String {
    guard analysisResult.densityRange != nil else { return "—" }
    let verdict = analysisResult.paperGradeVerdict
    if let arrowRange = verdict.range(of: "→ ") {
      return String(verdict[arrowRange.upperBound...])
    }
    return verdict
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 14) {
        if project.calibrationTask == .isoFilmSpeed {
          let isoResult = DensityAnalyzerEngine.solveISOSpeed(
            curves: allSelectedCurves,
            meteredReferenceEI: dataset.metadata.testedEI
          )
          metricChip(title: "ISO 6:1993 Speed", value: isoResult?.formattedISO ?? "—")
          metricChip(
            title: "log₁₀ Hm",
            value: isoResult != nil ? String(format: "%.2f", isoResult!.log10Hm) : "—"
          )
        } else {
          metricChip(
            title: "Effective EI",
            value: analysisResult.recommendedEI != nil ? "EI \(analysisResult.recommendedEI!)" : "—"
          )
          metricChip(
            title: "Zone I Net D",
            value: analysisResult.zoneINet != nil ? String(format: "%.2f", analysisResult.zoneINet!) : "—"
          )
        }

        if project.calibrationTask == .ilfordAverageGradient {
          metricChip(
            title: "Ilford Ḡ",
            value: analysisResult.ilfordGBar != nil ? String(format: "%.2f", analysisResult.ilfordGBar!) : "—"
          )
          metricChip(
            title: "Kodak C.I.",
            value: analysisResult.contrastIndexData != nil ? String(format: "%.2f", analysisResult.contrastIndexData!.contrastIndex) : "—"
          )
        } else {
          metricChip(
            title: "Kodak C.I.",
            value: analysisResult.contrastIndexData != nil ? String(format: "%.2f", analysisResult.contrastIndexData!.contrastIndex) : "—"
          )
          metricChip(
            title: "Ilford Ḡ",
            value: analysisResult.ilfordGBar != nil ? String(format: "%.2f", analysisResult.ilfordGBar!) : "—"
          )
        }

        metricChip(title: "Paper Grade", value: shortPaperGradeText)
      }

      Divider()

      taskSpecificDiagnosticBanner
    }
    .padding(10)
    .background(Color(NSColor.controlBackgroundColor))
  }

  @ViewBuilder
  private var taskSpecificDiagnosticBanner: some View {
    switch project.calibrationTask {
    case .kodakContrastIndex:
      let targetCI = project.enlargerTarget.targetCI
      let ciFit = DensityAnalyzerEngine.fitTimeForTargetCI(curves: allSelectedCurves, targetCI: targetCI)
      let headline = ciFit?.formattedRecommendation
        ?? "Check 2+ test strips with different dev times to compute \(project.enlargerTarget.shortName) time (C.I. \(String(format: "%.2f", targetCI)))."
      let detail = ciFit?.detailText
        ?? "Active strip: \(analysisResult.developmentVerdict)"

      diagnosticBanner(
        icon: ciFit != nil ? "checkmark.seal.fill" : "info.circle",
        color: ciFit != nil ? .teal : .secondary,
        headline: headline,
        detail: detail
      )

    case .ilfordAverageGradient:
      let targetG = project.ilfordGBarTarget.targetGBar
      let gFit = DensityAnalyzerEngine.fitTimeForTargetIlfordGBar(curves: allSelectedCurves, targetGBar: targetG)
      let headline = gFit?.formattedRecommendation
        ?? "Check 2+ test strips with different dev times to compute \(project.ilfordGBarTarget.shortName) time (Ilford Ḡ \(String(format: "%.2f", targetG)))."
      let detail = gFit?.detailText
        ?? "Active strip: \(analysisResult.developmentVerdict)"

      diagnosticBanner(
        icon: gFit != nil ? "checkmark.seal.fill" : "info.circle",
        color: gFit != nil ? .teal : .secondary,
        headline: headline,
        detail: detail
      )

    case .temperatureConstantK:
      let kFit = DensityAnalyzerEngine.fitTemperatureConstantK(curves: allSelectedCurves)
      let headline = kFit?.headline
        ?? "Check 2+ matched-contrast strips developed at different temperatures to solve Arrhenius k."
      let detail = kFit?.detail
        ?? "Uses Time_new = Time_old × exp(-k · (T_new - T_old)). Typical k = 0.081–0.094 °C⁻¹."

      diagnosticBanner(
        icon: kFit != nil ? "thermometer.sun.fill" : "info.circle",
        color: kFit != nil ? .orange : .secondary,
        headline: headline,
        detail: detail
      )

    case .isoFilmSpeed:
      let isoResult = DensityAnalyzerEngine.solveISOSpeed(
        curves: allSelectedCurves,
        meteredReferenceEI: dataset.metadata.testedEI
      )
      let headline = isoResult?.headline
        ?? "Enter densities spanning Base+Fog + 0.10 (point m) through +1.30 log E (point n) for ISO 6:1993 speed."
      let detail = isoResult?.detail
        ?? "Check multiple dev times to interpolate ΔD = 0.80 across 1.30 log E (ISO 6:1993 Annex A)."

      diagnosticBanner(
        icon: isoResult != nil ? "gauge.with.dots.needle.67percent" : "info.circle",
        color: isoResult != nil ? .accentColor : .secondary,
        headline: headline,
        detail: detail
      )
    }
  }

  private func diagnosticBanner(icon: String, color: Color, headline: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: icon)
        .foregroundColor(color)
        .font(.subheadline)
        .padding(.top, 1)

      VStack(alignment: .leading, spacing: 2) {
        Text(headline)
          .font(.caption.weight(.semibold))
          .foregroundColor(.primary)
        Text(detail)
          .font(.caption2)
          .foregroundColor(.secondary)
          .lineLimit(2)
      }
      Spacer(minLength: 0)
    }
  }

  private func metricChip(title: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(title)
        .font(.caption2)
        .foregroundColor(.secondary)
      Text(value)
        .font(.callout.bold().monospacedDigit())
    }
  }
}
