import SwiftData
import SwiftUI

/// Onglet Courses : repas de la semaine, liste générée, recettes, stock et historique.
struct GroceriesView: View {
    enum Section: String, CaseIterable, Hashable {
        case week, list, recipes, stock, history

        var label: String {
            switch self {
            case .week: "Semaine"
            case .list: "Liste"
            case .recipes: "Recettes"
            case .stock: "Stock"
            case .history: "Historique"
            }
        }
    }

    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \PlannedMeal.createdAt) private var meals: [PlannedMeal]
    @Query(sort: \Recipe.name) private var recipes: [Recipe]
    @Query(sort: \PantryItem.name) private var pantry: [PantryItem]
    @Query(sort: \GroceryWeek.weekStart, order: .reverse) private var weeks: [GroceryWeek]
    @State private var section = Section.week
    @State private var week = Date.now.startOfWeek

    private var weekMeals: [PlannedMeal] {
        let end = week.adding(days: 7)
        return meals.filter { $0.day >= week && $0.day < end }
    }

    var body: some View {
        let lines = GroceryPlanner.shoppingList(needs: weekMeals.flatMap { $0.needs() }, stock: pantry.map(\.level))
        PageScroll {
            header(toBuy: lines.filter { !$0.isCovered }.count)
            switch section {
            case .week:
                MealPlanSection(week: week, meals: weekMeals, allMeals: meals, recipes: recipes)
            case .list:
                ShoppingListSection(week: week, lines: lines, weekMeals: weekMeals, pantry: pantry,
                                    record: weeks.first { $0.weekStart.isSameDay(as: week) })
            case .recipes:
                RecipesSection(recipes: recipes)
            case .stock:
                PantrySection(pantry: pantry)
            case .history:
                GroceryHistorySection(weeks: weeks.filter { $0.completedAt != nil })
            }
        }
        .onAppear {
            if let raw = LaunchArgs.value(after: "-section"), let s = Section(rawValue: raw) { section = s }
        }
    }

    @ViewBuilder
    private func header(toBuy: Int) -> some View {
        let pills = SegmentedPills(options: Section.allCases.map { s in
            (s, s == .list && toBuy > 0 ? "Liste · \(toBuy)" : s.label)
        }, selection: $section)
        let navigator = DateNavigator(title: DateRange.week(week), titleSize: compact ? 16 : 20,
                                      onPrevious: { withAnimation(.snappy) { week = week.adding(days: -7) } },
                                      onNext: { withAnimation(.snappy) { week = week.adding(days: 7) } },
                                      todayLabel: week.isSameDay(as: Date.now.startOfWeek) ? nil : "Cette semaine",
                                      onToday: { withAnimation(.snappy) { week = Date.now.startOfWeek } })
        let showsWeek = section == .week || section == .list
        if compact {
            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal) { pills }.scrollIndicators(.hidden)
                if showsWeek { navigator }
            }
        } else {
            HStack(spacing: 16) {
                pills
                if showsWeek { navigator }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Semaine

private struct MealTarget: Identifiable {
    var day: Date
    var slot: MealSlot
    var id: String { "\(day.timeIntervalSince1970)-\(slot.rawValue)" }
}

private struct MealPlanSection: View {
    @Environment(\.modelContext) private var context
    @Environment(\.isCompactLayout) private var compact
    var week: Date
    var meals: [PlannedMeal]
    var allMeals: [PlannedMeal]
    var recipes: [Recipe]
    @State private var addingItem: MealTarget?
    @State private var creatingRecipe = false

    private var previousWeekMeals: [PlannedMeal] {
        let start = week.adding(days: -7)
        return allMeals.filter { $0.day >= start && $0.day < week && $0.slot != .extra }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                SecondaryText("Choisis une recette ou ajoute des aliments pour chaque repas : la liste de courses se remplit toute seule.", size: 12)
                Spacer(minLength: 8)
                if meals.filter({ $0.slot != .extra }).isEmpty && !previousWeekMeals.isEmpty {
                    Button("Copier la semaine précédente", systemImage: "doc.on.doc", action: copyPreviousWeek)
                        .buttonStyle(SoftButtonStyle())
                }
                Button("Nouvelle recette", systemImage: "plus") { creatingRecipe = true }
                    .buttonStyle(SoftButtonStyle())
            }
            LazyVGrid(columns: compact ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(week.weekDays, id: \.self) { day in
                    DayMealsCard(day: day, meals: meals.filter { $0.day.isSameDay(as: day) && $0.slot != .extra },
                                 recipes: recipes,
                                 onAddItem: { addingItem = MealTarget(day: day, slot: $0) },
                                 onAddRecipe: addRecipe)
                }
            }
        }
        .sheet(item: $addingItem) { target in
            ThemeHost {
                GroceryItemEditor(title: "Ajouter un aliment",
                                  subtitle: "\(target.day.weekdayName) \(target.day.dayMonthShort) · \(target.slot.label)") { name, qty, unit in
                    addItem(name: name, quantity: qty, unit: unit, to: target)
                }
            }
        }
        .sheet(isPresented: $creatingRecipe) {
            ThemeHost { RecipeEditor(recipe: nil) }
        }
    }

    private func addRecipe(_ recipe: Recipe, day: Date, slot: MealSlot) {
        let meal = PlannedMeal(day: day, slot: slot, people: recipe.servings)
        context.insert(meal)
        meal.recipe = recipe
    }

    private func addItem(name: String, quantity: Double, unit: GroceryUnit, to target: MealTarget) {
        let meal = meals.first { $0.recipe == nil && $0.slot == target.slot && $0.day.isSameDay(as: target.day) }
            ?? { let m = PlannedMeal(day: target.day, slot: target.slot); context.insert(m); return m }()
        let item = MealItem(name: name, quantity: quantity, unit: unit)
        context.insert(item)
        item.meal = meal
    }

    private func copyPreviousWeek() {
        for old in previousWeekMeals {
            let copy = PlannedMeal(day: old.day.adding(days: 7), slot: old.slot, people: old.people)
            context.insert(copy)
            copy.recipe = old.recipe
            for item in old.sortedItems {
                let newItem = MealItem(name: item.name, quantity: item.quantity, unit: item.unit)
                context.insert(newItem)
                newItem.meal = copy
            }
        }
    }
}

