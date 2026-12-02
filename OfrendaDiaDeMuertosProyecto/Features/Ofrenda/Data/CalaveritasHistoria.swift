//
//  CalaveritasHistoria.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import SwiftUI

extension OfrendaCatalog {
    static let historiaCalaveritas: [HitoHistorico] = [
        HitoHistorico(
            epoca: "Intercambio cultural", titulo: "La confitería del azúcar",
            descripcion: "Agricultura relaciona las figuras de azúcar con la técnica española del alfeñique y las adaptaciones de la celebración de difuntos. Una figura dulce no es un cráneo arqueológico transformado sin cambios.",
            colorPunto: .yellow,
            fuentes: [fuenteCalavera(ReferenciasOfrenda.azucar, periodo: "Contexto de elaboración")]
        ),
        HitoHistorico(
            epoca: "Oficio regional", titulo: "Toluca y sus talleres",
            descripcion: "La documentación municipal explica la trayectoria de la confitería toluqueña y su feria. Acredita un oficio local, sin fijar allí el nacimiento de todas las figuras de azúcar mexicanas.",
            colorPunto: .orange,
            fuentes: [fuenteCalavera(ReferenciasOfrenda.alfenique, periodo: "Tradición de Toluca")]
        ),
        HitoHistorico(
            epoca: "Expresiones actuales", titulo: "Dulce, gráfica y memoria",
            descripcion: "El Archivo General de la Nación distingue representaciones de calaveras en impresos, cartonería y dulces. Comparten una imagen, pero sus materiales y trayectorias son distintos.",
            colorPunto: .purple,
            fuentes: [fuenteCalavera(ReferenciasOfrenda.grabado, periodo: "Diversidad de expresiones")]
        )
    ]

    private static func fuenteCalavera(_ fuente: FuenteCultural, periodo: String) -> FuenteDocumental {
        FuenteDocumental(periodo: periodo, titulo: fuente.titulo,
                         detalle: "Publicación institucional. Consultada el 28 de octubre de 2026.",
                         referencia: fuente.titulo, url: fuente.url)
    }
}
