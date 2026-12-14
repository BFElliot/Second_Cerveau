import Foundation
import Testing
@testable import SecondCerveau

@Suite("Courses : liste, quantités et stock")
struct GroceriesTests {
    @Test func nomsComparables() {
        #expect(GroceryPlanner.normalizedName("  Tomates   Cerises ") == "tomate cerise")
        #expect(GroceryPlanner.normalizedName("Pâte") == GroceryPlanner.normalizedName("pâtes"))
        #expect(GroceryPlanner.normalizedName("Riz") == "riz")
        #expect(GroceryPlanner.key(name: "Lait", unit: .l) == GroceryPlanner.key(name: "lait", unit: .ml))
        #expect(GroceryPlanner.key(name: "Lait", unit: .l) != GroceryPlanner.key(name: "lait", unit: .piece))
    }

    @Test func miseALEchelleSelonLesPersonnes() {
        #expect(GroceryPlanner.scaled(500, people: 6, servings: 4) == 750)
        #expect(GroceryPlanner.scaled(2, people: 1, servings: 4) == 0.5)
        #expect(GroceryPlanner.scaled(3, people: 2, servings: 0) == 3)
    }

    @Test func regroupementEtConversion() {
        let needs = [
            GroceryNeed(name: "Farine", quantity: 500, unit: .g, source: "Lun · Dîner · Crêpes"),
            GroceryNeed(name: "farine", quantity: 0.5, unit: .kg, source: "Mar · Goûter · Gâteau"),
            GroceryNeed(name: "Lait", quantity: 25, unit: .cl, source: "Lun · Dîner · Crêpes"),
            GroceryNeed(name: "Lait", quantity: 1, unit: .l, source: "Mer · Petit-déjeuner"),
        ]
        let list = GroceryPlanner.shoppingList(needs: needs, stock: [])
        #expect(list.count == 2)
        let flour = list.first { $0.name == "Farine" }
        #expect(flour?.needed == 1000)
        #expect(flour?.unit == .g)
        #expect(flour?.sources.count == 2)
        #expect(list.first { $0.name == "Lait" }?.needed == 1250)
    }

    @Test func stockDeduit() {
        let needs = [
            GroceryNeed(name: "Œufs", quantity: 6, unit: .piece, source: "A"),
            GroceryNeed(name: "Beurre", quantity: 250, unit: .g, source: "A"),
            GroceryNeed(name: "Sel", quantity: 0, unit: .piece, source: "A"),
        ]
        let stock = [
            StockLevel(name: "oeufs", quantity: 2, unit: .piece),
            StockLevel(name: "Œuf", quantity: 2, unit: .piece),
            StockLevel(name: "Beurre", quantity: 0.5, unit: .kg),
            StockLevel(name: "Sel", quantity: 1, unit: .pack),
        ]
        let list = GroceryPlanner.shoppingList(needs: needs, stock: stock)
        let eggs = list.first { $0.name == "Œufs" }
        // « oeufs », « Œuf » et « Œufs » désignent le même produit.
        #expect(eggs?.inStock == 4)
        #expect(eggs?.toBuy == 2)
        #expect(eggs?.isCovered == false)
        #expect(list.first { $0.name == "Beurre" }?.isCovered == true)
        let salt = list.first { $0.name == "Sel" }
        #expect(salt?.isUnquantified == true)
        #expect(salt?.otherStock == "1 paquet")
        #expect(salt?.isCovered == true)
    }

    @Test func cuilleresCouvertesParLeStock() {
        let needs = [
            GroceryNeed(name: "Huile d'olive", quantity: 2, unit: .tbsp, source: "Salade", day: "mar."),
            GroceryNeed(name: "Huile d'olive", quantity: 1, unit: .tsp, source: "Salade", day: "jeu."),
            GroceryNeed(name: "Vinaigre", quantity: 1, unit: .tbsp, source: "Salade", day: "mar."),
        ]
        let list = GroceryPlanner.shoppingList(needs: needs, stock: [
            StockLevel(name: "Huile d'olive", quantity: 1, unit: .l),
            StockLevel(name: "Vinaigre", quantity: 0, unit: .l),
        ])
        let oil = list.first { $0.name == "Huile d'olive" }
        #expect(oil?.needed == 7)
        #expect(oil?.isCovered == true)
        #expect(oil?.sourceText == "Salade (mar., jeu.)")
        // Un stock à 0 ne compte pas.
        #expect(list.first { $0.name == "Vinaigre" }?.isCovered == false)
        #expect(list.first { $0.name == "Vinaigre" }?.otherStock == nil)
        #expect(GroceryPlanner.format(7, unit: .tsp) == "2,3 c. à soupe")
        #expect(GroceryPlanner.format(1, unit: .tsp) == "1 c. à café")
    }

    @Test func affichageDesQuantites() {
        #expect(GroceryPlanner.format(1250, unit: .g) == "1,25 kg")
        #expect(GroceryPlanner.format(250, unit: .g) == "250 g")
        #expect(GroceryPlanner.format(0.75, unit: .l) == "750 ml")
        #expect(GroceryPlanner.format(2.5, unit: .piece, roundUp: true) == "3")
        #expect(GroceryPlanner.format(2, unit: .pack) == "2 paquets")
    }
}