private struct DayMealsCard: View {
    @Environment(\.theme) private var theme
    var day: Date
    var meals: [PlannedMeal]
    var recipes: [Recipe]
    var onAddItem: (MealSlot) -> Void
    var onAddRecipe: (Recipe, Date, MealSlot) -> Void

    var body: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(day.weekdayName).font(.system(size: 16, weight: .semibold))
                    SecondaryText(day.dayMonthShort, size: 12)
                    Spacer()
                    if day.isToday {
                        Text("Aujourd'hui")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.palette.onAccent.color)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(theme.palette.accent.color))
                    }
                }
                ForEach(MealSlot.meals) { slot in
                    SlotBlock(slot: slot, meals: meals.filter { $0.slot == slot }, recipes: recipes,
                              onAddItem: { onAddItem(slot) },
                              onAddRecipe: { onAddRecipe($0, day, slot) })
                }
            }
        }
    }
}

private struct SlotBlock: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var slot: MealSlot
    var meals: [PlannedMeal]
    var recipes: [Recipe]
    var onAddItem: () -> Void
    var onAddRecipe: (Recipe) -> Void

    var body: some View {
        let recipeMeals = meals.filter { $0.recipe != nil }
        let items = meals.filter { $0.recipe == nil }.flatMap(\.sortedItems)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: slot.icon).font(.system(size: 10))
                Text(slot.label).font(.system(size: 11, weight: .medium))
                Spacer()
                Menu {
                    if recipes.isEmpty {
                        Text("Aucune recette enregistrée")
                    } else {
                        Section("Choisir une recette") {
                            ForEach(recipes) { recipe in
                                Button(recipe.name) { onAddRecipe(recipe) }
                            }
                        }
                    }
                    Button("Ajouter un aliment…", systemImage: "plus", action: onAddItem)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(theme.palette.textSecondary.opacity(0.7).color)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Ajouter au \(slot.label.lowercased())")
            }
            .foregroundStyle(theme.palette.textSecondary.color)

            if recipeMeals.isEmpty && items.isEmpty {
                SecondaryText("Rien de prévu", size: 12)
            }
            ForEach(recipeMeals) { meal in
                RecipeMealRow(meal: meal)
            }
            if !items.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(items) { item in
                        ItemChip(item: item)
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.opacity(0.55).color))
    }
}

