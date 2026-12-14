import Foundation

/// Les onglets de l'app, dans l'ordre de la barre en pilules.
enum AppTab: String, CaseIterable, Identifiable {
    case today, work, calendar, groceries, selfCare, fitness, notebook, brain, money, rules

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Aujourd'hui"
        case .work: "Travail"
        case .calendar: "Calendrier"
        case .groceries: "Courses"
        case .selfCare: "Soins"
        case .fitness: "Sport"
        case .notebook: "Carnet"
        case .brain: "Cerveau"
        case .money: "Budget"
        case .rules: "Règles"
        }
    }

    var icon: String {
        switch self {
        case .today: "sun.max"
        case .work: "checklist"
        case .calendar: "calendar"
        case .groceries: "cart"
        case .selfCare: "sparkles"
        case .fitness: "figure.run"
        case .notebook: "pencil.and.scribble"
        case .brain: "brain"
        case .money: "creditcard"
        case .rules: "list.number"
        }
    }

    /// Ce que l'onglet contiendra, affiché tant qu'il n'est pas construit.
    var plannedFeatures: [String] {
        switch self {
        case .today, .work, .calendar: []
        case .groceries:
            ["Listes de courses datées avec quantités",
             "Repas de la semaine (petit-déj, déjeuner, dîner)",
             "Copier la semaine précédente"]
        case .selfCare:
            ["Routines matin, soir et cheveux, étape par étape",
             "Type de jour (exfoliation, rétinol, récupération…)",
             "Inventaire des produits et badge « à racheter »"]
        case .fitness:
            ["Objectif de séances par semaine",
             "Journal d'entraînement (activité, heure, durée, notes)",
             "Calendrier des jours d'entraînement et statistiques"]
        case .notebook:
            ["Pages de notes avec mise en forme",
             "Écriture manuscrite : crayon, marqueur, gomme (Apple Pencil)",
             "Images et pièces jointes"]
        case .brain:
            ["Capture rapide d'idées",
             "Notes liées entre elles avec [[liens]]",
             "Tags et recherche globale dans toute l'app"]
        case .money:
            ["Reste du mois, revenus et dépenses",
             "Factures mensuelles avec échéances",
             "Répartition par catégorie"]
        case .rules:
            ["Tes règles et principes personnels",
             "À cocher chaque jour, avec série"]
        }
    }
}
