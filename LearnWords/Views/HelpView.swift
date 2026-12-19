import SwiftUI

struct HelpView: View {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(widgetSteps.enumerated()), id: \.offset) { pair in
                        HelpStep(number: pair.offset + 1, text: pair.element)
                            .brandRowBackground()
                    }
                } header: {
                    Text(L10n.t("help.widgetHeader"))
                }

                textSection(
                    header: "help.studyHeader",
                    keys: ["help.study1", "help.study2", "help.study3", "help.study4", "help.study5", "help.study6"],
                    footnote: false
                )

                Section {
                    Text(L10n.t("help.import1"))
                        .font(.footnote)
                        .brandRowBackground()
                    Text(L10n.t("help.import2"))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .brandRowBackground()
                } header: {
                    Text(L10n.t("help.importHeader"))
                }

                textSection(
                    header: "help.troubleHeader",
                    keys: ["help.trouble1", "help.trouble2", "help.trouble3", "help.trouble4"],
                    footnote: false
                )

                Section {
                    Text(L10n.t("help.install1"))
                        .font(.footnote)
                        .brandRowBackground()
                    Text(L10n.t("help.install2"))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .brandRowBackground()
                } header: {
                    Text(L10n.t("help.installHeader"))
                }

                Section {
                    Text(L10n.t("help.expiry"))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .brandRowBackground()
                } header: {
                    Text(L10n.t("help.expiryHeader"))
                }
            }
            .brandFormBackground()
            .navigationTitle(L10n.t("help.title"))
        }
    }

    private var widgetSteps: [String] {
        (1...6).map { L10n.t("help.widgetStep\($0)") }
    }

    private func textSection(header: String, keys: [String], footnote: Bool) -> some View {
        Section {
            ForEach(keys, id: \.self) { key in
                Text(L10n.t(key))
                    .brandRowBackground()
            }
        } header: {
            Text(L10n.t(header))
        }
    }
}

private struct HelpStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Theme.softFill)
                .clipShape(Circle())
            Text(text)
        }
        .padding(.vertical, 2)
    }
}
