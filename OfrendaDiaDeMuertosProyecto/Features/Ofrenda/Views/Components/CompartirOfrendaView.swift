//
//  CompartirOfrendaView.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import SwiftUI
import UIKit
import LinkPresentation
import UniformTypeIdentifiers


struct CapturaOfrenda: Identifiable {
    let id = UUID()
    let imagen: UIImage
    let titulo: String
}

struct SolicitudCompartirSocial: Identifiable {
    var id: UUID { captura.id }
    let captura: CapturaOfrenda
    let ofrendaID: UUID
    let elementos: ConfiguracionElementosOfrenda
}

struct CompartirOfrendaView: UIViewControllerRepresentable {
    let captura: CapturaOfrenda
    let enlace: URL

    var elementosCompartidos: [Any] {
        [FuenteCapturaOfrenda(captura, enlace: enlace), enlace]
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: elementosCompartidos, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}


private final class FuenteCapturaOfrenda: NSObject, UIActivityItemSource {
    private let captura: CapturaOfrenda
    private let enlace: URL

    init(_ captura: CapturaOfrenda, enlace: URL) {
        self.captura = captura
        self.enlace = enlace
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        captura.imagen
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        captura.imagen
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        captura.titulo
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?) -> String {
        UTType.png.identifier
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = captura.titulo
        metadata.originalURL = enlace
        metadata.url = enlace
        let imagen = NSItemProvider(object: captura.imagen)
        metadata.imageProvider = imagen
        metadata.iconProvider = imagen
        return metadata
    }
}
