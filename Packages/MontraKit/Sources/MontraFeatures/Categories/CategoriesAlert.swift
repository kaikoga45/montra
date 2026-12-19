import MontraDomain

/// Non-text-entry alert currently presented by the Categories screen.
/// New Category / Rename Category use the native text-entry alert host instead.
enum CategoriesAlert {
    case inUse(category: MontraDomain.Category, count: Int)
    case error(message: String)
}
