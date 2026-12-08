import SwiftUI

struct MoodColorPickerView: View {
    @ObservedObject private var theme = MoodThemeManager.shared
    @ObservedObject private var player = AudioPlayerManager.shared
    @State private var hexInput: String = ""
    @State private var addonSaved = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mood Studio")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)
                    Text("Change nikAA's background color to match your mood.")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }

                // Custom Any-Color Picker Card
                VStack(alignment: .leading, spacing: 16) {
                    Text("Pick Any Color")
                        .font(.headline)
                        .foregroundStyle(theme.primaryText)

                    ColorPicker(
                        "Background Color",
                        selection: Binding(
                            get: { theme.backgroundColor },
                            set: { theme.setCustomBackground($0) }
                        ),
                        supportsOpacity: false
                    )
                    .foregroundStyle(theme.primaryText)

                    ColorPicker(
                        "Accent / Glow Color",
                        selection: $theme.accentColor,
                        supportsOpacity: false
                    )
                    .foregroundStyle(theme.primaryText)

                    HStack(spacing: 10) {
                        TextField("Hex (e.g. #1A0F2E)", text: $hexInput)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(theme.glassFill, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(theme.primaryText)

                        Button("Apply") {
                            let cleaned = hexInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !cleaned.isEmpty else { return }
                            theme.setCustomBackground(Color(hex: cleaned))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 12))
                    }

                    Text("Current: \(theme.backgroundHex)")
                        .font(.caption.monospaced())
                        .foregroundStyle(theme.secondaryText)
                }
                .padding(18)
                .liquidGlass(cornerRadius: 24)

                // Mood Presets Grid
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mood Presets")
                        .font(.headline)
                        .foregroundStyle(theme.primaryText)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(MoodPreset.allPresets) { preset in
                            let isSelected = theme.selectedPresetId == preset.id
                            Button {
                                theme.applyPreset(preset)
                                hexInput = preset.hex
                            } label: {
                                HStack(spacing: 10) {
                                    Circle()
                                        .fill(preset.color)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .stroke(preset.accentColor, lineWidth: 2.5)
                                        )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(preset.emoji) \(preset.name)")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(theme.primaryText)
                                            .lineLimit(1)
                                        Text(preset.hex)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(theme.secondaryText)
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .liquidGlass(cornerRadius: 18)
                                .overlay {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .stroke(theme.accentColor, lineWidth: 2)
                                    }
                                }
                            }
                        }
                    }
                }

                // Liquid Glass Tuning
                VStack(alignment: .leading, spacing: 14) {
                    Text("Liquid Glass Tuning")
                        .font(.headline)
                        .foregroundStyle(theme.primaryText)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Ambient Glow")
                            Spacer()
                            Text("\(Int(theme.glowIntensity * 100))%")
                        }
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        Slider(value: $theme.glowIntensity, in: 0...1)
                            .tint(theme.accentColor)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Glass Frost")
                            Spacer()
                            Text("\(Int(theme.glassOpacity * 100))%")
                        }
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        Slider(value: $theme.glassOpacity, in: 0.05...0.45)
                            .tint(theme.accentColor)
                    }
                }
                .padding(18)
                .liquidGlass(cornerRadius: 24)

                // LastWave Lossless Addon URL
                VStack(alignment: .leading, spacing: 12) {
                    Text("LastWave Lossless Addon URL")
                        .font(.headline)
                        .foregroundStyle(theme.primaryText)
                    Text("Optional: paste your personal Lossless Addon / ClashFLAC URL for 24-bit FLAC.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)

                    TextField("https://your-lossless-addon.example.com", text: $player.losslessAddonURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(theme.glassFill, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(theme.primaryText)
                }
                .padding(18)
                .liquidGlass(cornerRadius: 24)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 160)
        }
        .onAppear {
            hexInput = theme.backgroundHex
        }
    }
}
