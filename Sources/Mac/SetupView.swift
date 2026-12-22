import SwiftUI

/// First-run questions, asked before the first scan. One setting per step, with the
/// recommended choice already selected.
struct SetupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var step = 0

    private var setting: MatchingSetting { MatchingSetting.allCases[step] }
    private var isLastStep: Bool { step == MatchingSetting.allCases.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            VStack(spacing: 8) {
                Text("Step \(step + 1) of \(MatchingSetting.allCases.count)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(setting.question)
                    .font(.system(size: 28, weight: .bold))
                Text(setting.detail)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
            }

            HStack(alignment: .top, spacing: 16) {
                ForEach(setting.options) { option in
                    OptionCard(
                        setting: setting,
                        option: option,
                        isSelected: setting.nearestOption(to: model.value(of: setting)).level == option.level
                    ) {
                        model.setValue(option.value, of: setting)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 860)
            .padding(.top, 32)

            Spacer(minLength: 20)

            HStack {
                Button(step == 0 ? "Cancel" : "Back") {
                    if step == 0 { model.isSettingUp = false } else { step -= 1 }
                }
                .secondaryButton()
                Spacer()
                Text("You can change this later under Matching.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(isLastStep ? "Start Scan" : "Continue") {
                    if isLastStep { model.finishSetup() } else { step += 1 }
                }
                .primaryButton()
                .keyboardShortcut(.defaultAction)
            }
            .frame(maxWidth: 860)
        }
        .padding(.horizontal, 40)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas)
    }
}

private struct OptionCard: View {
    let setting: MatchingSetting
    let option: MatchingOption
    let isSelected: Bool
    let select: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 0) {
                MatchingExample(setting: setting, level: option.level)
                    .frame(maxWidth: .infinity)
                    .frame(height: 130)
                HStack {
                    Text(option.title).font(.headline)
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.tertiary))
                }
                .padding(.top, 14)
                Text(option.example)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                if option.level == setting.recommendedLevel {
                    Text("Recommended")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(isSelected ? Theme.accent : Theme.hairline, lineWidth: isSelected ? 2.5 : 1))
            .contentShape(shape)
        }
        .bareButton(cornerRadius: 14)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
