// -----------------------------------------------------------------------------
// RollCSVManager.swift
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
//   24/12/2026  Paul Willmott - RollCSVManager.swift created
//   27/12/2026  Paul Willmott - Added ISO 6 point m/n CSV export fields &
//                               converted to 2-space indentation
//   30/12/2026  Paul Willmott - Added UTType.filmStrip (.filmstrip), stub
//                               .filmstrip export for CreateStepWedgeView,
//                               URL-based import & writeCSV(to:) for editor
//   30/12/2026  Paul Willmott - Renamed RollCSVManager & ImportedRollRecord to
//                               FilmStripCSVManager & ImportedFilmStripRecord
// -----------------------------------------------------------------------------

import Foundation
import AppKit
import UniformTypeIdentifiers

extension UTType {
  static let filmStrip = UTType(exportedAs: "com.densityanalyzer.filmstrip", conformingTo: .commaSeparatedText)
}

struct ImportedFilmStripRecord {
  let mode: WedgeStepMode
  let rollNumber: String
  let testDate: Date
  let filmStock: String
  let filmBatchNumber: String
  let filmExpiryDate: String
  let testedEI: Int
  let developer: String
  let devTime: String
  let temperatureC: Double
  let agitation: AgitationProtocol
  let basePlusFog: String
  let rawInputs: [Int: String]
}

enum FilmStripCSVManager {
  @MainActor
  static func exportCSV(
    mode: WedgeStepMode,
    metadata: FilmStripMetadata,
    basePlusFog: String,
    rows: [ZoneDensityRow],
    analysis: CurveAnalysisResult
  ) {
    let panel = NSSavePanel()
    let stripType = UTType(filenameExtension: "filmstrip") ?? .filmStrip
    panel.allowedContentTypes = [stripType]
    panel.allowsOtherFileTypes = false

    let cleanedNo = metadata.rollNumber
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let safeNo = cleanedNo.isEmpty ? "Strip" : "No\(cleanedNo)"

    let cleanedStock = metadata.filmStock
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let safeStock = cleanedStock.isEmpty ? "Film Strip" : cleanedStock

    panel.nameFieldStringValue = "\(safeNo) - \(safeStock).filmstrip"
    panel.title = "Export Film Strip"

    guard panel.runModal() == .OK, var url = panel.url else { return }
    if url.pathExtension.lowercased() != "filmstrip" {
      url = url.deletingPathExtension().appendingPathExtension("filmstrip")
    }

    try? writeCSV(
      to: url,
      mode: mode,
      metadata: metadata,
      basePlusFog: basePlusFog,
      rows: rows,
      analysis: analysis
    )
  }

  static func writeCSV(
    to url: URL,
    mode: WedgeStepMode,
    metadata: FilmStripMetadata,
    basePlusFog: String,
    rows: [ZoneDensityRow],
    analysis: CurveAnalysisResult
  ) throws {
    var lines: [String] = []
    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withFullDate]

    lines.append("KEY,VALUE")
    lines.append("WedgeMode,\(escapeCSV(mode.rawValue))")
    lines.append("RollNumber,\(escapeCSV(metadata.rollNumber))")
    lines.append("TestDate,\(isoFormatter.string(from: metadata.testDate))")
    lines.append("FilmStock,\(escapeCSV(metadata.filmStock))")
    lines.append("FilmBatchNumber,\(escapeCSV(metadata.filmBatchNumber))")
    lines.append("FilmExpiryDate,\(escapeCSV(metadata.filmExpiryDate))")
    lines.append("TestedEI,\(metadata.testedEI)")
    lines.append("Developer,\(escapeCSV(metadata.developer))")
    lines.append("DevTime,\(escapeCSV(metadata.devTime))")
    lines.append("TemperatureC,\(String(format: "%.1f", metadata.temperatureC))")
    lines.append("Agitation,\(escapeCSV(metadata.agitation.rawValue))")
    lines.append("BasePlusFog,\(escapeCSV(basePlusFog))")
    if let ci = analysis.contrastIndexData?.contrastIndex {
      lines.append("KodakCI,\(String(format: "%.2f", ci))")
    }
    if let gBar = analysis.ilfordGBar {
      lines.append("IlfordGBar,\(String(format: "%.2f", gBar))")
    }
    if let isoPt = analysis.isoPointData {
      lines.append("ISORelLogHm,\(String(format: "%.2f", isoPt.relativeLogEm))")
      lines.append("ISODeltaD130,\(String(format: "%.2f", isoPt.deltaD))")
    }
    if let ei = analysis.recommendedEI {
      lines.append("RecommendedEI,\(ei)")
    }

