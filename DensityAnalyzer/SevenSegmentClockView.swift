// -----------------------------------------------------------------------------
// SevenSegmentClockView.swift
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
//   27/12/2026  Paul Willmott - SevenSegmentClockView.swift created with beveled
//                               vector 7-segment digits for darkroom countdown
// -----------------------------------------------------------------------------

import SwiftUI

struct SevenSegmentClockView: View {
  let remainingSeconds: Int
  let activeColor: Color
  var digitHeight: CGFloat = 84

  private var digits: (m1: Int, m2: Int, s1: Int, s2: Int) {
    let clamped = max(0, remainingSeconds)
    let mins = min(99, clamped / 60)
    let secs = clamped % 60
    return (mins / 10, mins % 10, secs / 10, secs % 10)
  }

  var body: some View {
    let d = digits
    let digitWidth = digitHeight * 0.56
    let spacing = digitHeight * 0.14

    HStack(spacing: spacing) {
      SevenSegmentDigitView(value: d.m1, activeColor: activeColor)
        .frame(width: digitWidth, height: digitHeight)
      SevenSegmentDigitView(value: d.m2, activeColor: activeColor)
        .frame(width: digitWidth, height: digitHeight)

      SevenSegmentColonView(activeColor: activeColor)
        .frame(width: digitHeight * 0.18, height: digitHeight)

      SevenSegmentDigitView(value: d.s1, activeColor: activeColor)
        .frame(width: digitWidth, height: digitHeight)
      SevenSegmentDigitView(value: d.s2, activeColor: activeColor)
        .frame(width: digitWidth, height: digitHeight)
    }
    .padding(.horizontal, 22)
    .padding(.vertical, 16)
    .background(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .fill(Color(NSColor.controlBackgroundColor))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(activeColor.opacity(0.45), lineWidth: 1.5)
    )
  }
}

private struct SevenSegmentColonView: View {
  let activeColor: Color

  var body: some View {
    GeometryReader { geo in
      let dotSize = max(5, geo.size.width * 0.58)
      VStack(spacing: geo.size.height * 0.24) {
        Circle()
          .fill(activeColor)
          .frame(width: dotSize, height: dotSize)
        Circle()
          .fill(activeColor)
          .frame(width: dotSize, height: dotSize)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

private struct SevenSegmentDigitView: View {
  let value: Int
  let activeColor: Color

  // Bitmask for segments a (top), b (top-right), c (bottom-right),
  // d (bottom), e (bottom-left), f (top-left), g (middle)
  private static let segmentMasks: [Int] = [
    0b1111110, // 0
    0b0110000, // 1
    0b1101101, // 2
    0b1111001, // 3
    0b0110011, // 4
    0b1011011, // 5
    0b1011111, // 6
    0b1110000, // 7
    0b1111111, // 8
    0b1111011  // 9
  ]

  private var mask: Int {
    guard (0...9).contains(value) else { return 0 }
    return Self.segmentMasks[value]
  }

  private func isLit(_ bit: Int) -> Bool {
    (mask & (1 << bit)) != 0
  }

  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let h = geo.size.height
      let t = max(4, min(w, h) * 0.14)
      let halfH = h * 0.5
      let gap = max(1.2, t * 0.18)

      ZStack {
        // Segment a (top)
        horizontalSegment(x: t * 0.5 + gap, y: 0, length: w - t - gap * 2, thickness: t)
          .fill(isLit(6) ? activeColor : activeColor.opacity(0.08))

        // Segment b (top-right)
        verticalSegment(x: w - t, y: t * 0.5 + gap, length: halfH - t * 0.75 - gap * 1.5, thickness: t)
          .fill(isLit(5) ? activeColor : activeColor.opacity(0.08))

        // Segment c (bottom-right)
        verticalSegment(x: w - t, y: halfH + t * 0.25 + gap * 0.5, length: halfH - t * 0.75 - gap * 1.5, thickness: t)
          .fill(isLit(4) ? activeColor : activeColor.opacity(0.08))

        // Segment d (bottom)
        horizontalSegment(x: t * 0.5 + gap, y: h - t, length: w - t - gap * 2, thickness: t)
          .fill(isLit(3) ? activeColor : activeColor.opacity(0.08))

        // Segment e (bottom-left)
        verticalSegment(x: 0, y: halfH + t * 0.25 + gap * 0.5, length: halfH - t * 0.75 - gap * 1.5, thickness: t)
          .fill(isLit(2) ? activeColor : activeColor.opacity(0.08))

        // Segment f (top-left)
        verticalSegment(x: 0, y: t * 0.5 + gap, length: halfH - t * 0.75 - gap * 1.5, thickness: t)
          .fill(isLit(1) ? activeColor : activeColor.opacity(0.08))

        // Segment g (middle)
        horizontalSegment(x: t * 0.5 + gap, y: halfH - t * 0.5, length: w - t - gap * 2, thickness: t)
          .fill(isLit(0) ? activeColor : activeColor.opacity(0.08))
      }
    }
  }

  private func horizontalSegment(x: CGFloat, y: CGFloat, length: CGFloat, thickness: CGFloat) -> Path {
    let bevel = thickness * 0.5
    var path = Path()
    path.move(to: CGPoint(x: x, y: y + bevel))
    path.addLine(to: CGPoint(x: x + bevel, y: y))
    path.addLine(to: CGPoint(x: x + length - bevel, y: y))
    path.addLine(to: CGPoint(x: x + length, y: y + bevel))
    path.addLine(to: CGPoint(x: x + length - bevel, y: y + thickness))
    path.addLine(to: CGPoint(x: x + bevel, y: y + thickness))
    path.closeSubpath()
    return path
  }

  private func verticalSegment(x: CGFloat, y: CGFloat, length: CGFloat, thickness: CGFloat) -> Path {
    let bevel = thickness * 0.5
    var path = Path()
    path.move(to: CGPoint(x: x + bevel, y: y))
    path.addLine(to: CGPoint(x: x + thickness, y: y + bevel))
    path.addLine(to: CGPoint(x: x + thickness, y: y + length - bevel))
    path.addLine(to: CGPoint(x: x + bevel, y: y + length))
    path.addLine(to: CGPoint(x: x, y: y + length - bevel))
    path.addLine(to: CGPoint(x: x, y: y + bevel))
    path.closeSubpath()
    return path
  }
}
