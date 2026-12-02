//
//  OfrendaCatalog.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import simd


enum OfrendaCatalog {
    static let elementosDelAltar: [ElementoOfrenda] = [
        ElementoOfrenda(
            nombre: "Flores", icono: .flores,
            anclaNormalizada: SIMD3<Float>(-0.28, 0.52, 0.05)
        ),
        ElementoOfrenda(
            nombre: "Retrato", icono: .retrato,
            anclaNormalizada: SIMD3<Float>(0.06, 0.56, 0.0)
        ),
        ElementoOfrenda(
            nombre: "Velas", icono: .velas,
            anclaNormalizada: SIMD3<Float>(-0.22, 0.38, 0.12)
        ),
        ElementoOfrenda(
            nombre: "Papel", icono: .papel,
            anclaNormalizada: SIMD3<Float>(0.25, 0.78, 0.0)
        ),
        ElementoOfrenda(
            nombre: "Agua y sal", icono: .agua,
            anclaNormalizada: SIMD3<Float>(-0.32, 0.24, 0.22)
        ),
        ElementoOfrenda(
            nombre: "Calaveritas", icono: .calaveritas,
            anclaNormalizada: SIMD3<Float>(0.24, 0.38, 0.15)
        ),
        ElementoOfrenda(
            nombre: "Pan", icono: .pan,
            anclaNormalizada: SIMD3<Float>(0.0, 0.22, 0.28)
        ),
        ElementoOfrenda(
            nombre: "Comida", icono: .comida,
            anclaNormalizada: SIMD3<Float>(-0.18, 0.20, 0.28)
        ),
        ElementoOfrenda(
            nombre: "Caña de azúcar", icono: .cana,
            anclaNormalizada: SIMD3<Float>(-0.34, 0.22, 0.35),
            entidadesAncla: ["comida__012", "comida__013"],
            zoomMaximoEtiqueta: 0.9
        ),
        ElementoOfrenda(
            nombre: "Frutas", icono: .frutas,
            anclaNormalizada: SIMD3<Float>(-0.14, 0.2, 0.23),
            entidadesAncla: ["comida__003", "comida__004", "comida__010", "comida__011"],
            zoomMaximoEtiqueta: 0.9
        ),
        ElementoOfrenda(
            nombre: "Incienso", icono: .incienso,
            anclaNormalizada: SIMD3<Float>(-0.13, 0.3, 0.18),
            entidadesAncla: ["copal__002", "copal__004"],
            zoomMaximoEtiqueta: 0.9
        ),
        ElementoOfrenda(
            nombre: "Cigarro", icono: .cigarro,
            anclaNormalizada: SIMD3<Float>(-0.32, 0.22, 0.37),
            entidadesAncla: ["recuerdos__001", "recuerdos__002"],
            zoomMaximoEtiqueta: 0.9
        ),
        ElementoOfrenda(
            nombre: "Tequila", icono: .tequila,
            anclaNormalizada: SIMD3<Float>(0.38, 0.21, 0.36),
            entidadesAncla: ["bebidas__006"],
            zoomMaximoEtiqueta: 0.9
        )
    ]
}
