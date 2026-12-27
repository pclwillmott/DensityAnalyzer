// -----------------------------------------------------------------------------
// Bundle+Metadata.swift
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
//   27/12/2026  Paul Willmott - Bundle+Metadata.swift created to read
//                               NSHumanReadableCopyright & app info from Bundle
// -----------------------------------------------------------------------------

import Foundation

extension Bundle {
  var appDisplayName: String {
    (object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .nilIfEmpty
      ?? (object(forInfoDictionaryKey: "CFBundleName") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .nilIfEmpty
      ?? "Film Density & EI Analyzer"
  }

  var formattedVersion: String {
    let shortVersion = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    let buildNumber = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    return "Version \(shortVersion) (\(buildNumber))"
  }

  var humanReadableCopyright: String {
    (object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  }
}

private extension String {
  var nilIfEmpty: String? {
    isEmpty ? nil : self
  }
}
