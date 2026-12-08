import SwiftUI

struct LanguageMenu: View {
    @EnvironmentObject var language: LanguageManager
    var body: some View {
        Menu {
            ForEach(Language.allCases) { lang in
                Button {
                    language.current = lang
                } label: {
                    if lang == language.current {
                        Label(lang.displayName, systemImage: "checkmark")
                    } else {
                        Text(lang.displayName)
                    }
                }
            }
            Section("Coming soon") {
                ForEach(Language.upcoming, id: \.self) { name in
                    Button(name) {}.disabled(true)
                }
            }
        } label: {
            Image(systemName: "globe")
        }
    }
}
