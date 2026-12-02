import Foundation
import Observation

struct EnlaceOfrendaSocial: Hashable {
    let id: UUID
    let soloConEnlace: Bool
}

@MainActor @Observable
final class SocialFirebase {
    struct Configuracion {
        let proyecto: String
        let claveAPI: String
        let dominio: URL?
        let googleClientID: String?

        static func cargar() -> Self? {
            guard let url = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
                  let datos = try? Data(contentsOf: url),
                  let plist = (try? PropertyListSerialization.propertyList(from: datos, format: nil)) as? [String: Any],
                  let proyecto = plist["PROJECT_ID"] as? String, !proyecto.isEmpty,
                  let claveAPI = plist["API_KEY"] as? String, !claveAPI.isEmpty else { return nil }
            let dominio = (plist["SOCIAL_LINK_ORIGIN"] as? String).flatMap(URL.init(string:))
            return Self(proyecto: proyecto, claveAPI: claveAPI, dominio: dominio?.scheme == "https" ? dominio : nil,
                        googleClientID: plist["CLIENT_ID"] as? String)
        }
    }

    struct Cuenta: Decodable {
        let localId: String
        let idToken: String
        let refreshToken: String
        let expiresIn: String
    }

    private struct Renovacion: Decodable {
        let id_token: String
        let refresh_token: String
        let expires_in: String
        let user_id: String
    }

    struct Documento: Codable {
        var name: String?
        var fields: [String: Campo]

        init(name: String? = nil, fields: [String: Campo] = [:]) {
            self.name = name
            self.fields = fields
        }

        init(from decoder: Decoder) throws {
            let valores = try decoder.container(keyedBy: CodingKeys.self)
            name = try valores.decodeIfPresent(String.self, forKey: .name)
            // Firestore omite fields cuando el documento no tiene ninguno de los campos solicitados.
            fields = try valores.decodeIfPresent([String: Campo].self, forKey: .fields) ?? [:]
        }

        var id: String { name?.split(separator: "/").last.map(String.init) ?? "" }
        subscript(_ clave: String) -> String { fields[clave]?.stringValue ?? "" }
    }

    struct Campo: Codable {
        var stringValue: String? = nil
        var timestampValue: String? = nil
        var bytesValue: Data? = nil
        static func texto(_ valor: String) -> Self { Self(stringValue: valor) }
    }

    private struct Pagina: Decodable {
        var documents: [Documento]? = nil
        var nextPageToken: String? = nil
    }

    enum Fallo: LocalizedError {
        case configuracion, sesion, acceso, credenciales, respuesta, sinOfrenda

        var errorDescription: String? {
            switch self {
            case .configuracion: "Falta vincular Firebase con esta compilación."
            case .sesion: "Vuelve a iniciar sesión para continuar."
            case .acceso: "Esta cuenta no tiene permiso para realizar esta acción en la beta."
            case .credenciales: "Revisa el correo y la contraseña de tu cuenta de prueba."
            case .respuesta: "Firebase no pudo completar la solicitud. Intenta de nuevo."
            case .sinOfrenda: "La publicación ya no está disponible."
            }
        }
    }

    let configuracion = Configuracion.cargar()
    private(set) var uid: String?
    private(set) var alias = ""
    private(set) var esModerador = false
    private(set) var uidPendiente: String?
    private var cuenta: Cuenta?
    private var vence = Date.distantPast
    private var renovando: Task<Cuenta, Error>?
    private var versionSesion = UUID()

    func entrar(correo: String, clave: String) async throws {
        guard let configuracion else { throw Fallo.configuracion }
        let url = try endpointAuth("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword", configuracion.claveAPI)
        let datos = try JSONSerialization.data(withJSONObject: ["email": correo, "password": clave, "returnSecureToken": true])
        let respuesta: Cuenta
        do {
            respuesta = try JSONDecoder().decode(Cuenta.self, from: await enviar(url, metodo: "POST", datos: datos))
        } catch Fallo.respuesta { throw Fallo.credenciales }
        try Task.checkCancellation()
        try await aceptar(respuesta)
    }

    func entrarConGoogle(idToken: String, accessToken: String) async throws {
        guard let configuracion else { throw Fallo.configuracion }
        let url = try endpointAuth("https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp", configuracion.claveAPI)
        var proveedor = URLComponents()
        proveedor.queryItems = [URLQueryItem(name: "providerId", value: "google.com"),
                                URLQueryItem(name: "id_token", value: idToken),
                                URLQueryItem(name: "access_token", value: accessToken)]
        guard let postBody = proveedor.percentEncodedQuery else { throw Fallo.respuesta }
        let datos = try JSONSerialization.data(withJSONObject: [
            "requestUri": configuracion.dominio?.absoluteString ?? "http://localhost",
            "postBody": postBody, "returnSecureToken": true
        ])
        let respuesta = try JSONDecoder().decode(Cuenta.self, from: await enviar(url, metodo: "POST", datos: datos))
        do { try await aceptar(respuesta) }
        catch Fallo.acceso { uidPendiente = respuesta.localId; throw Fallo.acceso }
    }

