import SwiftUI

/// How Prime SmartStrength settings work and how XomFit uses them.
/// Source: primefitnessusa.com/pages/smart-strength-technology
struct CurveSettingsGuideSheet: View {
    let machine: Machine

    @Environment(\.dismiss) private var dismiss

    private var how: String {
        machine.loading == .plateLoaded
            ? "Move the plates between the pegs on the lever arm."
            : "Move the SmartCam lever to the numbered position."
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Each setting moves where in the rep the weight feels heaviest. \(how)")
                } header: {
                    Text("What the settings do")
                }
                Section {
                    ForEach(Array(CurveSetting.all), id: \.self) { setting in
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
                            Text("\(setting)")
                                .font(.headline.monospaced())
                                .foregroundStyle(Theme.accent)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(CurveSetting.region(setting)) range")
                                    .font(.subheadline.weight(.semibold))
                                Text(CurveSetting.placement(setting, loading: machine.loading))
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                } header: {
                    Text("Settings")
                } footer: {
                    if machine.loading == .plateLoaded {
                        Text("For 4 and 5, log the total weight across both pegs.")
                    }
                }
                Section {
                    Text("Prime's program does one set per setting: 1, 2, 3 for three sets, or 1 through 5 for five. Tap 3-set or 5-set on the exercise and XomFit tags your sets in that order.")
                } header: {
                    Text("Programs")
                }
                Section {
                    Text("The same weight is a different load at each setting, so XomFit tracks every setting on its own. Suggested weights and your previous numbers come from the last time you used that setting on this machine.")
                    Text("Tap the set number to change a set's setting.")
                } header: {
                    Text("How XomFit uses it")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(machine.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .tint(Theme.accent)
        }
    }
}
