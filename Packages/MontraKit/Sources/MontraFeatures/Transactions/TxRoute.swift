import Foundation
import MontraDomain

// MARK: - TxRoute

/// Navigation values pushed from the Transactions screen. Namespaced to avoid collisions with
/// destinations registered by other feature tabs.
enum TxRoute: Hashable {
    case detail(UUID)
    case breakdown(CategoryKind)
}

// MARK: - TxSheet

/// Modal sheets owned directly by the Transactions screen.
enum TxSheet: String, Identifiable {
    case editor
    case filters

    var id: String { rawValue }
}
