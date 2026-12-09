import Foundation

/// String Catalog'daki `key`'in uygulama dilindeki metni (ör. `Text` alamayan toast için).
func localized(_ key: String) -> String {
    Bundle.module.localizedString(forKey: key, value: nil, table: nil)
}