    private func aceptar(_ respuesta: Cuenta) async throws {
        uidPendiente = nil
        let miembro = try await documento("miembros/\(respuesta.localId)", token: respuesta.idToken)
        guard let miembro, !miembro["alias"].isEmpty else { throw Fallo.acceso }
        try Task.checkCancellation()
        almacenar(respuesta)
        alias = miembro["alias"]
        esModerador = miembro["rol"] == "moderador"
        uid = respuesta.localId
    }

    func salir() {
        versionSesion = UUID()
        renovando?.cancel()
        renovando = nil
        cuenta = nil
        vence = .distantPast
        uid = nil
        alias = ""
        esModerador = false
        uidPendiente = nil
    }

    func listar(_ ruta: String, orden: String? = nil, tamanioPagina: Int = 50, campos: [String] = []) async throws -> [Documento] {
        var documentos: [Documento] = []
        var siguiente: String?
        var tokensVistos: Set<String> = []
        let version = versionSesion
        repeat {
            try Task.checkCancellation()
            guard version == versionSesion else { throw Fallo.sesion }
            var consulta = [URLQueryItem(name: "pageSize", value: String(tamanioPagina))]
            consulta += campos.map { URLQueryItem(name: "mask.fieldPaths", value: $0) }
            if let orden { consulta.append(URLQueryItem(name: "orderBy", value: orden)) }
            if let siguiente { consulta.append(URLQueryItem(name: "pageToken", value: siguiente)) }
            let datos = try await enviar(urlFirestore(ruta, consulta: consulta), token: tokenActual())
            guard version == versionSesion else { throw Fallo.sesion }
            let pagina = try JSONDecoder().decode(Pagina.self, from: datos)
            documentos.append(contentsOf: pagina.documents ?? [])
            siguiente = pagina.nextPageToken.flatMap { $0.isEmpty ? nil : $0 }
            if let siguiente, !tokensVistos.insert(siguiente).inserted { throw Fallo.respuesta }
        } while siguiente != nil
        return documentos
    }

    func listarEnlacesPropios() async throws -> [Documento] {
        struct Fila: Decodable { let document: Documento? }
        guard let uid else { throw Fallo.sesion }
        let campos = ["propietario", "titulo", "autor", "recuerdo", "modelo", "elementos", "creada"]
        let consulta: [String: Any] = [
            "select": ["fields": campos.map { ["fieldPath": $0] }],
            "from": [["collectionId": "ofrendasPorEnlace"]],
            "where": ["fieldFilter": ["field": ["fieldPath": "propietario"], "op": "EQUAL",
                                       "value": ["stringValue": uid]]]
        ]
        let cuerpo = try JSONSerialization.data(withJSONObject: ["structuredQuery": consulta])
        let datos = try await enviar(urlFirestore(":runQuery"), metodo: "POST", datos: cuerpo, token: tokenActual())
        try Task.checkCancellation()
        guard self.uid == uid else { throw Fallo.sesion }
        return try JSONDecoder().decode([Fila].self, from: datos).compactMap(\.document)
            .sorted { ($0.fields["creada"]?.timestampValue ?? "") > ($1.fields["creada"]?.timestampValue ?? "") }
    }

