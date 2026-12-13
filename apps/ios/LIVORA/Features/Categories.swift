import SwiftUI

struct Categories: View {
    @Environment(Store.self) var store
    @State var draft = ""
    var body: some View {
        List {
            Section("Add to the category picker") {
                TextField("New category", text: $draft)
                Button("Add category") {
                    let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty, name.count <= 60 else {
                        store.error = "Choose a name up to 60 characters."
                        return
                    }
                    let known = FinanceCatalog.categories + store.items("categories").map(\.title)
                    guard !known.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else {
                        store.error = "Already in your list."
                        return
                    }
                    store.save(Entry("categories", title: name))
                    draft = ""
                }.disabled(draft.isEmpty)
            }
            Section("Custom") {
                ForEach(store.items("categories")) { item in
                    Text(item.title).swipeActions { Button("Remove", role: .destructive) { store.remove(item) } }
                }
                Text("Removing a suggestion leaves previous transactions unchanged.").font(.footnote)
            }
            Section("Standard") { ForEach(FinanceCatalog.categories, id: \.self) { Text($0) } }
        }.navigationTitle("Expense categories")
    }
}
