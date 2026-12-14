import SwiftData
import SwiftUI

// MARK: - Champs

/// Menu de choix d'une unité (g, kg, pièce…).
struct UnitPicker: View {
    @Environment(\.theme) private var theme
    @Binding var unit: GroceryUnit

    var body: some View {
        Menu {
            Picker("Unité", selection: $unit) {
                ForEach(GroceryUnit.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Text(unit.label).font(.system(size: 13)).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 8))
            }
            .foregroundStyle(theme.palette.textPrimary.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// Champ numérique (virgule décimale à la française).
struct QuantityField: View {
    var placeholder = "Qté"
    @Binding var value: Double
    var width: CGFloat = 70

    var body: some View {
        TextField(placeholder, value: $value, format: .number.locale(AppLocale.current))
            .textFieldStyle(ThemedFieldStyle())
            .multilineTextAlignment(.trailing)
            .frame(width: width)
            #if os(iOS)
            .keyboardType(.decimalPad)
            #endif
    }
}

/// Ligne d'ajout rapide : nom, quantité, unité, bouton +.
struct QuickAddItemRow: View {
    var placeholder = "Ajouter un article"
    var onAdd: (String, Double, GroceryUnit) -> Void
    @State private var name = ""
    @State private var quantity = 0.0
    @State private var unit = GroceryUnit.piece
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $name)
                .textFieldStyle(ThemedFieldStyle())
                .focused($focused)
                .onSubmit(add)
            QuantityField(value: $quantity, width: 60)
            UnitPicker(unit: $unit)
            RoundAddButton(size: 30, action: add)
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.4 : 1)
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private func add() {
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed, max(quantity, 0), unit)
        name = ""
        quantity = 0
        focused = true
    }
}

/// − 2 pers. + : nombre de personnes d'un repas.
struct PeopleStepper: View {
    @Environment(\.theme) private var theme
    @Binding var people: Int

    var body: some View {
        HStack(spacing: 2) {
            button("minus") { people = max(1, people - 1) }
            HStack(spacing: 2) {
                Image(systemName: "person.fill").font(.system(size: 9))
                Text("\(people)").font(.system(size: 12, weight: .semibold)).monospacedDigit()
            }
            .frame(minWidth: 30)
            button("plus") { people = min(30, people + 1) }
        }
        .padding(2)
        .background(Capsule().fill(theme.palette.card.opacity(1).color))
        .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
        .help("Nombre de personnes : les quantités de la recette s'adaptent")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(people) personnes")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: people = min(30, people + 1)
            case .decrement: people = max(1, people - 1)
            @unknown default: break
            }
        }
    }

    private func button(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .frame(width: 20, height: 20)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.palette.textSecondary.color)
    }
}

// MARK: - Fiche d'un aliment

struct GroceryItemEditor: View {
    var title: String
    var subtitle: String? = nil
    var initialName = ""
    var initialQuantity = 0.0
    var initialUnit = GroceryUnit.piece
    var onSave: (String, Double, GroceryUnit) -> Void
    var onDelete: (() -> Void)? = nil

    @State private var name = ""
    @State private var quantity = 0.0
    @State private var unit = GroceryUnit.piece
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: title,
                      canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: { onSave(name.trimmingCharacters(in: .whitespaces), max(quantity, 0), unit) },
                      onDelete: onDelete) {
            if let subtitle { SecondaryText(subtitle, size: 13) }
            FieldLabel("Aliment")
            TextField("Ex. : lait, pain, tomates", text: $name).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Quantité")
            HStack(spacing: 8) {
                QuantityField(value: $quantity, width: 100)
                UnitPicker(unit: $unit)
                Spacer()
            }
            SecondaryText("Laisse 0 si la quantité n'a pas d'importance.", size: 11)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = initialName
            quantity = initialQuantity
            unit = initialUnit
        }
    }
}

// MARK: - Éditeur de recette

struct RecipeEditor: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var recipe: Recipe?

    private struct Draft: Identifiable {
        var id = UUID()
        var name = ""
        var quantity = 0.0
        var unit = GroceryUnit.g
    }

    @State private var name = ""
    @State private var servings = 2
    @State private var notes = ""
    @State private var drafts: [Draft] = []
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: recipe == nil ? "Nouvelle recette" : "Modifier la recette",
                      canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: recipe.map { r in { context.delete(r) } }) {
            FieldLabel("Nom")
            TextField("Ex. : lasagnes, crêpes, salade de quinoa", text: $name).textFieldStyle(ThemedFieldStyle())

            FieldLabel("Quantités prévues pour")
            Stepper(value: $servings, in: 1...30) {
                Text("\(servings) personne\(servings > 1 ? "s" : "")").font(.system(size: 14))
            }

            FieldLabel("Ingrédients")
            VStack(spacing: 8) {
                ForEach($drafts) { $draft in
                    HStack(spacing: 8) {
                        TextField("Ingrédient", text: $draft.name).textFieldStyle(ThemedFieldStyle())
                        QuantityField(value: $draft.quantity, width: 64)
                        UnitPicker(unit: $draft.unit)
                        Button {
                            drafts.removeAll { $0.id == draft.id }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(theme.palette.danger.color)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Retirer l'ingrédient")
                    }
                }
            }
            Button("Ajouter un ingrédient", systemImage: "plus") { drafts.append(Draft()) }
                .buttonStyle(SoftButtonStyle())
            SecondaryText("Quantité à 0 = non précisée (sel, épices…). Les quantités s'adaptent au nombre de personnes de chaque repas.", size: 11)

            FieldLabel("Préparation / notes")
            TextField("Étapes, astuces (facultatif)", text: $notes, axis: .vertical)
                .lineLimit(3...8)
                .textFieldStyle(ThemedFieldStyle())
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let recipe else {
            drafts = [Draft(), Draft()]
            return
        }
        name = recipe.name
        servings = recipe.servings
        notes = recipe.notes
        drafts = recipe.sortedIngredients.map { Draft(name: $0.name, quantity: $0.quantity, unit: $0.unit) }
    }

    private func save() {
        let target = recipe ?? Recipe(name: "")
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.servings = servings
        target.notes = notes
        if recipe == nil { context.insert(target) }
        for old in target.ingredients ?? [] { context.delete(old) }
        let kept = drafts.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        for (i, draft) in kept.enumerated() {
            let ingredient = RecipeIngredient(name: draft.name.trimmingCharacters(in: .whitespaces),
                                              quantity: max(draft.quantity, 0), unit: draft.unit, order: i)
            context.insert(ingredient)
            ingredient.recipe = target
        }
    }
}