private struct RecipeMealRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Bindable var meal: PlannedMeal

    var body: some View {
        HStack(spacing: 8) {
            Text(meal.recipe?.name ?? "")
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 4)
            PeopleStepper(people: $meal.people)
            Button {
                withAnimation { context.delete(meal) }
            } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary.color)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Retirer \(meal.recipe?.name ?? "la recette")")
        }
    }
}

private struct ItemChip: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var item: MealItem

    var body: some View {
        HStack(spacing: 4) {
            Text(item.name).font(.system(size: 12))
            let qty = GroceryPlanner.describe(item.quantity, unit: item.unit)
            if !qty.isEmpty {
                Text(qty).font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary.color)
            }
            Button {
                let meal = item.meal
                let isLast = meal?.recipe == nil && (meal?.items ?? []).count <= 1
                withAnimation {
                    context.delete(item)
                    if isLast, let meal { context.delete(meal) }
                }
            } label: {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.palette.textSecondary.color)
            .accessibilityLabel("Retirer \(item.name)")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(theme.palette.card.opacity(1).color))
        .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
    }
}

// MARK: - Liste de courses

private struct ShoppingListSection: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Environment(\.isCompactLayout) private var compact
    var week: Date
    var lines: [ShoppingLine]
    var weekMeals: [PlannedMeal]
    var pantry: [PantryItem]
    var record: GroceryWeek?
    @State private var confirmFinish = false

    var body: some View {
        AdaptiveColumns {
            listCard.frame(maxWidth: .infinity)
            VStack(spacing: 16) {
                ExtrasCard(week: week, meal: weekMeals.first { $0.slot == .extra })
                WeekMealsSummaryCard(meals: weekMeals.filter { $0.slot != .extra })
            }
            .frame(maxWidth: compact ? .infinity : 360)
        }
    }

    private var listCard: some View {
        let checked = record?.checkedKeys ?? []
        let toBuy = lines.filter { !$0.isCovered }
            .sorted { a, b in
                let ca = checked.contains(a.key), cb = checked.contains(b.key)
                return ca != cb ? !ca : a.name.frenchPrecedes(b.name)
            }
        let covered = lines.filter(\.isCovered)
        let done = toBuy.filter { checked.contains($0.key) }.count
        let completed = record?.completedAt
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Liste de courses", count: toBuy.isEmpty ? nil : "\(done)/\(toBuy.count)")
                if let completed {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(theme.palette.success.color)
                        Text("Courses terminées \(completed.weekdayName.lowercased()) \(completed.dayMonthShort)")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Button("Rouvrir", action: reopen).buttonStyle(SoftButtonStyle())
                    }
                }
                if !toBuy.isEmpty {
                    ProgressBar(progress: Double(done) / Double(toBuy.count), color: theme.palette.success.color, height: 5)
                }
                if lines.isEmpty {
                    EmptyHint(text: "Rien à acheter cette semaine. Prévois des repas dans « Semaine » ou ajoute un article hors repas.")
                }
                ForEach(toBuy) { line in
                    ShoppingLineRow(line: line, isChecked: checked.contains(line.key)) { toggle(line) }
                }
                if !covered.isEmpty {
                    SecondaryText("DÉJÀ À LA MAISON", size: 10).padding(.top, 6)
                    ForEach(covered) { line in
                        HStack(spacing: 10) {
                            Image(systemName: "house.fill").font(.system(size: 11))
                                .foregroundStyle(theme.palette.success.color)
                                .frame(width: 22)
                            Text(line.name).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary.color)
                            Spacer()
                            SecondaryText(line.isCoveredByPresence ? "en stock" : "\(GroceryPlanner.format(line.needed, unit: line.unit)) sur \(GroceryPlanner.format(line.inStock, unit: line.unit))", size: 11)
                        }
                    }
                }
                if !toBuy.isEmpty && completed == nil {
                    Button("Terminer les courses") { confirmFinish = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 4)
                }
            }
        }
        .confirmationDialog("Terminer les courses ?", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Terminer") { finish(addToStock: false) }
            Button("Terminer et ajouter les achats au stock") { finish(addToStock: true) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("La liste de la semaine est gardée dans l'historique.")
        }
    }

    private func currentRecord() -> GroceryWeek {
        if let record { return record }
        let new = GroceryWeek(weekStart: week)
        context.insert(new)
        return new
    }

    private func toggle(_ line: ShoppingLine) {
        let target = currentRecord()
        var keys = target.checkedKeys
        if keys.contains(line.key) { keys.remove(line.key) } else { keys.insert(line.key) }
        withAnimation(.snappy) { target.checkedKeys = keys }
    }

    private func finish(addToStock: Bool) {
        let target = currentRecord()
        let checked = target.checkedKeys
        for line in lines where !line.isCovered {
            let bought = checked.contains(line.key)
            let purchase = GroceryPurchase(
                name: line.name,
                quantityText: line.isUnquantified ? "" : GroceryPlanner.format(line.toBuy, unit: line.unit, roundUp: true),
                bought: bought,
                sources: line.sourceText)
            context.insert(purchase)
            purchase.week = target
            if addToStock && bought && !line.isUnquantified {
                let amount = line.unit.isCountable ? line.toBuy.rounded(.up) : line.toBuy
                if let existing = pantry.first(where: { GroceryPlanner.key(name: $0.name, unit: $0.unit) == line.key }) {
                    existing.quantity += amount / existing.unit.factor
                    existing.updatedAt = .now
                } else {
                    context.insert(PantryItem(name: line.name, quantity: amount, unit: line.unit))
                }
            }
        }
        withAnimation { target.completedAt = .now }
    }

    private func reopen() {
        guard let record else { return }
        for purchase in record.purchases ?? [] { context.delete(purchase) }
        withAnimation { record.completedAt = nil }
    }
}

