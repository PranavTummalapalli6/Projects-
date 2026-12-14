import SwiftUI
import BodhKit
import AuthenticationServices

/// Three short steps: welcome, reminder time, then guest or Sign in with Apple.
struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var social: SocialService
    @State private var step = 0
    @State private var reminderTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var signInError: String?

    var body: some View {
        ZStack {
            BodhColor.forest.ignoresSafeArea()
            VStack(spacing: 0) {
                TabView(selection: $step) {
                    welcome.tag(0)
                    reminder.tag(1)
                    account.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
            }
        }
        .foregroundStyle(BodhColor.ivory)
    }

    private var welcome: some View {
        VStack(spacing: 22) {
            Spacer()
            LotusMark().frame(width: 140, height: 140).accessibilityHidden(true)
            Text("Bodh").font(.system(size: 52, weight: .semibold, design: .serif)).foregroundStyle(BodhColor.gold)
            Text("बोध").font(.title2).foregroundStyle(BodhColor.gold.opacity(0.85)).accessibilityLabel("Bodh, in Devanagari")
            Text("Ancient wisdom. Modern living.").font(.title3.weight(.medium))
            Text("Each day, one verse from the Bhagavad Gita or the Valmiki Ramayana, revealed through a small moment of play.")
                .multilineTextAlignment(.center).font(.body).opacity(0.85).padding(.horizontal, 32)
            Spacer()
            primary("Begin") { withAnimation { step = 1 } }.accessibilityIdentifier("onboarding.begin")
            Spacer().frame(height: 50)
        }
    }

    private var reminder: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "bell").font(.system(size: 44)).foregroundStyle(BodhColor.gold).accessibilityHidden(true)
            Text("A gentle daily reminder").font(.title2.weight(.semibold))
            Text("Pick a time. The reminder never spoils the quote unless you choose otherwise in Settings.")
                .multilineTextAlignment(.center).opacity(0.85).padding(.horizontal, 32)
            DatePicker("Reminder time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel).labelsHidden().colorScheme(.dark)
                .accessibilityIdentifier("onboarding.time")
            Spacer()
            primary("Turn on reminder") {
                Task {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
                    model.settings.reminderMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0)
                    model.settings.remindersEnabled = await model.notifications.requestPermission()
                    model.settingsChanged()
                    withAnimation { step = 2 }
                }
            }
            .accessibilityIdentifier("onboarding.reminderOn")
            Button("Not now") { withAnimation { step = 2 } }
                .tint(BodhColor.ivory).frame(minHeight: 44)
                .accessibilityIdentifier("onboarding.skipReminder")
            Spacer().frame(height: 40)
        }
    }

    private var account: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "person.2").font(.system(size: 44)).foregroundStyle(BodhColor.gold).accessibilityHidden(true)
            Text("Share the journey").font(.title2.weight(.semibold))
            Text("Sign in to keep your collection across devices and to see friends' daily verses. You can stay a guest — the daily quote, collection and widgets work fully offline.")
                .multilineTextAlignment(.center).opacity(0.85).padding(.horizontal, 32)
            Spacer()
            if social.isAvailable {
                SignInWithAppleButton(.signIn) { social.prepareAppleRequest($0) } onCompletion: { result in
                    Task {
                        do { try await social.completeAppleSignIn(result); model.finishOnboarding() }
                        catch { signInError = error.localizedDescription }
                    }
                }
                .signInWithAppleButtonStyle(.white)
                .frame(height: 50).padding(.horizontal, 32)
                .accessibilityIdentifier("onboarding.apple")
            }
            if let signInError {
                Text(signInError).font(.footnote).foregroundStyle(BodhColor.saffron).padding(.horizontal, 32)
            }
            primary("Continue as guest") { model.finishOnboarding() }
                .accessibilityIdentifier("onboarding.guest")
            Text("Signing in uses your Apple ID only to create your account; Bodh never sees your password.")
                .font(.caption).opacity(0.7).multilineTextAlignment(.center).padding(.horizontal, 40)
            Spacer().frame(height: 40)
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.borderedProminent).tint(BodhColor.gold).foregroundStyle(BodhColor.ink)
        .padding(.horizontal, 32)
    }
}

/// The gold line-art lotus from the brand mark, drawn in code.
struct LotusMark: View {
    var color: Color = BodhColor.gold
    var body: some View {
        Canvas { gc, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height * 0.62)
            let style = StrokeStyle(lineWidth: max(1.5, s * 0.022), lineCap: .round, lineJoin: .round)
            func petal(angle: Double, length: Double, width: Double) -> Path {
                var p = Path()
                let tip = CGPoint(x: c.x + sin(angle) * length, y: c.y - cos(angle) * length)
                let nx = cos(angle) * width, ny = sin(angle) * width
                let mid = CGPoint(x: c.x + sin(angle) * length * 0.5, y: c.y - cos(angle) * length * 0.5)
                p.move(to: c)
                p.addQuadCurve(to: tip, control: CGPoint(x: mid.x - nx, y: mid.y - ny))
                p.addQuadCurve(to: c, control: CGPoint(x: mid.x + nx, y: mid.y + ny))
                return p
            }
            for a in [-1.15, 1.15] { gc.stroke(petal(angle: a, length: s * 0.36, width: s * 0.11), with: .color(color), style: style) }
            for a in [-0.6, 0.6] { gc.stroke(petal(angle: a, length: s * 0.44, width: s * 0.13), with: .color(color), style: style) }
            gc.stroke(petal(angle: 0, length: s * 0.5, width: s * 0.14), with: .color(color), style: style)
            var water = Path()
            water.move(to: CGPoint(x: c.x - s * 0.36, y: c.y + s * 0.08))
            water.addQuadCurve(to: CGPoint(x: c.x + s * 0.36, y: c.y + s * 0.08), control: CGPoint(x: c.x, y: c.y + s * 0.2))
            gc.stroke(water, with: .color(color), style: style)
        }
    }
}
