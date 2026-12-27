// -----------------------------------------------------------------------------
// AboutView.swift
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
//     26/12/2026  Paul Willmott - AboutView.swift created
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit

struct AboutView: View {
    private var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "Film Density & EI Analyzer"
    }
    
    private var versionString: String {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(shortVersion) (\(buildNumber))"
    }
    
    private var copyrightText: String {
        if let infoCopyright = Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String,
           !infoCopyright.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return infoCopyright
        }
        return "Copyright © 2026 Paul Willmott. All rights reserved."
    }
  var body: some View {
      HStack(alignment: .top, spacing: 26) {
          Image(nsImage: NSApp.applicationIconImage)
              .resizable()
              .interpolation(.high)
              .aspectRatio(contentMode: .fit)
              .frame(width: 112, height: 112)
              .padding(.top, 4)
          
          VStack(alignment: .leading, spacing: 0) {
              Text(appName)
                  .font(.system(size: 28, weight: .regular))
                  .foregroundColor(.primary)
              
              Text(versionString)
                  .font(.system(size: 13))
                  .foregroundColor(.secondary)
                  .padding(.top, 2)
              
              Text(copyrightText)
                  .font(.system(size: 10.5))
                  .foregroundColor(.secondary)
                  .fixedSize(horizontal: false, vertical: true)
                  .padding(.top, 18)
              
              Spacer(minLength: 20)
              
              HStack(spacing: 12) {
                  Spacer(minLength: 0)
                  
                  Button("Acknowledgments") {
                      openBundlePDF(named: "Ack")
                  }
                  .controlSize(.large)
                  
                  Button("License Agreement") {
                      openBundlePDF(named: "License")
                  }
                  .controlSize(.large)
              }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.horizontal, 28)
      .padding(.top, 28)
      .padding(.bottom, 22)
      .frame(width: 540, height: 220)
      .background(Color(NSColor.windowBackgroundColor))
  }
  private func openBundlePDF(named resourceName: String) {
      guard let url = Bundle.main.url(forResource: resourceName, withExtension: "pdf") else {
          let alert = NSAlert()
          alert.messageText = "\(resourceName).pdf Not Found"
          alert.informativeText = "Make sure \(resourceName).pdf is added to the application bundle's Resources."
          alert.alertStyle = .warning
          alert.runModal()
          return
      }
      
      if let previewURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Preview") {
          let config = NSWorkspace.OpenConfiguration()
          NSWorkspace.shared.open([url], withApplicationAt: previewURL, configuration: config)
      } else {
          NSWorkspace.shared.open(url)
      }
  }
}
