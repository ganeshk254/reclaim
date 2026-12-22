import SwiftUI

/// First-run questions, one per screen, with the recommended choice already selected.
struct PhoneSetupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var step = 0

    private var setting: MatchingSetting { MatchingSetting.allCases[step] }
    private var isLastStep: Bool { step == MatchingSetting.allCases.count - 1 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(setting.question)
                    .font(.title.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(setting.detail)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                ForEach(setting.options) { option in
                    PhoneOptionRow(
                        setting: setting,
                        option: option,
                        isSelected: setting.nearestOption(to: model.value(of: setting)).level == option.level
                    ) {
                        model.setValue(option.value, of: setting)
                    }
                }
                Text("You can change this later under Matching.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .padding(20)
        }
        .id(step)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button(step == 0 ? "Cancel" : "Back") {
                    if step == 0 { model.isSettingUp = false } else { step -= 1 }
                }
                Spacer()
                Text("Step \(step + 1) of \(MatchingSetting.allCases.count)").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Theme.canvas)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                if isLastStep { model.finishSetup() } else { step += 1 }
            } label: {
                Text(isLastStep ? "Start Scan" : "Continue").frame(maxWidth: .infinity)
            }
            .primaryButton(large: true)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Theme.canvas)
        }
        .background(Theme.canvas)
    }
}

private struct PhoneOptionRow: View {
    let setting: MatchingSetting
    let option: MatchingOption
    let isSelected: Bool
    let select: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 14) {
                    MatchingExample(setting: setting, level: option.level)
                        .frame(width: 136, height: 74)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(option.title).font(.headline)
                        if option.level == setting.recommendedLevel {
                            Text("Recommended")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.tertiary))
                }
                Text(option.example)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(isSelected ? Theme.accent : Theme.hairline, lineWidth: isSelected ? 2.5 : 1))
            .contentShape(shape)
        }
        .bareButton(cornerRadius: 14)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
