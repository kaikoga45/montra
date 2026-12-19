import MontraDomain

/// Filter options for the Categories screen, in design order: Expense, Income, All.
enum CategoriesSegment: String, CaseIterable, Hashable {
    case expense
    case income
    case all

    var title: String {
        switch self {
        case .expense: return "Expense"
        case .income: return "Income"
        case .all: return "All"
        }
    }

    /// Kind used when creating a category from the current filter; All defaults to expense.
    var newCategoryKind: CategoryKind {
        self == .income ? .income : .expense
    }

    /// Category kinds visible for this filter.
    var visibleKinds: [CategoryKind] {
        switch self {
        case .expense: return [.expense]
        case .income: return [.income]
        case .all: return [.expense, .income]
        }
    }
}
