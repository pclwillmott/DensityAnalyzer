// -----------------------------------------------------------------------------
// DevelopmentAssistantView.swift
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
//   27/12/2026  Paul Willmott - DevelopmentAssistantView.swift created with
//                               7-segment countdown clock, Spacebar step gate,
//                               AVSpeechSynthesizer voice cues & dataset sync
//   27/12/2026  Paul Willmott - Enabled per-second clock ticks on continuous
//                               agitation baths as well as interval cadences
//   28/12/2026  Paul Willmott - Widened Workflow picker to prevent truncation,
//                               removed Reset button, and removed redundant
//                               STEP X OF Y label from right panel
//   28/12/2026  Paul Willmott - Presented DevelopmentWorkflowEditorView as an
//                               in-window sheet from the workflow settings icon
//   28/12/2026  Paul Willmott - Added direct FilmWorkflowLaunchContext support
//                               so .filmworkflow profiles drive timer & steps
// -----------------------------------------------------------------------------

import SwiftUI
import AppKit
import AVFoundation
import Combine

@MainActor
@Observable
final class DarkroomVoiceAnnouncer {
  var isVoiceEnabled: Bool = true
  var isChimeEnabled: Bool = true

  private let synthesizer = AVSpeechSynthesizer()
  private let britishVoice: AVSpeechSynthesisVoice? = {
    let gbVoices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "en-GB" }
    if let premium = gbVoices.first(where: { $0.quality == .premium }) {
      return premium
    }
    if let enhanced = gbVoices.first(where: { $0.quality == .enhanced }) {
      return enhanced
    }
    return gbVoices.first ?? AVSpeechSynthesisVoice(language: "en-GB")
  }()

  func announce(_ message: String, chime: Bool = false) {
    if chime && isChimeEnabled {
      if NSSound(named: "Glass")?.play() != true {
        NSSound.beep()
      }
    }

    guard isVoiceEnabled else { return }
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
    }
    let normalized = Self.normalizeForSpeech(message)
    let utterance = AVSpeechUtterance(string: normalized)
    utterance.voice = britishVoice
    utterance.rate = 0.48
    utterance.pitchMultiplier = 1.0
    synthesizer.speak(utterance)
  }

  func playAgitationTick() {
    guard isChimeEnabled else { return }
    if NSSound(named: "Tink")?.play() != true {
      if NSSound(named: "Pop")?.play() != true {
        NSSound.beep()
      }
    }
  }

  func stop() {
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
    }
  }

  private static func normalizeForSpeech(_ text: String) -> String {
    var result = text
    let replacements: [(pattern: String, replacement: String)] = [
      (#"\b[Ss]pacebar\b"#, "space bar"),
      (#"\b(\d+)\s*[Ii]nv\b"#, "$1 inversions"),
      (#"\b[Ii]nv\b"#, "inversions"),
      (#"\b(\d+)\s*m\b"#, "$1 minutes"),
      (#"\b(\d+)\s*s\b"#, "$1 seconds"),
      (#"\bB&W\b"#, "black and white"),
      (#"\b(\d+)\+(\d+)\b"#, "$1 to $2"),
      (#"\s*—\s*"#, ", "),
      (#"\s*\+\s*"#, " plus ")
    ]
    for item in replacements {
      result = result.replacingOccurrences(
        of: item.pattern,
        with: item.replacement,
        options: .regularExpression
      )
    }
    return result
  }
}

enum DarkroomPhaseState {
  case waitingToStartStep
  case agitating
  case resting
  case pourOutWarning
  case completed

  var bannerTitle: String {
    switch self {
    case .waitingToStartStep:
      return "READY — COMPLETE PRE-STEP ACTION & PRESS SPACEBAR"
    case .agitating:
      return "AGITATE TANK NOW"
    case .resting:
      return "REST / DIFFUSION STAND"
    case .pourOutWarning:
      return "POUR OUT SOON — PREPARE DRAIN"
    case .completed:
      return "PROCESSING COMPLETE — HANG FILM TO DRY"
    }
  }

  var displayColor: Color {
    switch self {
    case .waitingToStartStep:
      return .orange
    case .agitating:
      return .teal
    case .resting:
      return .blue
    case .pourOutWarning:
      return .red
    case .completed:
      return .green
    }
  }
}

struct DevelopmentAssistantView: View {
  @Bindable var workflowStore: DevelopmentWorkflowStore
  @Bindable var projectStore: ProjectStore

  @State private var selectedWorkflowID: UUID?
  @State private var isShowingWorkflowSheet: Bool = false
  @State private var currentStepIndex: Int = 0
  @State private var remainingSeconds: Int = 0
  @State private var isRunning: Bool = false
  @State private var isWaitingForUserStart: Bool = true
  @State private var isSessionComplete: Bool = false
  @State private var lastSpokenKey: String = ""
  @State private var announcer = DarkroomVoiceAnnouncer()

  private let ticker = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

  private var activeLaunchContext: FilmWorkflowLaunchContext? {
    if let pending = projectStore.pendingTimerContext {
      return pending
    }
    if let wf = projectStore.filmWorkflow, let profile = wf.activeProfile {
      return wf.makeLaunchContext(for: profile)
    }
    return nil
  }

  private var activeWorkflow: DevelopmentWorkflow {
    if let id = selectedWorkflowID,
       let match = workflowStore.workflows.first(where: { $0.id == id }) {
      return match
    }
    return workflowStore.recommendedWorkflow(for: projectStore.activeDataset)
  }

  private var resolvedSteps: [ResolvedWorkflowStep] {
    if let ctx = activeLaunchContext {
      return ctx.steps
    }
    return activeWorkflow.resolvedSteps(for: projectStore.activeDataset)
  }

  private var currentStep: ResolvedWorkflowStep? {
    guard resolvedSteps.indices.contains(currentStepIndex) else { return nil }
    return resolvedSteps[currentStepIndex]
  }
  var body: some View {
    let ctx = activeLaunchContext
    let dataset = projectStore.activeDataset
    let filmStock = ctx?.filmStock ?? dataset?.metadata.filmStock ?? "Ilford FP4 Plus 125"
    let grain = ctx?.grainType ?? EmulsionGrainType.classify(filmStock: filmStock)
    let phase = evaluatePhase()

    VStack(spacing: 0) {
      topRollSummaryBar(ctx: ctx, dataset: dataset, filmStock: filmStock, grain: grain)
      Divider()

      HSplitView {
        stepProgressSidebar
          .frame(minWidth: 250, idealWidth: 275, maxWidth: 340)

        VStack(spacing: 16) {
          if let step = currentStep {
            if step.isEmulsionAdjusted {
              HStack {
                Spacer()
                Label("Extended for \(grain.rawValue)", systemImage: "film.stack")
                  .font(.caption.weight(.medium))
                  .foregroundColor(.orange)
              }
            }

            Text(step.title)
              .font(.title.bold())
              .lineLimit(1)

            Text(phase.bannerTitle)
              .font(.subheadline.bold())
              .foregroundColor(.white)
              .padding(.horizontal, 16)
              .padding(.vertical, 8)
              .background(
                Capsule()
                  .fill(phase.displayColor)
              )

            SevenSegmentClockView(
              remainingSeconds: remainingSeconds,
              activeColor: phase.displayColor,
              digitHeight: 92
            )

            Text(stepInstructionDetail(step: step))
              .font(.callout)
              .foregroundColor(.primary)
              .multilineTextAlignment(.center)
              .padding(.horizontal, 24)

            if !step.note.isEmpty {
              Text(step.note)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            }

            if step.category == .preSoak && (filmStock.lowercased().contains("ilford") || filmStock.lowercased().contains("kentmere")) {
              Label("Tip: Harman/Ilford datasheets recommend omitting pre-soak on Ilford & Kentmere films.", systemImage: "info.circle")
                .font(.caption)
                .foregroundColor(.orange)
            }

            Spacer(minLength: 4)

            controlButtonsBar()
          }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .frame(minWidth: 820, idealWidth: 920, minHeight: 540, idealHeight: 580)
    .sheet(isPresented: $isShowingWorkflowSheet, onDismiss: {
      if isWaitingForUserStart {
        resetSession(announceReady: false)
      }
    }) {
      DevelopmentWorkflowEditorView(
        workflowStore: workflowStore,
        projectStore: projectStore,
        isPresentedAsSheet: true
      )
    }
    .focusable()
    .onKeyPress(.space) {
      handleSpacebarPress()
      return .handled
    }
    .onReceive(ticker) { _ in
      handleTimerTick()
    }
    .onChange(of: projectStore.pendingTimerContext) {
      if projectStore.pendingTimerContext != nil {
        resetSession(announceReady: true)
      }
    }
    .onAppear {
      if selectedWorkflowID == nil {
        selectedWorkflowID = workflowStore.recommendedWorkflow(for: projectStore.activeDataset).id
      }
      resetSession(announceReady: true)
    }
    .onDisappear {
      isRunning = false
      announcer.stop()
      projectStore.pendingTimerContext = nil
    }
  }

  private func topRollSummaryBar(
    ctx: FilmWorkflowLaunchContext?,
    dataset: DensityDataset?,
    filmStock: String,
    grain: EmulsionGrainType
  ) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        if let ctx {
          Text("\(ctx.filmStock) (EI \(ctx.ratedEI))")
            .font(.headline)
          Text("\(ctx.developer) • \(ctx.devTime) @ \(ctx.formattedTemp) • \(ctx.grainType.rawValue)")
            .font(.caption)
            .foregroundColor(.secondary)
        } else {
          Text(filmStock)
            .font(.headline)
          if let ds = dataset {
            Text("\(ds.metadata.developer) • \(ds.metadata.devTime) @ \(ds.metadata.formattedTemp) • \(grain.rawValue)")
              .font(.caption)
              .foregroundColor(.secondary)
          } else {
            Text("No active file — using workflow template defaults • \(grain.rawValue)")
              .font(.caption)
              .foregroundColor(.secondary)
          }
        }
      }

      Spacer(minLength: 12)

      if let ctx {
        Label(ctx.workflowName, systemImage: "film.stack")
          .font(.caption.weight(.semibold))
          .padding(.horizontal, 10)
          .padding(.vertical, 5)
          .background(Color.accentColor.opacity(0.14))
          .foregroundColor(.accentColor)
          .cornerRadius(6)
      } else {
        Picker("Workflow", selection: Binding(
          get: { activeWorkflow.id },
          set: { newID in
            selectedWorkflowID = newID
            resetSession(announceReady: true)
          }
        )) {
          ForEach(workflowStore.workflows) { wf in
            Text(wf.name).tag(wf.id)
          }
        }
        .labelsHidden()
        .frame(minWidth: 320, idealWidth: 380, maxWidth: 440)

        Button {
          isShowingWorkflowSheet = true
        } label: {
          Image(systemName: "slider.horizontal.3")
        }
        .help("Edit Development Workflows")
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(Color(NSColor.controlBackgroundColor))
  }

  private var stepProgressSidebar: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("PROCESS STEPS")
          .font(.caption2.bold())
          .foregroundColor(.secondary)
        Spacer()
        let totalSecs = resolvedSteps.reduce(0) { $0 + $1.durationSeconds }
        Text("Total \(formatMMSS(totalSecs))")
          .font(.caption2.monospacedDigit())
          .foregroundColor(.secondary)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)

      Divider()

      List {
        ForEach(Array(resolvedSteps.enumerated()), id: \.element.id) { idx, step in
          let isCurrent = idx == currentStepIndex && !isSessionComplete
          let isDone = idx < currentStepIndex || isSessionComplete

          HStack(spacing: 8) {
            Image(systemName: isDone ? "checkmark.circle.fill" : (isCurrent ? "play.circle.fill" : "circle"))
              .foregroundColor(isDone ? .green : (isCurrent ? .accentColor : .secondary))

            Text("\(idx + 1). \(step.title)")
              .font(.caption.weight(isCurrent ? .bold : .regular))
              .lineLimit(1)

            Spacer(minLength: 4)

            Text(formatMMSS(step.durationSeconds))
              .font(.caption.monospacedDigit().weight(isCurrent ? .semibold : .regular))
              .foregroundColor(isCurrent ? .primary : .secondary)
          }
          .padding(.vertical, 4)
          .padding(.horizontal, 6)
          .background(isCurrent ? Color.accentColor.opacity(0.14) : Color.clear)
          .cornerRadius(6)
          .contentShape(Rectangle())
          .onTapGesture {
            jumpToStep(idx)
          }
        }
      }
      .listStyle(.sidebar)

      Divider()

      HStack(spacing: 12) {
        Toggle(isOn: $announcer.isVoiceEnabled) {
          Label("Voice", systemImage: announcer.isVoiceEnabled ? "speaker.wave.2.fill" : "speaker.slash")
            .font(.caption)
        }
        .toggleStyle(.button)

        Toggle(isOn: $announcer.isChimeEnabled) {
          Label("Chimes", systemImage: announcer.isChimeEnabled ? "bell.fill" : "bell.slash")
            .font(.caption)
        }
        .toggleStyle(.button)

        Spacer()
      }
      .padding(10)
      .background(Color(NSColor.controlBackgroundColor))
    }
  }
  private func controlButtonsBar() -> some View {
    HStack(spacing: 12) {
      Spacer()

      if isSessionComplete {
        Button("Restart Workflow") {
          resetSession(announceReady: true)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
      } else if isWaitingForUserStart {
        Button {
          startCurrentStep()
        } label: {
          Label("Start Timer (Spacebar)", systemImage: "play.fill")
            .padding(.horizontal, 8)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
      } else {
        Button {
          isRunning.toggle()
        } label: {
          Label(isRunning ? "Pause (Spacebar)" : "Resume (Spacebar)", systemImage: isRunning ? "pause.fill" : "play.fill")
            .padding(.horizontal, 8)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
      }
    }
    .padding(.top, 4)
  }

  private func handleSpacebarPress() {
    if isSessionComplete { return }
    if isWaitingForUserStart {
      startCurrentStep()
    } else {
      isRunning.toggle()
    }
  }

  private func startCurrentStep() {
    guard let step = currentStep else { return }
    isWaitingForUserStart = false
    isRunning = true
    lastSpokenKey = ""

    announcer.announce(initialCadenceCue(step.cadence), chime: true)
  }

  private func handleTimerTick() {
    guard isRunning, !isWaitingForUserStart, !isSessionComplete, let step = currentStep else { return }

    if remainingSeconds > 1 {
      remainingSeconds -= 1
      evaluatePeriodicAnnouncements(step: step, remaining: remainingSeconds)
    } else {
      remainingSeconds = 0
      isRunning = false
      advanceToNextStep()
    }
  }

  private func advanceToNextStep() {
    let finishedStage = currentStep.map { spokenStepName(for: $0) } ?? "Step"
    if currentStepIndex + 1 < resolvedSteps.count {
      currentStepIndex += 1
      if let next = currentStep {
        remainingSeconds = next.durationSeconds
        isRunning = false
        isWaitingForUserStart = true
        lastSpokenKey = ""
        announcer.announce("\(finishedStage.capitalized) complete. \(readyPromptSpoken(for: next))", chime: true)
      }
    } else {
      isRunning = false
      isWaitingForUserStart = false
      isSessionComplete = true
      announcer.announce("\(finishedStage.capitalized) complete. All processing steps finished. Hang film to dry.", chime: true)
    }
  }

  private func jumpToStep(_ index: Int) {
    guard resolvedSteps.indices.contains(index) else { return }
    currentStepIndex = index
    remainingSeconds = resolvedSteps[index].durationSeconds
    isRunning = false
    isWaitingForUserStart = true
    isSessionComplete = false
    lastSpokenKey = ""
    if let step = currentStep {
      announcer.announce(readyPromptSpoken(for: step))
    }
  }

  private func resetSession(announceReady: Bool) {
    currentStepIndex = 0
    isRunning = false
    isWaitingForUserStart = true
    isSessionComplete = false
    lastSpokenKey = ""
    if let first = resolvedSteps.first {
      remainingSeconds = first.durationSeconds
      if announceReady {
        announcer.announce(readyPromptSpoken(for: first))
      }
    }
  }

  private func evaluatePhase() -> DarkroomPhaseState {
    if isSessionComplete { return .completed }
    if isWaitingForUserStart { return .waitingToStartStep }
    guard let step = currentStep else { return .resting }

    if remainingSeconds <= step.pourOutWarningSeconds && remainingSeconds > 0 {
      return .pourOutWarning
    }
    return isAgitatingNow(step: step, remaining: remainingSeconds) ? .agitating : .resting
  }

  private func isContinuousStage(_ cadence: StepAgitationCadence) -> Bool {
    cadence == .continuous || cadence == .gentleSwirlNoInversion
  }

  private func initialAgitationDuration(for step: ResolvedWorkflowStep) -> Int {
    switch step.cadence {
    case .continuous, .gentleSwirlNoInversion, .runningWater:
      return step.durationSeconds
    case .initialContinuousThenRest, .semiStand:
      return 30
    case .ilfordStandard:
      return 10
    case .kodakStandard, .kodakTMax, .gentleEveryMinute:
      return 5
    case .modifiedIlfordWashStage1, .modifiedIlfordWashStage2, .modifiedIlfordWashStage3:
      return 0
    }
  }

  private func isInInitialAgitationWindow(step: ResolvedWorkflowStep, elapsed: Int) -> Bool {
    elapsed < initialAgitationDuration(for: step)
  }

  private func isAgitatingNow(step: ResolvedWorkflowStep, remaining: Int) -> Bool {
    let elapsed = max(0, step.durationSeconds - remaining)
    switch step.cadence {
    case .continuous, .runningWater, .gentleSwirlNoInversion:
      return true
    case .initialContinuousThenRest:
      return elapsed < 30
    case .ilfordStandard:
      if elapsed < 10 { return true }
      let secInMin = elapsed % 60
      return secInMin < 10
    case .kodakStandard, .kodakTMax:
      if elapsed < 5 { return true }
      let secInHalfMin = elapsed % 30
      return secInHalfMin < 5
    case .gentleEveryMinute:
      if elapsed < 5 { return true }
      let secInMin = elapsed % 60
      return secInMin < 5
    case .semiStand:
      if elapsed < 30 { return true }
      let mid = step.durationSeconds / 2
      return elapsed >= mid && elapsed < mid + 5
    case .modifiedIlfordWashStage1, .modifiedIlfordWashStage2, .modifiedIlfordWashStage3:
      return false
    }
  }
  private func evaluatePeriodicAnnouncements(step: ResolvedWorkflowStep, remaining: Int) {
    let elapsed = max(0, step.durationSeconds - remaining)
    let stageName = spokenStepName(for: step)

    // 1. Pour-out warning takes top priority
    if remaining == step.pourOutWarningSeconds {
      let key = "pour-\(currentStepIndex)-\(remaining)"
      if lastSpokenKey != key {
        lastSpokenKey = key
        announcer.announce("\(remaining) seconds remaining. Prepare to empty \(stageName).", chime: true)
      }
      return
    }

    // 2. End-of-agitation final clock tick for periodic intervals (no "Rest" voice cue)
    if isEndOfPeriodicAgitation(step: step, elapsed: elapsed, remaining: remaining) {
      announcer.playAgitationTick()
      return
    }

    // 3. Per-second clock tick: full stage for continuous/swirl baths, or periodic intervals after initial window
    if isContinuousStage(step.cadence)
      || (!isInInitialAgitationWindow(step: step, elapsed: elapsed)
          && isAgitatingNow(step: step, remaining: remaining)) {
      announcer.playAgitationTick()
      return
    }

    // 4. Advance cue dynamically timed to finish ~0.5s before the first clock tick
    if let advanceCue = advanceAgitationCue(step: step, elapsed: elapsed, remaining: remaining) {
      let key = "adv-\(currentStepIndex)-\(elapsed)"
      if lastSpokenKey != key {
        lastSpokenKey = key
        announcer.announce(advanceCue)
      }
    }
  }

  private func isEndOfPeriodicAgitation(step: ResolvedWorkflowStep, elapsed: Int, remaining: Int) -> Bool {
    guard remaining > step.pourOutWarningSeconds else { return false }
    switch step.cadence {
    case .ilfordStandard:
      return elapsed > 10 && elapsed % 60 == 10
    case .kodakStandard, .kodakTMax:
      return elapsed > 5 && elapsed % 30 == 5
    case .gentleEveryMinute:
      return elapsed > 5 && elapsed % 60 == 5
    case .semiStand:
      let mid = step.durationSeconds / 2
      return elapsed == mid + 5
    default:
      return false
    }
  }

  private func periodicAgitationCueText(for cadence: StepAgitationCadence) -> String? {
    switch cadence {
    case .ilfordStandard:
      return "4 inversions in 10 seconds."
    case .kodakStandard, .kodakTMax:
      return "5 inversions in 5 seconds."
    case .gentleEveryMinute:
      return "1 gentle inversion in 5 seconds."
    case .semiStand:
      return "1 gentle inversion."
    default:
      return nil
    }
  }

  private func estimatedSpeechLeadSeconds(for cue: String) -> Int {
    let words = cue.split { $0.isWhitespace }.count
    return max(2, Int(ceil(Double(words) * 0.42 + 0.50)))
  }

  private func advanceAgitationCue(step: ResolvedWorkflowStep, elapsed: Int, remaining: Int) -> String? {
    guard let cue = periodicAgitationCueText(for: step.cadence) else { return nil }
    let leadSeconds = estimatedSpeechLeadSeconds(for: cue)
    let upcomingElapsed = elapsed + leadSeconds
    let upcomingRemaining = remaining - leadSeconds
    guard upcomingRemaining > step.pourOutWarningSeconds else { return nil }

    switch step.cadence {
    case .ilfordStandard:
      if upcomingElapsed >= 60 && upcomingElapsed % 60 == 0 {
        return cue
      }
    case .kodakStandard, .kodakTMax:
      if upcomingElapsed >= 30 && upcomingElapsed % 30 == 0 {
        return cue
      }
    case .gentleEveryMinute:
      if upcomingElapsed >= 60 && upcomingElapsed % 60 == 0 {
        return cue
      }
    case .semiStand:
      let mid = step.durationSeconds / 2
      if upcomingElapsed == mid {
        return cue
      }
    default:
      break
    }
    return nil
  }

  private func spokenStepName(for step: ResolvedWorkflowStep) -> String {
    switch step.cadence {
    case .modifiedIlfordWashStage1:
      return "Ilford wash stage 1"
    case .modifiedIlfordWashStage2:
      return "Ilford wash stage 2"
    case .modifiedIlfordWashStage3:
      return "Ilford wash stage 3"
    default:
      break
    }

    switch step.category {
    case .preSoak:
      return "pre-soak"
    case .developerBathA:
      return "developer"
    case .developerBathB:
      return "developer bath B"
    case .acidStopBath:
      return "stop bath"
    case .waterRinseStop:
      return "water rinse"
    case .fixerBath1:
      return "fixer"
    case .fixerBath2:
      return "fixer bath 2"
    case .interimRinse:
      return "water rinse"
    case .hypoClear:
      return "hypo clearing agent"
    case .hardener:
      return "hardener"
    case .archivalToner:
      return "selenium toner"
    case .finalWash:
      return "wash"
    case .wettingAgent:
      return "wetting agent"
    }
  }

  private func readyPromptSpoken(for step: ResolvedWorkflowStep) -> String {
    switch step.cadence {
    case .modifiedIlfordWashStage1:
      return "Ilford wash stage 1. Empty tank, refill with fresh water, perform 5 inversions, then press space bar to start."
    case .modifiedIlfordWashStage2:
      return "Ilford wash stage 2. Empty tank, refill with fresh water, perform 10 inversions, then press space bar to start."
    case .modifiedIlfordWashStage3:
      return "Ilford wash stage 3. Empty tank, refill with fresh water, perform 20 inversions, then press space bar to start."
    default:
      let stageName = spokenStepName(for: step)
      return "Ready for \(stageName). Pour in \(stageName) and press space bar to start."
    }
  }

  private func initialCadenceCue(_ cadence: StepAgitationCadence) -> String {
    switch cadence {
    case .continuous:
      return "Continuous agitation."
    case .initialContinuousThenRest:
      return "30 seconds continuous agitation."
    case .ilfordStandard:
      return "4 inversions in 10 seconds."
    case .kodakStandard:
      return "5 inversions in 5 seconds."
    case .kodakTMax:
      return "7 inversions in 5 seconds."
    case .gentleEveryMinute:
      return "1 gentle inversion in 5 seconds."
    case .semiStand:
      return "30 seconds gentle agitation."
    case .modifiedIlfordWashStage1, .modifiedIlfordWashStage2, .modifiedIlfordWashStage3:
      return "Leave tank undisturbed."
    case .runningWater:
      return "Maintain steady tempered water flow."
    case .gentleSwirlNoInversion:
      return "Gentle swirl only, do not invert."
    }
  }

  private func stepInstructionDetail(step: ResolvedWorkflowStep) -> String {
    if isSessionComplete {
      return "All steps finished. Squeegee or hang film in a dust-free drying cabinet."
    }
    if isWaitingForUserStart {
      switch step.cadence {
      case .modifiedIlfordWashStage1:
        return "Empty tank, refill with fresh water, perform 5 inversions, then press Spacebar to start the \(formatMMSS(step.durationSeconds)) stand."
      case .modifiedIlfordWashStage2:
        return "Empty tank, refill with fresh water, perform 10 inversions, then press Spacebar to start the \(formatMMSS(step.durationSeconds)) stand."
      case .modifiedIlfordWashStage3:
        return "Empty tank, refill with fresh water, perform 20 inversions, then press Spacebar to start the \(formatMMSS(step.durationSeconds)) stand."
      default:
        return "Pour \(step.title) into the tank, then press Spacebar (or click Start Timer) to begin the \(formatMMSS(step.durationSeconds)) countdown."
      }
    }
    return "Agitation Protocol: \(step.cadence.fullDescription)"
  }

  private func formatMMSS(_ seconds: Int) -> String {
    let clamped = max(0, seconds)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
  }
}
