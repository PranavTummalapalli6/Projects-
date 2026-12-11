import PickleCore
import SwiftUI

/// First launch: one optional question (approximate rating) and the check-in sharing choice.
/// Everything is skippable; it can all be changed later in Profile.
struct OnboardingView: View {
    @Environment(AppEnvironment.self) private var env
    let onDone: () -> Void

    @State private var selection: SkillBand?
    @State private var unrated = false
    @State private var shareCheckins = true

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome to Dinksy").font(.largeTitle.weight(.bold))
                        Text("Find where you can actually play right now — at your level.")
                            .font(.title3).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("What's your approximate rating?").font(.headline)
                        Text("Like a DUPR or club rating. It helps match you with the right courts and makes court difficulty more accurate for everyone. Optional.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(SkillBand.ladder, id: \.self) { band in
                                ChoiceTile(symbol: "chart.bar.fill", label: band == .beginner ? "Beginner" : band.displayName,
                                           isSelected: selection == band && !unrated) {
                                    selection = band; unrated = false; Haptics.select()
                                }
                                .accessibilityIdentifier("rating_\(band.rawValue)")
                            }
                            ChoiceTile(symbol: "questionmark.circle", label: "Unrated / new to ratings", tint: Theme.restricted,
                                       isSelected: unrated) {
                                unrated = true; selection = nil; Haptics.select()
                            }
                        }
                    }
                    Toggle(isOn: $shareCheckins) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Share anonymous check-ins").font(.headline)
                            Text("When you open Dinksy at a court, we count an anonymous check-in. It powers wait times and court difficulty. We never keep a location history.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    .padding()
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.m))
                    Button("Continue") { finish(skipped: false) }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("onboardingContinue")
                }
                .padding()
            }
            .background(Theme.groupedBackground)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Skip") { finish(skipped: true) } } }
        }
    }

    private func finish(skipped: Bool) {
        let prefs = env.preferences
        prefs.shareCheckins = shareCheckins
        if let selection, !skipped {
            prefs.prefs.skill = selection
            prefs.ratingStatus = .selfAssessed
        } else if unrated && !skipped {
            prefs.ratingStatus = .unrated
        } else {
            prefs.ratingStatus = .skipped
        }
        prefs.hasCompletedOnboarding = true
        env.log("onboarding_completed", props: ["share_checkins": .bool(shareCheckins)])
        env.log("rating_set", props: ["status": .string(prefs.ratingStatus?.rawValue ?? "skipped"),
                                      "band": .string(prefs.prefs.skill.rawValue)])
        onDone()
    }
}
