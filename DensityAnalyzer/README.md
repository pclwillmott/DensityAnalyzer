# Film Density & EI Analyzer

A native macOS darkroom sensitometry, step-wedge exposure calculator, reciprocity compensation tool, and Zone System calibration suite built with SwiftUI and AppKit.

[![Platform: macOS 14+](https://shields.io)](https://apple.com)
[![Swift: 5.9+](https://shields.io)](https://swift.org)
[![License: MIT](https://shields.io)](LICENSE)

## Features

* **Multi-Dataset Calibration Projects (`.densityproj`) & Four Adaptive Calibration Tasks**
  * Group multiple test strips for a film/developer combination inside a single project file and overlay multiple characteristic (H&D) curves onto the graph paper simultaneously.
  * **Kodak Contrast Index (C.I.) Time:** Solves Kodak SE-1 Contrast Index and fits a logarithmic **Time / C.I.** curve for **Diffusion (`C.I. 0.56`)** or **Condenser (`C.I. 0.45`)** enlargers.
  * **Ilford Average Gradient (`Ḡ`) Time:** Solves Ilford `Ḡ` across a `1.50 log E` span above `Base + Fog + 0.10` and fits **Time / `Ḡ`** for **Diffusion (`Ḡ 0.62`)** or **Condenser (`Ḡ 0.55`)** printing.
  * **Temperature Decay Constant (`k`):** Fits the Arrhenius exponential decay model (`Time_new = Time_old × exp(-k · (T_new - T_old))`) across multi-temperature test strips to solve `k` (`°C⁻¹`), `Q₁₀` factor, and `% time change / +1°C`.
  * **Official ISO 6:1993 Film Speed:** Locates points `m` (`Base + Fog + 0.10`) and `n` (`+1.30 log E`), performs **ISO 6:1993 Annex A** interpolation at `ΔD = 0.80`, and rounds to official **ISO 6:1993 Table 1** arithmetic and logarithmic speeds (e.g., `ISO 125/22°`).
* **Recommended Development Time & Datasheet Contradiction Diagnostics**
  * Live read-only **Recommended Development Time** readout on the **Parameters** tab using official Ilford/Harman and Kodak (`F-4016`, `F-4017`, `F-10`, `H-1-5222`) 20°C baselines, developer-specific Arrhenius temperature scaling (`k = 0.081` HC-110, `0.0862` Ilford/general, `0.0916` Stock D-76/ID-11, `0.0940` Dilute D-76/ID-11 `1+1`), and explicit alerts for datasheet contradictions, `< 5:00` short tank times, and `< 18°C` / `> 24°C` baths.
* **In-Camera Step-Wedge Exposure Calculator & Lens Library**
  * Configure your personal camera lenses (`f/1.4` to `f/64`, full-stop or ½-stop mechanical click detents) in **Settings… (`⌘,`)**.
  * Generate frame-by-frame camera settings for **11-Step (`1 EV`)** or **21-Step (`½ EV`)** wedges with automatic reciprocity failure compensation on slow shutter steps (`≥ 1s`) and print darkroom **Step-Wedge Cheat Sheets (`⌃⌘P`)**.
* **Camera-Bag Reciprocity Failure Cheat Sheet (`⇧⌘R`)**
  * Accessible via **Tools → Reciprocity Cheat Sheet… (`⇧⌘R`)**: select any catalog film stock (or enter a custom Schwarzschild exponent `p`) to view and print a camera-bag compensation table from `1/2s` through `10m (600s)`.
* **Kodak-Style Graph Paper, CSV Interchange & Built-In User Manual**
  * Neutral Light Mode workspace with high-resolution vector **Curve Plotting Graph Paper** (`0.02`-unit graduations, `A`–`E` bottom reference scales), direct print/PDF output (`⌘P` / `⌥⌘P`), `.csv` import/export (`⇧⌘I`), and a built-in PDF User Manual (`⌘?`).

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
3. Verify that `Ack.pdf` and `License.pdf` are included in the **DensityAnalyzer** target's **Copy Bundle Resources** build phase, and set `INFOPLIST_KEY_NSHumanReadableCopyright` in the target's Build Settings.
4. Build and run (`⌘R`), or run the Swift Testing suite (`⌘U`).

## Sensitometric References

* International Organization for Standardization — *ISO 6:1993: Photography — Black-and-white pictorial still camera negative film/process systems — Determination of ISO speed*.
* Eastman Kodak Company — *Sensitometry, and Image-Structure Characteristics of Sensitized Materials* (Kodak Data Booklet SE-1) and Technical Data Sheets `F-4016` (T-Max), `F-4017` (Tri-X), `F-10` (Ektapan), and `H-1-5222` (Eastman Double-X).
* Niederpruem, C. J., Nelson, C. N., & Yule, J. A. C. (1966) — *"Contrast Index,"* Photographic Science and Engineering, 10(1), pp. 35–41.
* Harman Technology Limited / Ilford Photo — Technical Information Sheets for Ilford FP4 Plus, HP5 Plus, Delta Professional, Kentmere Films, and *Film Reciprocity Failure Compensation* (Dec 2023).
* Lambrecht, Ralph W., & Woodhouse, Chris — *Way Beyond Monochrome* (empirical Arrhenius temperature compensation constants for dilute D-76 / ID-11).
* Anchell, Stephen G., & Troop, Bill — *The Film Developing Cookbook* (`Q₁₀ = 2.50` / `k = 0.0916` for Stock D-76 / ID-11).
* Adams, Ansel — *The Negative* (The Ansel Adams Photography Series, Book 2).

## License

Copyright © 2026 Paul C. L. Willmott. Released under the [MIT License](License.txt).
