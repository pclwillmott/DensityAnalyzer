//
//  StepWedgeCalculator.swift
//  DensityAnalyzer
//

import Foundation

struct StepWedgeCalculator {
    static let romanZones = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
    
    static func generate(
        wedgeMode: WedgeStepMode,
        settings: CameraExposureSettings
    ) -> [ExposureStep] {
        
        let lens = settings.effectiveLensProfile
        let useHalfStops = (wedgeMode == .twentyOneStep) && lens.supportsHalfStops
        let usableApertures = lens.availableApertures(allowHalfStops: useHalfStops)
            .sorted { $0.rawValue > $1.rawValue }
        
        let usableShutters = settings.validShutters
            .sorted { $0.rawValue > $1.rawValue }
        
        guard !usableApertures.isEmpty, !usableShutters.isEmpty else { return [] }
        
        var steps: [ExposureStep] = []
        var currentFrame = 1
        
        if settings.blankFrames > 0 {
            let frameLabel = settings.blankFrames == 1 ? "1" : "1–\(settings.blankFrames)"
            steps.append(ExposureStep(
                frame: frameLabel,
                ev: nil,
                zone: "",
                aperture: "—",
                shutterSpeed: "Lens Cap On",
                note: "Film Base + Fog (D-min)"
            ))
            currentFrame += settings.blankFrames
        }
        
        let effectiveAp = usableApertures.first { $0 == settings.meteredAperture }
            ?? usableApertures.min { abs($0.rawValue - settings.meteredAperture.rawValue) < abs($1.rawValue - settings.meteredAperture.rawValue) }!
        let effectiveSh = usableShutters.first { $0 == settings.meteredShutter }
            ?? usableShutters.min { abs($0.rawValue - settings.meteredShutter.rawValue) < abs($1.rawValue - settings.meteredShutter.rawValue) }!
        
        let baseApIdx = usableApertures.firstIndex(of: effectiveAp) ?? 0
        let baseShIdx = usableShutters.firstIndex(of: effectiveSh) ?? 0
        
        let evStride = (wedgeMode == .elevenStep) ? 2 : 1
        let apStopsPerClick: Double = useHalfStops ? 0.5 : 1.0
        
        for halfEV in stride(from: -10, through: 10, by: evStride) {
            let ev = Double(halfEV) * 0.5
            var apIdx = baseApIdx
            var shIdx = baseShIdx
            
            if ev < 0 {
                var remaining = abs(ev)
                let maxApClicks = Int(floor(remaining / apStopsPerClick))
                let apClicks = min(maxApClicks, apIdx)
                apIdx -= apClicks
                remaining -= Double(apClicks) * apStopsPerClick
                
                let shClicks = min(Int(round(remaining)), shIdx)
                shIdx -= shClicks
            } else if ev > 0 {
                var remaining = ev
                let maxApClicks = Int(floor(remaining / apStopsPerClick))
                let apClicks = min(maxApClicks, (usableApertures.count - 1) - apIdx)
                apIdx += apClicks
                remaining -= Double(apClicks) * apStopsPerClick
                
                let shClicks = min(Int(round(remaining)), (usableShutters.count - 1) - shIdx)
                shIdx += shClicks
            }
            
            let zoneLabel = formatZoneLabel(ev: ev)
            
            steps.append(ExposureStep(
                frame: "\(currentFrame)",
                ev: ev,
                zone: zoneLabel,
                aperture: usableApertures[apIdx].label,
                shutterSpeed: usableShutters[shIdx].label,
                note: noteForEV(ev)
            ))
            
            currentFrame += 1
        }
        
        return steps
    }
    
    private static func formatZoneLabel(ev: Double) -> String {
        let zVal = ev + 5.0
        guard abs(zVal.truncatingRemainder(dividingBy: 1.0)) < 0.01 else {
            return ""
        }
        let whole = Int(zVal)
        let roman = (0..<romanZones.count).contains(whole) ? romanZones[whole] : "\(whole)"
        return "Zone \(roman)"
    }
    
    private static func noteForEV(_ ev: Double) -> String {
        switch ev {
        case -5.0: return "Pure black / below threshold"
        case -4.0: return "Shadow threshold (sets film EI)"
        case 0.0:  return "Metered Grey Card (18%)"
        case 3.0:  return "Textured highlight (sets dev time)"
        case 5.0:  return "Specular white / maximum density"
        default:   return ""
        }
    }
}
