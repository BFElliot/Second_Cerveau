import Foundation

// Courses : unités, mise à l'échelle des recettes et calcul de la liste (logique pure, testée dans GroceriesTests).

enum GroceryUnit: String, CaseIterable, Identifiable, Codable {
    case piece, g, kg, ml, cl, l, tbsp, tsp, pack, bunch

    var id: String { rawValue }

    var label: String {
        switch self {
        case .piece: "pièce"
        case .g: "g"
        case .kg: "kg"
        case .ml: "ml"
        case .cl: "cl"
        case .l: "L"
        case .tbsp: "c. à soupe"
        case .tsp: "c. à café"
        case .pack: "paquet"
        case .bunch: "botte"
        }
    }

    /// Unités convertibles entre elles : masse, volume, ou l'unité elle-même.
    var family: String {
        switch self {
        case .g, .kg: "masse"
        case .ml, .cl, .l: "volume"
        case .tbsp, .tsp: "cuillere"
        default: rawValue
        }
    }

    /// Unité de base de la famille (g, ml ou l'unité elle-même).
    var base: GroceryUnit {
        switch self {
        case .g, .kg: .g
        case .ml, .cl, .l: .ml
        case .tbsp, .tsp: .tsp
        default: self
        }
    }

    /// Facteur vers l'unité de base (1 c. à soupe = 3 c. à café).
    var factor: Double {
        switch self {
        case .kg, .l: 1000
        case .cl: 10
        case .tbsp: 3
        default: 1
        }
    }

    /// Petites quantités (cuillères) : couvertes dès que le produit est à la maison, quelle que soit l'unité du stock.
    var isSmallAmount: Bool { family == "cuillere" }

    /// Unités qu'on achète à l'unité : arrondies au-dessus dans la liste.
    var isCountable: Bool { self == .piece || self == .pack || self == .bunch }

    /// Pas des boutons − / + dans le stock.
    var step: Double {
        switch self {
        case .g, .ml: 100
        case .kg, .l: 0.5
        case .cl: 10
        default: 1
        }
    }
}

/// Un besoin : un ingrédient d'un repas prévu, déjà mis à l'échelle.
struct GroceryNeed: Equatable {
    var name: String
    var quantity: Double
    var unit: GroceryUnit
    /// D'où vient le besoin : nom de la recette, ou repas pour un aliment ajouté à la main.
    var source: String
    /// Jour abrégé (« lun. »), vide pour les articles hors repas.
    var day: String = ""
}

/// Origine d'une ligne : « Porridge banane » prévu lun., mar., mer.
struct ShoppingSource: Equatable {
    var label: String
    var days: [String]

    var text: String { days.isEmpty ? label : "\(label) (\(days.joined(separator: ", ")))" }
}

/// Ce qu'il y a à la maison.
struct StockLevel: Equatable {
    var name: String
    var quantity: Double
    var unit: GroceryUnit
}

/// Une ligne de la liste de courses (quantités dans l'unité de base).
struct ShoppingLine: Identifiable, Equatable {
    var key: String
    var name: String
    var unit: GroceryUnit
    var needed: Double
    var inStock: Double
    var sources: [ShoppingSource]
    /// Stock du même produit dans une autre unité (non déductible), pour information.
    var otherStock: String?
    /// Le produit est à la maison, dans n'importe quelle unité.
    var hasAnyStock = false

    var id: String { key }
    /// Quantité non précisée (« sel », « herbes »…).
    var isUnquantified: Bool { needed <= 0 }
    var toBuy: Double { max(0, needed - inStock) }
    /// Quantité non précisée ou en cuillères : il suffit d'en avoir à la maison.
    var isCoveredByPresence: Bool { (isUnquantified || unit.isSmallAmount) && hasAnyStock }
    var isCovered: Bool { isCoveredByPresence || (!isUnquantified && toBuy < 0.0001) }
    var sourceText: String { sources.map(\.text).joined(separator: " · ") }
}

