# Film Density & EI Analyzer

A native macOS darkroom sensitometry, step-wedge exposure calculator, and Zone System calibration suite built with SwiftUI and AppKit.

[![Platform: macOS 14+](https://shields.io)](https://apple.com)
[![Swift: 5.9+](https://shields.io)](https://swift.org)
[![License: MIT](https://shields.io)](LICENSE)

## Features

* **Multi-Dataset Calibration Projects (`.densityproj`)**
  * Group multiple development-time tests for a film/developer combination inside a single project file.
  * Overlay multiple characteristic (H&D) curves onto the graph paper simultaneously and fit a logarithmic **Time / Contrast Index** curve to calculate exact development times (`mm:ss`) for **Diffusion (`C.I. 0.56`)** or **Condenser (`C.I. 0.45`)** enlargers.
  * Automatic crash-recovery snapshots and persistent user defaults so your preferred lens, film stock, developer, and agitation settings carry over to new projects.
* **In-Camera Step-Wedge Exposure Calculator & Lens Library**
  * Configure your personal camera lenses (`f/1.4` to `f/64`, full-stop or ½-stop mechanical click detents) in **Settings… (`⌘,`)**.
  * Enter your metered Zone V (18% grey card) reading and test shutter limits to generate frame-by-frame camera settings for **11-Step (`1 EV`)** or **21-Step (`½ EV`)** wedges.
  * Print darkroom **Step-Wedge Cheat Sheets (`⌃⌘P`)** complete with roll metadata, agitation protocol, and a blank density log column.
* **Sensitometric Analysis & Kodak-Style Graph Paper**
  * Live calculation of **Effective Exposure Index (EI)** from Zone I (`log E 0.30`), **Kodak SE-1 Contrast Index (C.I.)**, **Ilford Average Gradient (`Ḡ`)**, **Straight-Line Gamma (`γ`)**, **Zone `Ḡ`**, **Density Range (`ΔD`)**, **Net D-max**, and **Enlarger Paper Grade** recommendations.
  * High-resolution vector **Curve Plotting Graph Paper** with `0.02`-unit graduations, `A`–`E` bottom reference scales (including the Kodak Projection Print Scale), and direct print/PDF output (`⌘P` for plotted sheets, `⌥⌘P` for blank sheets).
* **CSV Interchange & Built-In User Manual**
  * Import and export individual test datasets as `.csv` files (`⇧⌘I`).
  * Built-in multi-page PDF User Manual accessible directly in Preview via **Help (`⌘?`)**.

## Requirements

* macOS 14.0 (Sonoma) or later
* Xcode 15.0 or later

## Building from Source

1. Clone the repository:
   ```bash
   git clone https://github.com<YOUR_USERNAME>/DensityAnalyzer.git
   cd DensityAnalyzer
   ```
2. Open `DensityAnalyzer.xcodeproj` in Xcode.
3. Verify that `Ack.pdf` and `License.pdf` are included in the **DensityAnalyzer** target's **Copy Bundle Resources** build phase.
4. Build and run (`⌘R`).

## Sensitometric References

* Eastman Kodak Company — *Sensitometry, and Image-Structure Characteristics of Sensitized Materials* (Kodak Data Booklet SE-1).
* Niederpruem, C. J., Nelson, C. N., & Yule, J. A. C. (1966) — *"Contrast Index,"* Photographic Science and Engineering, 10(1), pp. 35–41.
* Harman Technology Limited / Ilford Photo — Technical Information Sheets for Ilford FP4 Plus, HP5 Plus, and Delta Professional Films.
* Adams, Ansel — *The Negative* (The Ansel Adams Photography Series, Book 2).

## License

Copyright © 2026 Paul Willmott. Released under the [MIT License](License.txt).

