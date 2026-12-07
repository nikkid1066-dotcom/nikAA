import SwiftUI

struct QueueSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        NavigationStack {
            ZStack {
                MoodAmbientBackdrop()

                if player.queue.isEmpty {
                    Text("Your queue is empty.")
                        .foregroundStyle(theme.secondaryText)
                } else {
                    List {
                        ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                            Button {
                                player.play(track: track, in: player.queue)
                            } label: {
                                HStack(spacing: 12) {
                                    ArtworkView(url: track.artworkURL, cornerRadius: 8)
                                        .frame(width: 44, height: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(index == player.currentIndex ? theme.accentColor : theme.primaryText)
                                            .lineLimit(1)
                                        Text(track.artist)
                                            .font(.caption)
                                            .foregroundStyle(theme.secondaryText)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if index == player.currentIndex {
                                        Image(systemName: "waveform")
                                            .foregroundStyle(theme.accentColor)
                                    }
                                }
                            }
                            .listRowBackground(Color.clear)
                        }
                        .onDelete(perform: player.removeFromQueue)
                        .onMove(perform: player.moveInQueue)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Up Next")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton().foregroundStyle(theme.accentColor)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(theme.accentColor)
                }
            }
        }
    }
}

struct EqualizerSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        NavigationStack {
            ZStack {
                MoodAmbientBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        Toggle("15-Band Parametric Equalizer", isOn: $player.eqEnabled)
                            .tint(theme.accentColor)
                            .foregroundStyle(theme.primaryText)
                            .padding(16)
                            .liquidGlass(cornerRadius: 20)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(EQPreset.presets) { preset in
                                    let isSelected = player.selectedEQPreset.id == preset.id
                                    Button {
                                        player.applyEQPreset(preset)
                                    } label: {
                                        Text(preset.name)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(isSelected ? .white : theme.primaryText)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 9)
                                            .background {
                                                if isSelected {
                                                    Capsule().fill(theme.accentColor)
                                                } else {
                                                    Capsule().fill(theme.glassFill)
                                                }
                                            }
                                    }
                                }
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(0..<15, id: \.self) { index in
                                    VStack(spacing: 8) {
                                        Text(String(format: "%+.0f", player.eqBands[index]))
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(theme.secondaryText)

                                        Slider(
                                            value: Binding(
                                                get: { Double(player.eqBands[index]) },
                                                set: { player.eqBands[index] = Float($0) }
                                            ),
                                            in: -12...12
                                        )
                                        .tint(theme.accentColor)
                                        .frame(width: 120)
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 34, height: 130)

                                        Text(EQPreset.frequencies[index])
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(theme.primaryText)
                                    }
                                }
                            }
                            .padding(.vertical, 16)
                            .padding(.horizontal, 12)
                        }
                        .liquidGlass(cornerRadius: 24)
                        .opacity(player.eqEnabled ? 1.0 : 0.45)
                        .disabled(!player.eqEnabled)

                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Automix Transitions", isOn: $player.automixEnabled)
                                .tint(theme.accentColor)
                                .foregroundStyle(theme.primaryText)

                            HStack {
                                Text("Crossfade")
                                Spacer()
                                Text("\(Int(player.crossfadeSeconds))s")
                            }
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)

                            Slider(value: $player.crossfadeSeconds, in: 0...12, step: 1)
                                .tint(theme.accentColor)
                        }
                        .padding(16)
                        .liquidGlass(cornerRadius: 20)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Audio & Equalizer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(theme.accentColor)
                }
            }
        }
    }
}
