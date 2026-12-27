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
//     24/12/2026  Paul Willmott - RollCSVManagaer.swift created
// -----------------------------------------------------------------------------

import Foundation
import AppKit
import UniformTypeIdentifiers

struct ImportedRollRecord {
    let mode: WedgeStepMode
    let rollNumber: String
    let testDate: Date
    let filmStock: String
    let testedEI: Int
    let developer: String
    let devTime: String
    let temperatureC: Double
    let agitation: AgitationProtocol
    let basePlusFog: String
    let rawInputs: [Int: String]
}

enum RollCSVManager {
    @MainActor
    static func exportCSV(
        mode: WedgeStepMode,
        metadata: RollMetadata,
        basePlusFog: String,
        rows: [ZoneDensityRow],
        analysis: CurveAnalysisResult
    ) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        let safeNo = metadata.rollNumber.isEmpty ? "Roll" : "No\(metadata.rollNumber)"
        let safeStock = metadata.filmStock.isEmpty ? "FilmTest" : metadata.filmStock.replacingOccurrences(of: " ", with: "-")
        panel.nameFieldStringValue = "\(safeNo)-\(safeStock).csv"
        panel.title = "Export Test Roll as CSV"
        
        guard panel.runModal() == .OK, let url = panel.url else { return }
        
        var lines: [String] = []
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withFullDate]
        
        lines.append("KEY,VALUE")
        lines.append("WedgeMode,\(escapeCSV(mode.rawValue))")
        lines.append("RollNumber,\(escapeCSV(metadata.rollNumber))")
        lines.append("TestDate,\(isoFormatter.string(from: metadata.testDate))")
        lines.append("FilmStock,\(escapeCSV(metadata.filmStock))")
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
      try? csvString.write(to: url, atomically: true, encoding: .utf8)
  }
  
  @MainActor
  static func importCSV() -> ImportedRollRecord? {
      let panel = NSOpenPanel()
      panel.allowedContentTypes = [.commaSeparatedText, .plainText]
      panel.allowsMultipleSelection = false
      panel.canChooseDirectories = false
      panel.title = "Import Test Roll CSV"
      
      guard panel.runModal() == .OK,
            let url = panel.url,
            let content = try? String(contentsOf: url, encoding: .utf8) else {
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
      
      return ImportedRollRecord(
          mode: mode,
          rollNumber: metaDict["RollNumber"] ?? "01",
          testDate: parsedDate,
          filmStock: metaDict["FilmStock"] ?? "Ilford FP4 Plus 125",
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
