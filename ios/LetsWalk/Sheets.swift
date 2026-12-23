import SwiftUI

struct FirstPaceSheet: View {
    let model: WalkModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How do you want to start?").font(.title2.bold())
            Text("Pick the pace for your first 3 minutes. You can change it later in Settings.")
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                choice(.slow, "Warm up first. The usual way.")
                choice(.fast, "Go brisk first, finish easy.")
            }
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(320), .large])
        .presentationBackground(Color(white: 0.09))
    }

    private func choice(_ pace: Pace, _ text: String) -> some View {
        let light = pace == .fast
        return Button { model.chooseFirstPace(pace) } label: {
            VStack(spacing: 4) {
                Text(pace.title).font(.system(size: 28, weight: .bold))
                Text(text).font(.subheadline).multilineTextAlignment(.center)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 124)
            .foregroundStyle(light ? Color.black : Color.white)
            .background(light ? Color.white : Color.black, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white, lineWidth: 2))
        }
        .accessibilityIdentifier("ask-\(pace.rawValue)")
    }
}

struct SettingsSheet: View {
    let model: WalkModel
    @State private var first: Pace
    @Environment(\.dismiss) private var dismiss

    init(model: WalkModel) {
        self.model = model
        _first = State(initialValue: model.firstPaceSetting)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings").font(.title2.bold())
                Text("First 3 minutes").foregroundStyle(.secondary)
                Picker("First 3 minutes", selection: $first) {
                    ForEach(Pace.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: first) { _, pace in model.chooseFirstPace(pace) }
                Text("Sound cues").foregroundStyle(.secondary).padding(.top, 8)
                Text("Cues play over your music, and keep playing with the screen locked. Learn them, so you never need to look:")
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    cue("Speed up", .fast)
                    cue("Slow down", .slow)
                }
                Button("Done") { dismiss() }.buttonStyle(MainButton()).padding(.top, 8)
            }
            .padding(24)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(white: 0.09))
    }

    private func cue(_ title: String, _ pace: Pace) -> some View {
        Button(title) { model.preview(pace) }
            .buttonStyle(QuietButton())
            .background(Color(white: 0.18), in: Capsule())
    }
}

struct GuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("How to pace it").font(.title2.bold())
                row("Slow, 3 minutes", "An easy stroll. You can chat freely and your breathing settles.", filled: false)
                row("Fast, 3 minutes", "Brisk, with longer steps and swinging arms. You can manage short sentences, but not a conversation.", filled: true)
                Text("Do five rounds, four or more days a week. Interval walking was developed by researchers at Shinshu University in Matsumoto, Japan.")
                Text("If you have a heart condition, are recovering from an injury or are new to exercise, check with your doctor first. Slow down or stop if you feel pain, dizziness or chest tightness.")
                Button("Got it") { dismiss() }.buttonStyle(MainButton())
            }
            .padding(24)
        }
        .presentationDetents([.large])
        .presentationBackground(Color(white: 0.09))
    }

    private func row(_ title: String, _ text: String, filled: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(filled ? Color.white : Color.clear).strokeBorder(.white, lineWidth: 2).frame(width: 20, height: 20).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text)
            }
        }
    }
}
