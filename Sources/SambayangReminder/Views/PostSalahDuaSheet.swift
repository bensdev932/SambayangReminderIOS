import SwiftUI
import UIKit
import SambayangDomain

struct PostSalahDuaSheet: View {
    let isDark: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var tasbih = TasbihCounterState()

    var body: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let bgColor = AppTheme.background(isDark: isDark)

        VStack(spacing: 0) {
            // Header row matching PostSalahDuaModal
            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: "#F59E0B").opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.amber600)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Post-Salah Du'a & Adhkar")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(primaryText)
                        Text("Authentic Sunnah Supplications")
                            .font(.system(size: 12))
                            .foregroundStyle(secondaryText)
                    }
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(primaryText)
                        .frame(width: 34, height: 34)
                        .background(
                            Color(hex: isDark ? "#1E293B" : "#E2E8F0"),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close post-salah modal")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // 1. Istighfar & As-Salam
                    stepCard(number: "1", title: "Istighfar & As-Salam", ref: "Sahih Muslim 591", primaryText: primaryText) {
                        VStack(spacing: 10) {
                            arabicBlock(
                                arabic: PostSalahContent.istighfarArabic,
                                translit: PostSalahContent.istighfarTranslit,
                                meaning: PostSalahContent.istighfarMeaning,
                                secondaryText: secondaryText,
                                isLarge: true
                            )
                            Divider()
                                .overlay(Color(hex: "#64748B").opacity(0.25))
                            arabicBlock(
                                arabic: PostSalahContent.salamArabic,
                                translit: PostSalahContent.salamTranslit,
                                meaning: PostSalahContent.salamMeaning,
                                secondaryText: secondaryText,
                                isLarge: false
                            )
                        }
                    }

                    // 2. Du'a for Worship & Gratitude
                    stepCard(number: "2", title: "Du'a for Remembrance & Worship", ref: "Abu Dawud 1522", primaryText: primaryText) {
                        arabicBlock(
                            arabic: PostSalahContent.worshipDuaArabic,
                            translit: PostSalahContent.worshipDuaTranslit,
                            meaning: PostSalahContent.worshipDuaMeaning,
                            secondaryText: secondaryText,
                            isLarge: true
                        )
                    }

                    // 3. Ayat al-Kursi (2:255)
                    stepCard(number: "3", title: "Ayat al-Kursi (2:255)", ref: "An-Nasa'i", primaryText: primaryText) {
                        VStack(spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.shield")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.emerald600)
                                Text(PostSalahContent.ayatAlKursiVirtue)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.emerald600)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(AppTheme.emerald500.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

                            Text(PostSalahContent.ayatAlKursiArabic)
                                .font(.system(size: 20, weight: .medium))
                                .multilineTextAlignment(.trailing)
                                .lineSpacing(8)
                                .foregroundStyle(Color(hex: isDark ? "#F8FAFC" : "#1E293B"))
                                .frame(maxWidth: .infinity, alignment: .trailing)

                            Text(PostSalahContent.ayatAlKursiMeaning)
                                .font(.system(size: 12.5))
                                .italic()
                                .foregroundStyle(secondaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    // 4. Interactive 33x Tasbih Counter
                    tasbihCard(primaryText: primaryText, secondaryText: secondaryText)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
        }
        .background(bgColor.ignoresSafeArea())
    }

    @ViewBuilder
    private func stepCard<Content: View>(
        number: String,
        title: String,
        ref: String,
        primaryText: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(number)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(AppTheme.amber600, in: Circle())
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(primaryText)
                Spacer()
                Text(ref)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.amber600)
            }
            content()
        }
        .padding(16)
        .background(
            Color(hex: isDark ? "#131C2E" : "#FFFFFF"),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: isDark ? "#1E293B" : "#E2E8F0"), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func arabicBlock(
        arabic: String,
        translit: String,
        meaning: String,
        secondaryText: Color,
        isLarge: Bool
    ) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            Text(arabic)
                .font(.system(size: isLarge ? 22 : 19, weight: .bold))
                .foregroundStyle(AppTheme.amber600)
                .multilineTextAlignment(.trailing)
                .lineSpacing(6)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Text(translit)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(meaning)
                .font(.system(size: 12.5))
                .italic()
                .foregroundStyle(secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func tasbihCard(primaryText: Color, secondaryText: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("4")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(AppTheme.amber600, in: Circle())
                Text("33x Tasbih Counter")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(primaryText)
                Spacer()
                Button {
                    tasbih.reset()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Reset")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppTheme.amber600)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reset tasbih counter")
            }

            // Stage Pills Row
            HStack(spacing: 6) {
                stagePill(
                    text: "SubhanAllah (\(tasbih.subhanallahCount)/33)",
                    active: tasbih.stage == .subhanallah,
                    done: tasbih.subhanallahCount >= 33
                )
                stagePill(
                    text: "Alhamdulillah (\(tasbih.alhamdulillahCount)/33)",
                    active: tasbih.stage == .alhamdulillah,
                    done: tasbih.alhamdulillahCount >= 33
                )
                stagePill(
                    text: "Allahu Akbar (\(tasbih.allahuakbarCount)/33)",
                    active: tasbih.stage == .allahuakbar,
                    done: tasbih.allahuakbarCount >= 33
                )
            }

            if tasbih.stage != .completed {
                Button {
                    let stageCompleted = tasbih.increment()
                    if stageCompleted {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    } else {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                } label: {
                    VStack(spacing: 8) {
                        Text(tasbih.stage.arabic)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.amber600)
                        Text(tasbih.stage.transliteration)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(primaryText)
                        Text(tasbih.stage.meaning)
                            .font(.system(size: 12))
                            .foregroundStyle(secondaryText)

                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("\(tasbih.currentCount)")
                                .font(.system(size: 32, weight: .heavy))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                            Text("/ 33")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .frame(width: 112, height: 112)
                        .background(AppTheme.amber600, in: Circle())
                        .padding(.vertical, 6)

                        Text("Tap to count (+1)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.amber600)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        Color(hex: isDark ? "#0F172A" : "#FFFBEB"),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(AppTheme.amber500.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tap to recite \(tasbih.stage.transliteration), count is \(tasbih.currentCount) of 33")
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(AppTheme.emerald500)
                    Text(PostSalahContent.sealTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(primaryText)
                    Text(PostSalahContent.sealArabic)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppTheme.amber600)
                        .multilineTextAlignment(.center)
                    Text(PostSalahContent.sealTranslit)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(primaryText)
                        .multilineTextAlignment(.center)
                    Text(PostSalahContent.sealReward)
                        .font(.system(size: 12))
                        .italic()
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.center)
                    Button {
                        tasbih.reset()
                    } label: {
                        Text("Start Again")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(AppTheme.emerald600, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(
                    Color(hex: isDark ? "#0F1F18" : "#ECFDF5"),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }

            Text("Total Progress: \(tasbih.totalCompleted) / 99 completed")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(16)
        .background(
            Color(hex: isDark ? "#131C2E" : "#FFFFFF"),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(hex: isDark ? "#1E293B" : "#E2E8F0"), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func stagePill(text: String, active: Bool, done: Bool) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .foregroundStyle(
                done ? AppTheme.emerald600 : (active ? AppTheme.amber600 : AppTheme.secondaryText(isDark: isDark))
            )
            .background(
                done ? AppTheme.emerald500.opacity(0.14) : (active ? AppTheme.amber500.opacity(0.16) : Color.gray.opacity(0.10)),
                in: RoundedRectangle(cornerRadius: 8)
            )
    }
}