    lines.append("")
    lines.append("STEP_INDEX,STEP_ZONE,LOG_E,RAW_DENSITY,NET_DENSITY")

    for row in rows where !row.isBasePlusFog {
      let rawStr = row.rawDensity != nil ? String(format: "%.2f", row.rawDensity!) : ""
      let netStr = row.netDensity != nil ? String(format: "%.2f", row.netDensity!) : ""
      lines.append("\(row.id),\(escapeCSV(row.stepLabel)),\(String(format: "%.2f", row.logE)),\(rawStr),\(netStr)")
    }

    let csvString = lines.joined(separator: "\n")
    try csvString.write(to: url, atomically: true, encoding: .utf8)
  }

  @MainActor
  @discardableResult
  static func exportStubFilmStrip(
    mode: WedgeStepMode,
    rollNumber: String,
    filmStock: String,
    filmBatchNumber: String,
    filmExpiryDate: String,
    testedEI: Int
  ) -> Bool {
    let panel = NSSavePanel()
    let stripType = UTType(filenameExtension: "filmstrip") ?? .filmStrip
    panel.allowedContentTypes = [stripType]
    panel.allowsOtherFileTypes = false

    let cleanedNo = rollNumber
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let safeNo = cleanedNo.isEmpty ? "Strip 01" : cleanedNo

    let cleanedStock = filmStock
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let safeStock = cleanedStock.isEmpty ? "Film Strip" : cleanedStock

    panel.nameFieldStringValue = "\(safeNo) - \(safeStock).filmstrip"
    panel.title = "Save Stub .filmstrip File"

    guard panel.runModal() == .OK, var url = panel.url else { return false }
    if url.pathExtension.lowercased() != "filmstrip" {
      url = url.deletingPathExtension().appendingPathExtension("filmstrip")
    }

    let remembered = UserDefaultsTemplate.load()
    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withFullDate]
    let today = Calendar.current.startOfDay(for: Date.now)

    let stubAnalysis = DensityAnalyzerEngine.analyze(
      mode: mode,
      basePlusFogText: "",
      rawInputs: [:],
      testedEI: testedEI
    )

    var lines: [String] = []
    lines.append("KEY,VALUE")
    lines.append("WedgeMode,\(escapeCSV(mode.rawValue))")
    lines.append("RollNumber,\(escapeCSV(rollNumber))")
    lines.append("TestDate,\(isoFormatter.string(from: today))")
    lines.append("FilmStock,\(escapeCSV(filmStock))")
    lines.append("FilmBatchNumber,\(escapeCSV(filmBatchNumber))")
    lines.append("FilmExpiryDate,\(escapeCSV(filmExpiryDate))")
    lines.append("TestedEI,\(testedEI)")
    lines.append("Developer,\(escapeCSV(remembered.developer))")
    lines.append("DevTime,\(escapeCSV(remembered.devTime))")
    lines.append("TemperatureC,\(String(format: "%.1f", remembered.temperatureC))")
    lines.append("Agitation,\(escapeCSV(remembered.agitation.rawValue))")
    lines.append("BasePlusFog,")
    lines.append("")
    lines.append("STEP_INDEX,STEP_ZONE,LOG_E,RAW_DENSITY,NET_DENSITY")

    for row in stubAnalysis.rows where !row.isBasePlusFog {
      lines.append("\(row.id),\(escapeCSV(row.stepLabel)),\(String(format: "%.2f", row.logE)),,")
    }

    let csvString = lines.joined(separator: "\n")
    do {
      try csvString.write(to: url, atomically: true, encoding: .utf8)
      return true
    } catch {
      let alert = NSAlert()
      alert.messageText = "Could Not Save .filmstrip File"
      alert.informativeText = error.localizedDescription
      alert.alertStyle = .critical
      alert.runModal()
      return false
    }
  }

  @MainActor
  static func importCSV() -> ImportedFilmStripRecord? {
    let panel = NSOpenPanel()
    let stripType = UTType(filenameExtension: "filmstrip") ?? .filmStrip
    panel.allowedContentTypes = [stripType, .commaSeparatedText, .plainText]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.title = "Import Film Strip (.filmstrip / .csv)"

    guard panel.runModal() == .OK, let url = panel.url else {
      return nil
    }
    return importCSV(from: url)
  }

  static func importCSV(from url: URL) -> ImportedFilmStripRecord? {
    let didStartAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if didStartAccessing { url.stopAccessingSecurityScopedResource() }
    }

    guard let content = try? String(contentsOf: url, encoding: .utf8) else {
      return nil
    }

    var metaDict: [String: String] = [:]
    var rawInputs: [Int: String] = [:]
    var inTableSection = false

    let lines = content.components(separatedBy: .newlines)
    for line in lines {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.isEmpty || trimmed == "KEY,VALUE" { continue }

      if trimmed.hasPrefix("STEP_INDEX,") {
        inTableSection = true
        continue
      }

      let cols = parseCSVLine(trimmed)
      if inTableSection {
        if cols.count >= 4, let idx = Int(cols[0]), idx >= 0 {
          let rawVal = cols[3].trimmingCharacters(in: .whitespaces)
          if !rawVal.isEmpty {
            rawInputs[idx] = rawVal
          }
        }
      } else if cols.count >= 2 {
        metaDict[cols[0]] = cols[1]
      }
    }

    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withFullDate]

    let mode = WedgeStepMode(rawValue: metaDict["WedgeMode"] ?? "")
      ?? (rawInputs.keys.max() ?? 0 > 10 ? .twentyOneStep : .elevenStep)
    let parsedDate = isoFormatter.date(from: metaDict["TestDate"] ?? "") ?? Date.now
    let parsedAgitation = AgitationProtocol(rawValue: metaDict["Agitation"] ?? "") ?? .ilfordStandard

    return ImportedFilmStripRecord(
      mode: mode,
      rollNumber: metaDict["RollNumber"] ?? "01",
      testDate: parsedDate,
      filmStock: metaDict["FilmStock"] ?? "Ilford FP4 Plus 125",
      filmBatchNumber: metaDict["FilmBatchNumber"] ?? "",
      filmExpiryDate: metaDict["FilmExpiryDate"] ?? "",
      testedEI: Int(metaDict["TestedEI"] ?? "") ?? 125,
      developer: metaDict["Developer"] ?? "Ilford ID-11 (1+1)",
      devTime: metaDict["DevTime"] ?? "11:00",
      temperatureC: Double(metaDict["TemperatureC"] ?? "") ?? 20.0,
      agitation: parsedAgitation,
      basePlusFog: metaDict["BasePlusFog"] ?? "0.11",
      rawInputs: rawInputs
    )
  }

  private static func escapeCSV(_ value: String) -> String {
    if value.contains(",") || value.contains("\"") || value.contains("\n") {
      let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
      return "\"\(escaped)\""
    }
    return value
  }

  private static func parseCSVLine(_ line: String) -> [String] {
    var result: [String] = []
    var current = ""
    var insideQuotes = false
    var chars = line.makeIterator()

    while let ch = chars.next() {
      if ch == "\"" {
        insideQuotes.toggle()
      } else if ch == "," && !insideQuotes {
        result.append(current)
        current = ""
      } else {
        current.append(ch)
      }
    }
    result.append(current)
    return result
  }
}

