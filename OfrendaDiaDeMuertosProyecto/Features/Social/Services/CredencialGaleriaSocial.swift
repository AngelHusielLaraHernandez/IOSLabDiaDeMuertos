import Foundation
import Security

struct CredencialGaleriaSocial: Codable {
    let correo: String
    let clave: String

    private static var consulta: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "HanalPixan.GaleriaPrivada",
            kSecAttrAccount as String: "credencial-local"
        ]
    }

    static func cargar() -> Self? {
        var atributos = consulta
        atributos[kSecReturnData as String] = true
        atributos[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultado: CFTypeRef?
        guard SecItemCopyMatching(atributos as CFDictionary, &resultado) == errSecSuccess,
              let datos = resultado as? Data else { return nil }
        return try? JSONDecoder().decode(Self.self, from: datos)
    }

    func guardar() throws {
        let datos = try JSONEncoder().encode(self)
        let valores: [String: Any] = [
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: datos
        ]
        let consulta = Self.consulta
        var estado = SecItemUpdate(consulta as CFDictionary, valores as CFDictionary)
        if estado == errSecItemNotFound {
            let nuevo = consulta.merging(valores) { _, valor in valor }
            estado = SecItemAdd(nuevo as CFDictionary, nil)
        }
        guard estado == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(estado)) }
    }

    static func olvidar() -> Bool {
        let estado = SecItemDelete(consulta as CFDictionary)
        return estado == errSecSuccess || estado == errSecItemNotFound
    }
}