private struct ShoppingLineRow: View {
    @Environment(\.theme) private var theme
    var line: ShoppingLine
    var isChecked: Bool
    var onToggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CheckButton(state: isChecked ? .done : .todo, action: onToggle)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name)
                    .font(.system(size: 14))
                    .strikethrough(isChecked, color: theme.palette.textSecondary.color)
                    .foregroundStyle(isChecked ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                SecondaryText(subtitle, size: 11).lineLimit(2)
            }
            Spacer(minLength: 8)
            Text(line.isUnquantified ? "à prévoir" : GroceryPlanner.format(line.toBuy, unit: line.unit, roundUp: true))
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(isChecked ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
    }

    private var subtitle: String {
        var parts = [line.sourceText]
        if line.inStock > 0 { parts.append("\(GroceryPlanner.format(line.inStock, unit: line.unit)) déjà en stock") }
        if let other = line.otherStock { parts.append("en stock : \(other)") }
        return parts.joined(separator: " · ")
    }
}

/// Articles de la semaine qui ne dépendent d'aucun repas.
private struct ExtrasCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var week: Date
    var meal: PlannedMeal?

    var body: some View {
        let items = meal?.sortedItems ?? []
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Hors repas", count: items.isEmpty ? nil : "\(items.count)")
                SecondaryText("Produits ménagers, boissons, en-cas… ajoutés à la liste de la semaine.", size: 11)
                QuickAddItemRow(placeholder: "Ex. : liquide vaisselle", onAdd: add)
                ForEach(items) { item in
                    HStack {
                        Text(item.name).font(.system(size: 13))
                        Spacer()
                        SecondaryText(GroceryPlanner.describe(item.quantity, unit: item.unit), size: 12)
                        Button {
                            withAnimation { context.delete(item) }
                        } label: {
                            Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(theme.palette.textSecondary.color)
                        .accessibilityLabel("Retirer \(item.name)")
                    }
                }
            }
        }
    }

    private func add(name: String, quantity: Double, unit: GroceryUnit) {
        let target = meal ?? { let m = PlannedMeal(day: week, slot: .extra); context.insert(m); return m }()
        let item = MealItem(name: name, quantity: quantity, unit: unit)
        context.insert(item)
        item.meal = target
    }
}

private struct WeekMealsSummaryCard: View {
    var meals: [PlannedMeal]

