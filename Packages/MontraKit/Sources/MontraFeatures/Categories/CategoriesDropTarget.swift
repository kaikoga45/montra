import Foundation
import MontraDomain

/// Active drop destination while reordering categories in edit mode.
enum CategoriesDropTarget: Equatable {
    case row(UUID)
    case trailing(CategoryKind)
}