enum GroceryPlanner {
    /// Nom comparable : sans accents ni majuscules, espaces réduits, « s » ou « x » final retiré de chaque mot.
    static func normalizedName(_ name: String) -> String {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: AppLocale.current)
            .replacingOccurrences(of: "œ", with: "oe")
            .replacingOccurrences(of: "æ", with: "ae")
            .split(whereSeparator: { $0.isWhitespace || $0 == "'" || $0 == "’" })
            .map { word -> String in
                var w = String(word)
                if w.count > 3, let last = w.last, last == "s" || last == "x" { w.removeLast() }
                return w
            }
            .joined(separator: " ")
    }

    static func key(name: String, unit: GroceryUnit) -> String {
        "\(normalizedName(name))|\(unit.family)"
    }

    /// Quantité d'un ingrédient pour `people` personnes, d'après une recette prévue pour `servings`.
    static func scaled(_ quantity: Double, people: Int, servings: Int) -> Double {
        guard servings > 0 else { return quantity }
        return quantity * Double(max(people, 0)) / Double(servings)
    }

    /// Regroupe les besoins par produit, convertit les unités et déduit le stock.
    static func shoppingList(needs: [GroceryNeed], stock: [StockLevel]) -> [ShoppingLine] {
        var lines: [String: ShoppingLine] = [:]
        var order: [String] = []
        for need in needs {
            let key = key(name: need.name, unit: need.unit)
            let amount = need.quantity * need.unit.factor
            if var line = lines[key] {
                line.needed += amount
                if let i = line.sources.firstIndex(where: { $0.label == need.source }) {
                    if !need.day.isEmpty && !line.sources[i].days.contains(need.day) { line.sources[i].days.append(need.day) }
                } else {
                    line.sources.append(ShoppingSource(label: need.source, days: need.day.isEmpty ? [] : [need.day]))
                }
                lines[key] = line
            } else {
                order.append(key)
                lines[key] = ShoppingLine(key: key, name: need.name.trimmingCharacters(in: .whitespaces),
                                          unit: need.unit.base, needed: amount, inStock: 0,
                                          sources: [ShoppingSource(label: need.source, days: need.day.isEmpty ? [] : [need.day])])
            }
        }

        var stockByKey: [String: Double] = [:]
        var stockByName: [String: [StockLevel]] = [:]
        for item in stock where item.quantity > 0 {
            stockByKey[key(name: item.name, unit: item.unit), default: 0] += item.quantity * item.unit.factor
            stockByName[normalizedName(item.name), default: []].append(item)
        }

        return order.compactMap { key -> ShoppingLine? in
            guard var line = lines[key] else { return nil }
            line.inStock = stockByKey[key] ?? 0
            let sameName = stockByName[normalizedName(line.name)] ?? []
            line.hasAnyStock = !sameName.isEmpty
            let others = sameName.filter { $0.unit.family != line.unit.family }
            if line.inStock == 0 && !others.isEmpty {
                line.otherStock = others.map { format($0.quantity * $0.unit.factor, unit: $0.unit.base) }.joined(separator: " + ")
            }
            return line
        }
        .sorted { $0.name.frenchPrecedes($1.name) }
    }

    // MARK: Affichage

    private static let formatters: [Int: NumberFormatter] = {
        var result: [Int: NumberFormatter] = [:]
        for digits in 0...2 {
            let f = NumberFormatter()
            f.locale = AppLocale.current
            f.numberStyle = .decimal
            f.minimumFractionDigits = 0
            f.maximumFractionDigits = digits
            result[digits] = f
        }
        return result
    }()

    static func number(_ value: Double, digits: Int = 1) -> String {
        formatters[digits]?.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// « 250 g », « 1,2 kg », « 6 », « 2 paquets ». `roundUp` arrondit au-dessus ce qui s'achète à l'unité.
    static func format(_ quantity: Double, unit: GroceryUnit, roundUp: Bool = false) -> String {
        switch unit {
        case .g, .kg:
            let grams = quantity * unit.factor
            return grams >= 1000 ? "\(number(grams / 1000, digits: 2)) kg" : "\(number(grams.rounded(), digits: 0)) g"
        case .ml, .cl, .l:
            let ml = quantity * unit.factor
            return ml >= 1000 ? "\(number(ml / 1000, digits: 2)) L" : "\(number(ml.rounded(), digits: 0)) ml"
        case .piece:
            return number(roundUp ? quantity.rounded(.up) : quantity)
        case .pack, .bunch:
            let q = roundUp ? quantity.rounded(.up) : quantity
            return "\(number(q)) \(unit.label)\(q > 1 ? "s" : "")"
        case .tbsp, .tsp:
            let tsp = quantity * unit.factor
            return tsp >= 3 ? "\(number(tsp / 3)) \(GroceryUnit.tbsp.label)" : "\(number(tsp)) \(GroceryUnit.tsp.label)"
        }
    }

    /// Texte d'une quantité saisie, vide si elle n'est pas précisée.
    static func describe(_ quantity: Double, unit: GroceryUnit) -> String {
        quantity > 0 ? format(quantity, unit: unit) : ""
    }
}
