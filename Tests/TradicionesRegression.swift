//
//  TradicionesRegression.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import Foundation

@main
struct TradicionesRegression {
    @MainActor static func main() {
        var comprobaciones = 0
        func comprobar(_ valor: @autoclosure () -> Bool, _ mensaje: String) {
            precondition(valor(), mensaje); comprobaciones += 1
        }
        let suite = "tradiciones-pruebas-\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let progreso = ProgresoRecorridoStore(defaults: defaults)
        comprobar(progreso.cantidad == 0, "Un recorrido nuevo debe empezar vacío")
        comprobar(progreso.total == OfrendaCatalog.elementosDelAltar.count, "El recorrido debe incluir los 13 grupos físicos del altar")
        comprobar(OfrendaCatalog.elementosDelAltar.count == 13, "La exploración reúne los 13 elementos del altar")
        comprobar(OfrendaCatalog.elementosDelAltar.contains { $0.id == "Calaveritas" && $0.icono == .calaveritas }, "La figura dulce conserva el identificador y el icono del altar")
        progreso.visitar(nombre: "Calaveritas literarias")
        comprobar(progreso.cantidad == 0, "Un tema retirado no suma progreso")
        progreso.visitar(nombre: "No existe")
        comprobar(progreso.cantidad == 0, "Un ID inválido no suma progreso")
        progreso.visitar(nombre: "Flores"); progreso.visitar(nombre: "Flores"); progreso.visitar(nombre: "Cempasúchil")
        comprobar(progreso.cantidad == 1, "Revisitar y usar alias no suma varias veces")
        for (indice, elemento) in OfrendaCatalog.elementosDelAltar.enumerated() {
            progreso.visitar(nombre: elemento.nombre)
            comprobar(progreso.cantidad == indice + 1, "Cada elemento real suma una sola visita")
        }
        comprobar(progreso.completo, "La insignia corresponde a los 13 elementos")
        let reabierto = ProgresoRecorridoStore(defaults: defaults)
        comprobar(reabierto.visitados == progreso.visitados, "Las visitas deben recuperarse al crear de nuevo el almacén")
        comprobar(reabierto.nombresVisitados == Set(OfrendaCatalog.elementosDelAltar.map(\.nombre)), "El contador anterior debe recibir nombres compatibles")
        for alias in ["Pan de muerto", "Papel picado", "Vaso de tequila"] { reabierto.visitar(nombre: alias) }
        comprobar(reabierto.cantidad == 13, "Los alias no alteran el total máximo")
        defaults.set(["flores", "futuro-invalido", "flores"], forKey: "ofrenda.recorrido.v1")
        comprobar(ProgresoRecorridoStore(defaults: defaults).visitados == [.flores], "Una clave desconocida no rompe la reapertura")
        let urlFotos = URL(fileURLWithPath: CommandLine.arguments[1])
        let datosFotos = try! Data(contentsOf: urlFotos)
        let fotos = try! JSONDecoder().decode([FotografiaCultural].self, from: datosFotos)
        comprobar(fotos.map(\.id).sorted() == ["huaquechula", "mixquic"], "El manifiesto contiene las dos portadas de ejemplo de Social")
        for foto in fotos {
            comprobar(foto.fuente.scheme == "https" && !foto.credito.isEmpty, "Las portadas conservan crédito y publicación original")
            comprobar(!foto.pie.isEmpty && !foto.descripcion.isEmpty, "Las fotos tienen contexto y descripción accesible")
            let archivo = urlFotos.deletingLastPathComponent().appendingPathComponent(foto.archivo)
            let datos = try? Data(contentsOf: archivo)
            comprobar(datos?.starts(with: [0xFF, 0xD8]) == true, "La fotografía enlazada existe y es JPEG")
            comprobar((datos?.count ?? Int.max) < 400_000, "Las imágenes culturales no cargan originales pesados")
        }
        let nombresFicha = ["Cempasúchil", "Retrato", "Velas", "Papel picado", "Agua y sal", "Pan de muerto",
                            "Comida", "Caña de azúcar", "Frutas", "Incienso y copal", "Cigarro", "Vaso de tequila"]
        for nombre in nombresFicha {
            let hitos = HistoriasDocumentadas.hitos(para: nombre)
            comprobar(!hitos.isEmpty, "Toda ficha conserva su contenido para Conocer más")
            comprobar(hitos.allSatisfy { !$0.fuentes.isEmpty && $0.fuentes.allSatisfy { $0.url?.scheme == "https" } },
                      "Las cronologías no regresan a referencias genéricas sin publicación")
        }
        comprobar(OfrendaCatalog.historiaCalaveritas.allSatisfy { !$0.fuentes.isEmpty && $0.fuentes.allSatisfy { $0.url != nil } },
                  "La ficha de azúcar conserva su cronología documentada")
        print("TRADICIONES_OK: \(comprobaciones) comprobaciones")
    }
}
