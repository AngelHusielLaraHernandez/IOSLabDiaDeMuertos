//
//  FotografiaCulturalView.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import SwiftUI


struct FotografiaCulturalView: View {
    let idFoto: String
    var altura: CGFloat = 200
    @State private var imagen: UIImage?
    @State private var cargando = true

    var body: some View {
        if let foto = FotografiasCulturales.foto(id: idFoto) {
            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { geometria in
                    Group {
                        if let imagen {
                            Image(uiImage: imagen).resizable().scaledToFill()
                        } else if cargando {
                            ProgressView("Cargando fotografía…")
                        } else {
                            Label("Fotografía no disponible", systemImage: "photo")
                                .font(.subheadline).foregroundStyle(AppTheme.secondaryText)
                        }
                    }
                    .frame(width: geometria.size.width, height: geometria.size.height)
                    .clipped()
                }
                .frame(height: altura)
                .background(AppTheme.surface)
                .clipShape(.rect(cornerRadius: 16))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(foto.descripcion)
                .accessibilityIdentifier("tradicion.foto.\(idFoto)")
                Text(foto.pie).font(.caption).foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Foto: \(foto.credito)" + (foto.urlLicencia != nil ? " · \(foto.licencia)" : ""))
                    .font(.caption2).foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .task(id: foto.archivo) {
                imagen = nil; cargando = true
                do { imagen = try await FotografiasCulturalesLoader.shared.imagen(archivo: foto.archivo) }
                catch is CancellationError { return }
                catch { imagen = nil }
                cargando = false
            }
        }
    }
}