    var body: some View {
        let sorted = meals.sorted { ($0.day, MealSlot.meals.firstIndex(of: $0.slot) ?? 0) < ($1.day, MealSlot.meals.firstIndex(of: $1.slot) ?? 0) }
        let withRecipe = sorted.filter { $0.recipe != nil }
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Repas de la semaine", count: withRecipe.isEmpty ? nil : "\(withRecipe.count)")
                if withRecipe.isEmpty {
                    EmptyHint(text: "Aucune recette prévue cette semaine.")
                }
                ForEach(withRecipe) { meal in
                    HStack(spacing: 8) {
                        SecondaryText("\(meal.day.weekdayShort) · \(meal.slot.shortLabel)", size: 11)
                            .frame(width: 92, alignment: .leading)
                        Text(meal.recipe?.name ?? "").font(.system(size: 13)).lineLimit(1)
                        Spacer()
                        SecondaryText("\(meal.people) pers.", size: 11)
                    }
                }
            }
        }
    }
}

// MARK: - Recettes

private struct RecipesSection: View {
    @Environment(\.isCompactLayout) private var compact
    var recipes: [Recipe]
    @State private var editing: Recipe?
    @State private var creating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SecondaryText("Enregistre tes recettes avec leurs quantités, puis choisis-les dans « Semaine ».", size: 12)
                Spacer()
                Button("Nouvelle recette", systemImage: "plus") { creating = true }
                    .buttonStyle(SoftButtonStyle())
            }
            if recipes.isEmpty {
                Card { EmptyHint(text: "Aucune recette pour l'instant. Commence par un plat que tu cuisines souvent.") }
            }
            LazyVGrid(columns: compact ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 280), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(recipes.sorted { $0.name.frenchPrecedes($1.name) }) { recipe in
                    RecipeCard(recipe: recipe) { editing = recipe }
                }
            }
        }
        .sheet(item: $editing) { recipe in ThemeHost { RecipeEditor(recipe: recipe) } }
        .sheet(isPresented: $creating) { ThemeHost { RecipeEditor(recipe: nil) } }
    }
}

private struct RecipeCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var recipe: Recipe
    var onEdit: () -> Void

    var body: some View {
        let ingredients = recipe.sortedIngredients
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(recipe.name).font(.system(size: 16, weight: .semibold))
                    Spacer()
                    RowMenu {
                        Button("Modifier", systemImage: "pencil", action: onEdit)
                        Button("Dupliquer", systemImage: "plus.square.on.square", action: duplicate)
                        Divider()
                        Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(recipe) }
                    }
                }
                SecondaryText("\(recipe.servings) pers. · \(ingredients.count) ingrédient\(ingredients.count > 1 ? "s" : "")", size: 11)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(ingredients.prefix(6)) { ingredient in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle().fill(theme.palette.success.color).frame(width: 5, height: 5)
                            Text(ingredient.name).font(.system(size: 13))
                            Spacer()
                            SecondaryText(GroceryPlanner.describe(ingredient.quantity, unit: ingredient.unit), size: 12)
                        }
                    }
                    if ingredients.count > 6 {
                        SecondaryText("+ \(ingredients.count - 6) autres", size: 11)
                    }
                }
                if !recipe.notes.isEmpty {
                    SecondaryText(recipe.notes, size: 11).lineLimit(2)
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onEdit)
    }

    private func duplicate() {
        let copy = Recipe(name: "\(recipe.name) (copie)", servings: recipe.servings, notes: recipe.notes)
        context.insert(copy)
        for ingredient in recipe.sortedIngredients {
            let new = RecipeIngredient(name: ingredient.name, quantity: ingredient.quantity, unit: ingredient.unit, order: ingredient.order)
            context.insert(new)
            new.recipe = copy
        }
    }
}

// MARK: - Stock