    func contarLikes(publicacion: String) async throws -> Int {
        struct Resultado: Decodable {
            struct Conteo: Decodable {
                struct Valor: Decodable { let integerValue: String }
                let aggregateFields: [String: Valor]
            }
            let result: Conteo?
        }
        guard let configuracion, let url = URL(string:
            "https://firestore.googleapis.com/v1/projects/\(configuracion.proyecto)/databases/(default)/documents/publicaciones/\(publicacion):runAggregationQuery"
        ) else { throw Fallo.configuracion }
        let datos = Data(#"{"structuredAggregationQuery":{"structuredQuery":{"from":[{"collectionId":"likes"}]},"aggregations":[{"alias":"total","count":{}}]}}"#.utf8)
        let respuesta = try await enviar(url, metodo: "POST", datos: datos, token: tokenActual())
        let filas = try JSONDecoder().decode([Resultado].self, from: respuesta)
        guard let cantidad = filas.compactMap({ $0.result?.aggregateFields["total"]?.integerValue }).first,
              let total = Int(cantidad) else { throw Fallo.respuesta }
        return total
    }

    func leer(_ ruta: String, campos: [String] = []) async throws -> Documento? {
        try await documento(ruta, token: tokenActual(), campos: campos)
    }

    func guardar(_ ruta: String, campos: [String: Campo]) async throws {
        let datos = try JSONEncoder().encode(Documento(fields: campos))
        _ = try await enviar(urlFirestore(ruta), metodo: "PATCH", datos: datos, token: tokenActual())
    }

    func borrar(_ ruta: String) async throws {
        _ = try await enviar(urlFirestore(ruta), metodo: "DELETE", token: tokenActual())
    }

    func enlace(id: UUID, soloConEnlace: Bool = false) -> URL? {
        guard let dominio = configuracion?.dominio else { return nil }
        let base = dominio.appendingPathComponent("ofrendas")
        let ruta = soloConEnlace ? base.appendingPathComponent("enlace") : base
        return ruta.appendingPathComponent(id.uuidString.lowercased())
    }

    func publicacion(en url: URL) -> EnlaceOfrendaSocial? {
        guard url.user == nil, url.password == nil else { return nil }
        if url.scheme == "hanalpixan-beta" {
            guard url.host == "abrir", url.port == nil, url.query == nil, url.fragment == nil else { return nil }
        } else {
            guard let dominio = configuracion?.dominio,
                  url.scheme == "https", url.host == dominio.host,
                  (url.port ?? 443) == (dominio.port ?? 443) else { return nil }
        }
        let ruta = url.pathComponents
        guard ruta.count >= 3, ruta[1] == "ofrendas",
              let ultimo = ruta.last, let id = UUID(uuidString: ultimo) else { return nil }
        if ruta.count == 3 { return EnlaceOfrendaSocial(id: id, soloConEnlace: false) }
        guard ruta.count == 4, ruta[2] == "enlace" else { return nil }
        return EnlaceOfrendaSocial(id: id, soloConEnlace: true)
    }

    private func almacenar(_ respuesta: Cuenta) {
        cuenta = respuesta
        vence = Date().addingTimeInterval(TimeInterval(respuesta.expiresIn) ?? 3600)
    }

    private func tokenActual() async throws -> String {
        guard let cuenta, let configuracion else { throw Fallo.sesion }
        if vence.timeIntervalSinceNow > 75 { return cuenta.idToken }
        if let renovando { return try await renovando.value.idToken }
        let version = versionSesion
        let tarea = Task {
            let url = try endpointAuth("https://securetoken.googleapis.com/v1/token", configuracion.claveAPI)
            let caracteres = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
            guard let token = cuenta.refreshToken.addingPercentEncoding(withAllowedCharacters: caracteres) else { throw Fallo.sesion }
            let datos = Data("grant_type=refresh_token&refresh_token=\(token)".utf8)
            let respuesta = try JSONDecoder().decode(Renovacion.self, from: await enviar(
                url, metodo: "POST", datos: datos, tipo: "application/x-www-form-urlencoded"
            ))
            guard respuesta.user_id == cuenta.localId, version == versionSesion else { throw Fallo.sesion }
            return Cuenta(localId: respuesta.user_id, idToken: respuesta.id_token,
                          refreshToken: respuesta.refresh_token, expiresIn: respuesta.expires_in)
        }
        renovando = tarea
        defer { if version == versionSesion { renovando = nil } }
        let nueva = try await tarea.value
        guard version == versionSesion else { throw Fallo.sesion }
        almacenar(nueva)
        return nueva.idToken
    }

    private func documento(_ ruta: String, token: String, campos: [String] = []) async throws -> Documento? {
        let consulta = campos.map { URLQueryItem(name: "mask.fieldPaths", value: $0) }
        do {
            let datos = try await enviar(urlFirestore(ruta, consulta: consulta), token: token)
            return try JSONDecoder().decode(Documento.self, from: datos)
        } catch Fallo.sinOfrenda { return nil }
    }

    private func endpointAuth(_ base: String, _ clave: String) throws -> URL {
        guard var partes = URLComponents(string: base) else { throw Fallo.configuracion }
        partes.queryItems = [URLQueryItem(name: "key", value: clave)]
        guard let url = partes.url else { throw Fallo.configuracion }
        return url
    }

    private func urlFirestore(_ ruta: String, consulta: [URLQueryItem] = []) throws -> URL {
        guard let configuracion, var partes = URLComponents(string: "https://firestore.googleapis.com") else { throw Fallo.configuracion }
        let sufijo = ruta.hasPrefix(":") ? ruta : "/\(ruta)"
        partes.path = "/v1/projects/\(configuracion.proyecto)/databases/(default)/documents\(sufijo)"
        if !consulta.isEmpty { partes.queryItems = consulta }
        guard let url = partes.url else { throw Fallo.configuracion }
        return url
    }

    private func enviar(_ url: URL, metodo: String = "GET", datos: Data? = nil,
                       token: String? = nil, tipo: String = "application/json") async throws -> Data {
        var solicitud = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        solicitud.httpMethod = metodo
        solicitud.httpBody = datos
        if token == nil, let bundleID = Bundle.main.bundleIdentifier {
            solicitud.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }
        if datos != nil { solicitud.setValue(tipo, forHTTPHeaderField: "Content-Type") }
        if let token { solicitud.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (respuesta, meta) = try await URLSession.shared.data(for: solicitud)
        guard let estado = (meta as? HTTPURLResponse)?.statusCode else { throw Fallo.respuesta }
        switch estado {
        case 200..<300: return respuesta
        case 401: throw Fallo.sesion
        case 403: throw Fallo.acceso
        case 404: throw Fallo.sinOfrenda
        default: throw Fallo.respuesta
        }
    }
}
