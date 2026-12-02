//
//  ElementosOfrendaStore.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import Foundation
import Observation


@MainActor @Observable
final class ElementosOfrendaStore {
    private(set) var configuracion = ConfiguracionElementosOfrenda()
    private(set) var cargando = false
    var mensajeError: String?
    private var haCargado = false
    private var revision = 0
    private var escritura: Task<Void, Never>?
    private let archivos: ArchivoElementosOfrenda


    init(idOfrenda: UUID) {
        self.archivos = ArchivoElementosOfrenda(archivo: Self.ruta(idOfrenda: idOfrenda))
    }

    private static func ruta(idOfrenda: UUID) -> URL {
        URL.applicationSupportDirectory.appendingPathComponent("OfrendaPersonalizada", isDirectory: true)
            .appendingPathComponent("\(idOfrenda.uuidString)_elementos.json")
    }

    static func configuracionGuardada(idOfrenda: UUID) async throws -> ConfiguracionElementosOfrenda {
        let archivo = ArchivoElementosOfrenda(archivo: ruta(idOfrenda: idOfrenda))
        guard let datos = try await archivo.cargar() else { return ConfiguracionElementosOfrenda() }
        return try JSONDecoder().decode(ConfiguracionElementosOfrenda.self, from: datos)
    }

    static func guardarConfiguracionRecibida(_ configuracion: ConfiguracionElementosOfrenda, idOfrenda: UUID) async throws {
        let archivo = ArchivoElementosOfrenda(archivo: ruta(idOfrenda: idOfrenda))
        try await archivo.guardar(JSONEncoder().encode(configuracion), revision: 0)
    }

    func cargar() async {
        guard !haCargado, !cargando else { return }
        cargando = true
        defer { cargando = false; haCargado = true }
        do {
            if let data = try await archivos.cargar() {
                configuracion = try JSONDecoder().decode(ConfiguracionElementosOfrenda.self, from: data)
            }
        } catch {
            mensajeError = "No se pudo recuperar la selección de elementos. Se muestra el altar completo; puedes volver a elegir sus objetos."
        }
    }

    func establecer(_ grupo: GrupoElementoOfrenda, visible: Bool) {
        guard haCargado, !cargando, configuracion.muestra(grupo) != visible else { return }
        var nueva = configuracion
        nueva.establecer(grupo, visible: visible)
        guardar(nueva)
    }

    func reintentarGuardado() { guardar(configuracion, forzar: true) }

    private func guardar(_ nueva: ConfiguracionElementosOfrenda, forzar: Bool = false) {
        guard forzar || nueva != configuracion else { return }
        configuracion = nueva
        revision += 1
        let numero = revision
        escritura?.cancel()
        escritura = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let data = try JSONEncoder().encode(nueva)
                try Task.checkCancellation()
                try await archivos.guardar(data, revision: numero)
            } catch is CancellationError { } catch {
                guard revision == numero else { return }
                mensajeError = "La selección se ve en esta sesión, pero no se pudo guardar en el teléfono. Intenta guardarla de nuevo."
            }
        }
    }
}


private actor ArchivoElementosOfrenda {
    private let archivo: URL
    private var ultimaRevision = 0
    init(archivo: URL) { self.archivo = archivo }

    func cargar() throws -> Data? {
        guard FileManager.default.fileExists(atPath: archivo.path) else { return nil }
        return try Data(contentsOf: archivo)
    }
    func guardar(_ data: Data, revision: Int) throws {
        guard revision >= ultimaRevision else { return }
        try FileManager.default.createDirectory(at: archivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: archivo, options: .atomic)
        ultimaRevision = revision
    }
}