private struct PantrySection: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Environment(\.isCompactLayout) private var compact
    var pantry: [PantryItem]
    @State private var editing: PantryItem?

    var body: some View {
        AdaptiveColumns {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    CardHeader(title: "Stock à la maison", count: pantry.isEmpty ? nil : "\(pantry.count)")
                    QuickAddItemRow(placeholder: "Ex. : farine, riz, œufs", onAdd: add)
                    if pantry.isEmpty {
                        EmptyHint(text: "Note ce que tu as déjà : ce sera déduit de la liste de courses.")
                    }
                    ForEach(pantry.sorted { $0.name.frenchPrecedes($1.name) }) { item in
                        PantryRow(item: item, onEdit: { editing = item })
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    CardHeader(title: "Comment ça marche")
                    hint("house.fill", "Le stock est déduit de la liste quand le nom correspond (« tomate » = « Tomates »).")
                    hint("arrow.left.arrow.right", "g et kg, ml, cl et L se convertissent entre eux.")
                    hint("cart.fill", "En terminant tes courses, tu peux ajouter les achats au stock.")
                    hint("minus.circle", "Pense à baisser le stock quand tu utilises un produit.")
                }
            }
            .frame(maxWidth: compact ? .infinity : 340)
        }
        .sheet(item: $editing) { item in
            ThemeHost {
                GroceryItemEditor(title: "Modifier le stock", initialName: item.name, initialQuantity: item.quantity,
                                  initialUnit: item.unit,
                                  onSave: { name, qty, unit in
                                      item.name = name
                                      item.quantity = qty
                                      item.unit = unit
                                      item.updatedAt = .now
                                  },
                                  onDelete: { context.delete(item) })
            }
        }
    }

    private func hint(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).font(.system(size: 11)).foregroundStyle(theme.palette.success.color).frame(width: 16)
            SecondaryText(text, size: 12)
        }
    }

    private func add(name: String, quantity: Double, unit: GroceryUnit) {
        let key = GroceryPlanner.key(name: name, unit: unit)
        if let existing = pantry.first(where: { GroceryPlanner.key(name: $0.name, unit: $0.unit) == key }) {
            existing.quantity += quantity * unit.factor / existing.unit.factor
            existing.updatedAt = .now
        } else {
            context.insert(PantryItem(name: name, quantity: quantity, unit: unit))
        }
    }
}

private struct PantryRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Bindable var item: PantryItem
    var onEdit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).font(.system(size: 14))
                if item.quantity <= 0 {
                    Text("Épuisé").font(.system(size: 11, weight: .medium)).foregroundStyle(theme.palette.danger.color)
                }
            }
            Spacer()
            CircleIconButton(systemName: "minus", size: 26) { change(-item.unit.step) }
                .accessibilityLabel("Diminuer")
            Text(item.quantity > 0 ? GroceryPlanner.format(item.quantity, unit: item.unit) : "0")
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .frame(minWidth: 64)
            CircleIconButton(systemName: "plus", size: 26) { change(item.unit.step) }
                .accessibilityLabel("Augmenter")
            RowMenu {
                Button("Modifier", systemImage: "pencil", action: onEdit)
                Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(item) }
            }
        }
    }

    private func change(_ delta: Double) {
        withAnimation(.snappy) {
            item.quantity = max(0, item.quantity + delta)
            item.updatedAt = .now
        }
    }
}

// MARK: - Historique

private struct GroceryHistorySection: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var weeks: [GroceryWeek]
    @State private var expanded: Set<PersistentIdentifier> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if weeks.isEmpty {
                Card { EmptyHint(text: "Aucune course terminée pour l'instant. Dans « Liste », coche tes achats puis « Terminer les courses ».") }
            }
            ForEach(weeks) { week in
                let purchases = week.sortedPurchases
                let bought = purchases.filter(\.bought).count
                let isOpen = expanded.contains(week.persistentModelID)
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "cart.fill").foregroundStyle(theme.palette.success.color)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Semaine du \(DateRange.week(week.weekStart))").font(.system(size: 15, weight: .semibold))
                                SecondaryText("Terminées \(week.completedAt.map { "\($0.weekdayName.lowercased()) \($0.dayMonthShort)" } ?? "") · \(bought) acheté\(bought > 1 ? "s" : "") sur \(purchases.count)", size: 11)
                            }
                            Spacer()
                            Button {
                                withAnimation(.snappy) {
                                    if isOpen { expanded.remove(week.persistentModelID) } else { expanded.insert(week.persistentModelID) }
                                }
                            } label: {
                                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(width: 28, height: 28)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(isOpen ? "Replier" : "Voir les articles")
                            RowMenu {
                                Button("Supprimer de l'historique", systemImage: "trash", role: .destructive) { context.delete(week) }
                            }
                        }
                        if isOpen {
                            ForEach(purchases) { purchase in
                                HStack(spacing: 8) {
                                    Image(systemName: purchase.bought ? "checkmark.circle.fill" : "xmark.circle")
                                        .font(.system(size: 12))
                                        .foregroundStyle(purchase.bought ? theme.palette.success.color : theme.palette.textSecondary.color)
                                    Text(purchase.name).font(.system(size: 13))
                                    Spacer()
                                    SecondaryText(purchase.quantityText, size: 12)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
