import SwiftUI

struct FocusView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var focus: FocusTimerEngine
    @EnvironmentObject var sceneStore: SavedSceneStore
    @EnvironmentObject var lang: LanguageManager

    @State private var selectedRoutine: FocusRoutineKind = .pomodoro
    @State private var newSceneName: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Routine cards
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Akıllı Zamanlayıcılar & Otomasyon", "Focus Timers & Lighting Routines"))
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(.white)

                    HStack(spacing: 10) {
                        ForEach(FocusRoutineKind.allCases) { kind in
                            let active = (selectedRoutine == kind)
                            Button {
                                selectedRoutine = kind
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: kind.icon)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(active ? .black : .cyan)
                                        Spacer()
                                        if focus.isRunning && focus.routine == kind {
                                            Circle()
                                                .fill(Color.green)
                                                .frame(width: 8, height: 8)
                                        }
                                    }
                                    Text(kind.title)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(active ? .black : .white)
                                    Text(kind.subtitle)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(active ? .black.opacity(0.7) : .white.opacity(0.55))
                                        .lineLimit(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(active ? Color.white : Color.white.opacity(0.055))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .stroke(Color.white.opacity(active ? 0 : 0.08), lineWidth: 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Active timer stage & presets
                    VStack(spacing: 14) {
                        HStack(alignment: .center, spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(focus.isRunning ? focus.formattedRemaining : selectedRoutine.title)
                                    .font(.system(size: focus.isRunning ? 30 : 18, weight: .black, design: .monospaced))
                                    .foregroundStyle(.white)
                                Text(focus.isRunning ? focus.statusText : L("Süre seçip hemen başlat:", "Pick a duration to start:"))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.6))
                            }

                            Spacer()

                            if focus.isRunning {
                                Button {
                                    focus.stop()
                                } label: {
                                    Label(L("Durdur", "Stop"), systemImage: "stop.fill")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 9)
                                        .background(Capsule().fill(Color.pink))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if focus.isRunning {
                            LiveStripBar(colors: focus.previewBuffer, height: 18)
                        }

                        // Quick duration start pills
                        HStack(spacing: 8) {
                            ForEach(durationOptions(for: selectedRoutine), id: \.label) { opt in
                                Button {
                                    focus.start(routine: selectedRoutine, minutes: opt.mins, breakMins: opt.breakMins)
                                } label: {
                                    Text(opt.label)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(Color.white.opacity(0.09))
                                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Color.white.opacity(0.045))
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                    )
                }

                Divider().overlay(Color.white.opacity(0.08))

                // Saved Scenes section
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("Kayıtlı Sahneler & Favoriler", "Saved Scenes & Favorites"))
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(.white)
                            Text(L("Şu anki renk, bölge boyaması veya animasyonu tek tıkla geri çağırmak için kaydet.", "Save your current color, 20-zone layout, or animation for one-click recall."))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Spacer()
                    }

                    // Save current scene bar
                    HStack(spacing: 10) {
                        TextField(L("Sahne adı (ör. Gece Kodlama)...", "Scene name (e.g. Late Night Coding)..."), text: $newSceneName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.white.opacity(0.07))
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                            )

                        Button {
                            let clean = newSceneName.trimmingCharacters(in: .whitespacesAndNewlines)
                            let name = clean.isEmpty ? "Sahne \(sceneStore.scenes.count + 1)" : clean
                            let captured = ble.captureCurrentScene(named: name)
                            sceneStore.add(captured)
                            newSceneName = ""
                        } label: {
                            Label(L("Mevcut Işığı Kaydet", "Save Current Look"), systemImage: "bookmark.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    }

                    // Saved scenes grid
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(sceneStore.scenes) { scene in
                            HStack(spacing: 10) {
                                Button {
                                    ble.applySavedScene(scene)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: scene.previewSwatches.map(\.swiftUIColor),
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(height: 8)
                                        HStack {
                                            Text(scene.name)
                                                .font(.system(size: 12.5, weight: .bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(sceneKindLabel(scene.kind))
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundStyle(.white.opacity(0.5))
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    sceneStore.remove(id: scene.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.4))
                                }
                                .buttonStyle(.plain)
                                .help("Sahneyi sil")
                            }
                            .padding(11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(0.055))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
    }

    private func durationOptions(for routine: FocusRoutineKind) -> [(label: String, mins: Int, breakMins: Int)] {
        switch routine {
        case .pomodoro:
            return [
                (L("Hızlı · 10 / 2 dk", "Quick · 10 / 2 min"), 10, 2),
                (L("Klasik · 25 / 5 dk", "Classic · 25 / 5 min"), 25, 5),
                (L("Derin · 50 / 10 dk", "Deep · 50 / 10 min"), 50, 10)
            ]
        case .sleepFade:
            return [
                (L("5 dk Sönüm", "5 min Fade"), 5, 1),
                (L("15 dk Sönüm", "15 min Fade"), 15, 1),
                (L("30 dk Sönüm", "30 min Fade"), 30, 1),
                (L("60 dk Sönüm", "60 min Fade"), 60, 1)
            ]
        case .sunrise:
            return [
                (L("Hızlı · 1 dk", "Quick · 1 min"), 1, 1),
                (L("Yumuşak · 5 dk", "Soft · 5 min"), 5, 1),
                (L("Doğal · 15 dk", "Natural · 15 min"), 15, 1)
            ]
        }
    }

    private func sceneKindLabel(_ kind: SavedScene.Kind) -> String {
        switch kind {
        case .solid: return L("Sabit", "Solid")
        case .segments: return L("20 Bölge", "20 Zones")
        case .animation: return L("Animasyon", "Scene")
        }
    }
}
