import SwiftUI
import UIKit
import SambayangDomain

struct QiblaCompassSheet: View {
    let coords: GeoCoordinates
    let locationName: String
    let isLocationAuthorized: Bool
    let isDark: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var compass = IOSCompassHeadingService()
    @State private var continuousDialAngle: Double = 0
    @State private var continuousPointerAngle: Double = 0
    @State private var hasInitializedAngles = false
    @State private var isHapticLatched = false

    private var qiblaInfo: QiblaInfo {
        QiblaCalculator.compute(from: coords)
    }

    private var currentAlignment: QiblaAlignment? {
        guard let heading = compass.headingDegrees else { return nil }
        return QiblaCalculator.evaluateAlignment(
            qiblaBearing: qiblaInfo.bearingDegrees,
            headingDegrees: heading
        )
    }

    var body: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let bgColor = AppTheme.background(isDark: isDark)
        let info = qiblaInfo
        let alignment = currentAlignment
        let isAligned = alignment?.isAligned ?? false
        let ringColor = isAligned ? AppTheme.emerald500 : AppTheme.accent(isDark: isDark)

        VStack(spacing: 0) {
            // Header row
            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AppTheme.blue600.opacity(0.14))
                            .frame(width: 36, height: 36)
                        Image(systemName: "safari")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.blue600)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Qibla Direction")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(primaryText)
                        Text("Makkah Al-Mukarramah · \(locationName)")
                            .font(.system(size: 12))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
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
                .accessibilityLabel("Close Qibla compass modal")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if !isLocationAuthorized {
                        HStack(spacing: 8) {
                            Image(systemName: "location.slash")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppTheme.amber600)
                            Text("Using Manila fallback coordinates — enable Location access for exact local Qibla.")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(primaryText)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            Color(hex: isDark ? "#1E1B18" : "#FFFBEB"),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(hex: isDark ? "#78350F" : "#FDE68A"), lineWidth: 1)
                        )
                    }

                    if compass.isHeadingAvailable && compass.accuracyLevel.needsCalibration {
                        HStack(spacing: 10) {
                            Image(systemName: "gyroscope")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AppTheme.amber500)
                            Text("Low compass accuracy detected. Wave your iPhone in a slow figure-8 away from metal or cases.")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(primaryText)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            Color(hex: isDark ? "#1E1B18" : "#FFFBEB"),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(hex: isDark ? "#78350F" : "#FDE68A"), lineWidth: 1)
                        )
                    }

                    // Status Guidance Pill
                    HStack(spacing: 8) {
                        Image(systemName: isAligned ? "checkmark.seal.fill" : (compass.isHeadingAvailable ? "arrow.triangle.turn.up.right.diamond.fill" : "location.north.fill"))
                            .font(.system(size: 14, weight: .bold))
                        Text(
                            alignment?.guidanceText
                                ?? (compass.isHeadingAvailable
                                    ? "Calibrating Compass..."
                                    : "Qibla is at \(Int(info.bearingDegrees.rounded()))° \(info.cardinalDirection)")
                        )
                        .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(isAligned ? .white : ringColor)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(
                        isAligned ? AppTheme.emerald500 : ringColor.opacity(0.14),
                        in: Capsule()
                    )

                    // Two-Layer Adaptive Vector Compass (OBComapssView architecture)
                    ZStack {
                        // Subtle glow behind dial when facing Qibla
                        Circle()
                            .fill(isAligned ? AppTheme.emerald500.opacity(0.16) : ringColor.opacity(0.06))
                            .frame(width: 280, height: 280)

                        // Layer 1: Rotating Compass Dial (-heading)
                        CompassDialVector(isDark: isDark, ringColor: ringColor)
                            .frame(width: 260, height: 260)
                            .rotationEffect(.degrees(hasInitializedAngles ? continuousDialAngle : 0))

                        // Layer 2: Rotating Qibla Kaaba Pointer (bearing - heading)
                        QiblaPointerVector(isAligned: isAligned, accent: ringColor)
                            .frame(width: 260, height: 260)
                            .rotationEffect(
                                .degrees(
                                    compass.headingDegrees != nil && hasInitializedAngles
                                        ? continuousPointerAngle
                                        : info.bearingDegrees
                                )
                            )

                        // Fixed Top Lubber Marker (12 o'clock phone reference)
                        VStack {
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(isAligned ? AppTheme.emerald500 : primaryText)
                                .offset(y: -4)
                            Spacer()
                        }
                        .frame(width: 260, height: 280)
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "Qibla compass. Bearing \(Int(info.bearingDegrees.rounded())) degrees \(info.cardinalDirection). \(alignment?.guidanceText ?? "")"
                    )

                    // 3-Column Metrics Card
                    HStack(spacing: 10) {
                        metricTile(
                            title: "QIBLA",
                            value: "\(Int(info.bearingDegrees.rounded()))° \(info.cardinalDirection)",
                            valueColor: ringColor,
                            primaryText: primaryText,
                            secondaryText: secondaryText
                        )
                        metricTile(
                            title: compass.isUsingTrueNorth ? "TRUE HDG" : "MAG HDG",
                            value: compass.headingDegrees.map {
                                "\(Int($0.rounded()))° \(QiblaCalculator.cardinalDirection(for: $0))"
                            } ?? "—",
                            valueColor: primaryText,
                            primaryText: primaryText,
                            secondaryText: secondaryText
                        )
                        metricTile(
                            title: "DISTANCE",
                            value: "\(formattedNumber(info.distanceKm)) km",
                            valueColor: primaryText,
                            primaryText: primaryText,
                            secondaryText: secondaryText
                        )
                    }

                    // Accuracy Footer
                    HStack(spacing: 6) {
                        Circle()
                            .fill(compass.accuracyLevel.needsCalibration ? AppTheme.amber500 : AppTheme.emerald500)
                            .frame(width: 8, height: 8)
                        Text(compass.isHeadingAvailable ? compass.accuracyLevel.label : "Compass sensor unavailable on this device")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(secondaryText)
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
        }
        .background(bgColor.ignoresSafeArea())
        .onAppear {
            compass.start()
        }
        .onDisappear {
            compass.stop()
        }
        .onChange(of: compass.headingDegrees) { _, newHeading in
            guard let newHeading else { return }
            let eval = QiblaCalculator.evaluateAlignment(
                qiblaBearing: qiblaInfo.bearingDegrees,
                headingDegrees: newHeading
            )

            // Update angles continuously without 360-degree reverse whip
            if !hasInitializedAngles {
                continuousDialAngle = eval.dialRotationDegrees
                continuousPointerAngle = eval.pointerRotationDegrees
                hasInitializedAngles = true
            } else {
                let dialDelta = QiblaCalculator.signedDeltaDegrees(from: continuousDialAngle, to: eval.dialRotationDegrees)
                let ptrDelta = QiblaCalculator.signedDeltaDegrees(from: continuousPointerAngle, to: eval.pointerRotationDegrees)
                withAnimation(.easeOut(duration: 0.14)) {
                    continuousDialAngle += dialDelta
                    continuousPointerAngle += ptrDelta
                }
            }

            // Haptic confirmation on transitioning into ±5° Qibla alignment with ±8° hysteresis
            let absRel = abs(eval.relativeAngleDegrees)
            if absRel <= QiblaCalculator.defaultToleranceDegrees && !isHapticLatched {
                isHapticLatched = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } else if absRel > QiblaCalculator.releaseHysteresisDegrees {
                isHapticLatched = false
            }
        }
    }

    @ViewBuilder
    private func metricTile(
        title: String,
        value: String,
        valueColor: Color,
        primaryText: Color,
        secondaryText: Color
    ) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(secondaryText)
            Text(value)
                .font(.system(size: 15, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }

    private func formattedNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

private struct CompassDialVector: View {
    let isDark: Bool
    let ringColor: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(AppTheme.cardBackground(isDark: isDark))
                .overlay(
                    Circle()
                        .stroke(ringColor.opacity(0.65), lineWidth: 3)
                )

            // 72 degree tick marks every 5 degrees
            ForEach(0..<72, id: \.self) { index in
                let isMajor = index % 6 == 0
                Rectangle()
                    .fill(
                        index == 0
                            ? AppTheme.red500
                            : (isMajor ? AppTheme.primaryText(isDark: isDark).opacity(0.65) : AppTheme.secondaryText(isDark: isDark).opacity(0.3))
                    )
                    .frame(width: isMajor ? 2 : 1, height: isMajor ? 12 : 6)
                    .offset(y: -116)
                    .rotationEffect(.degrees(Double(index) * 5.0))
            }

            // Cardinal letters
            Group {
                Text("N")
                    .foregroundStyle(AppTheme.red500)
                    .offset(y: -86)
                Text("E")
                    .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                    .offset(x: 86)
                Text("S")
                    .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                    .offset(y: 86)
                Text("W")
                    .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                    .offset(x: -86)
            }
            .font(.system(size: 15, weight: .heavy))
        }
    }
}

private struct QiblaPointerVector: View {
    let isAligned: Bool
    let accent: Color

    var body: some View {
        ZStack {
            // Needle shaft + Kaaba badge at tip (pointing up at 0° in local frame)
            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isAligned ? AppTheme.emerald500 : AppTheme.amber600)
                        .frame(width: 28, height: 28)
                        .shadow(color: (isAligned ? AppTheme.emerald500 : AppTheme.amber500).opacity(0.5), radius: 6)
                    // Stylized Kaaba golden band
                    Rectangle()
                        .fill(Color(hex: "#FDE047"))
                        .frame(width: 22, height: 4)
                        .offset(y: -4)
                }
                .offset(y: 16)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [isAligned ? AppTheme.emerald500 : AppTheme.amber500, accent.opacity(0.25)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 4, height: 92)
                    .offset(y: 12)

                Spacer()
            }

            Circle()
                .fill(isAligned ? AppTheme.emerald500 : accent)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(.white, lineWidth: 2))
        }
    }
}
