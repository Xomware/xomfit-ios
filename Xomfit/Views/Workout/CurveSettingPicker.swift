import SwiftUI

/// Five-segment SmartStrength setting picker for focus mode, with the overload
/// region and peg/lever placement of the chosen setting underneath.
struct CurveSettingPicker: View {
    let setting: Int?
    let loading: Machine.Loading
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.tight) {
            HStack(spacing: Theme.Spacing.tight) {
                Text("SETTING")
                    .font(Theme.fontSmall)
                    .foregroundStyle(Theme.textSecondary)
                ForEach(Array(CurveSetting.all), id: \.self) { value in
                    Button {
                        Haptics.selection()
                        onChange(value)
                    } label: {
                        Text("\(value)")
                            .font(.subheadline.weight(.bold).monospaced())
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .foregroundStyle(setting == value ? Theme.background : Theme.textPrimary)
                            .background(setting == value ? Theme.accent : Theme.surface)
                            .clipShape(.rect(cornerRadius: Theme.cornerRadiusSmall))
                    }
                    .accessibilityLabel("Setting \(value), \(CurveSetting.region(value)) range")
                    .accessibilityAddTraits(setting == value ? .isSelected : [])
                }
            }
            Text(setting.map { "\(CurveSetting.region($0)) range · \(CurveSetting.placement($0, loading: loading))" }
                 ?? "Pick the setting you're using")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}
