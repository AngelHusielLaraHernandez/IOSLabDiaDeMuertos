import SwiftUI
import UIKit

struct PortadaPublicacionSocial: View {
    let id: UUID
    let firebase: SocialFirebase
    @State private var imagen: UIImage?

    var body: some View {
        ZStack {
            if let imagen {
                Image(uiImage: imagen)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("Vista previa del altar")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 1)
        .background(AppTheme.background)
        .clipShape(.rect(cornerRadius: 12))
        .task(id: firebase.uid) {
            imagen = nil
            guard let uid = firebase.uid,
                  let doc = try? await firebase.leer("publicaciones/\(id.uuidString.lowercased())", campos: ["portadaAltar"]),
                  let datos = doc.fields["portadaAltar"]?.bytesValue, datos.count <= 100_000,
                  !Task.isCancelled, firebase.uid == uid,
                  let miniatura = PhotoProcessor.thumbnail(from: datos, maxPixelSize: 680) else { return }
            imagen = UIImage(cgImage: miniatura)
        }
    }
}

struct PortadaAltarSocial {
    let imagen: UIImage
    let jpeg: Data
}

struct VistaPreviaAltarSocial: View {
    let elementos: ConfiguracionElementosOfrenda
    let fotos: [MarcoOfrenda: FotoMarco]
    let alCapturar: (PortadaAltarSocial) -> Void
    @State private var session = OfrendaRenderSession()
    @State private var estado = ModelLoadState.loading
    @State private var intento = 0
    @State private var imagen: UIImage?
    @State private var fallo = false

    private var configuracion: ConfiguracionElementosOfrenda {
        var configuracion = elementos
        configuracion.establecer(.retrato, visible: !fotos.isEmpty)
        return configuracion
    }

    private var marcos: ConfiguracionMarcos {
        if fotos.count == 1, let marco = fotos.keys.first {
            return ConfiguracionMarcos(cantidad: .uno, principal: marco)
        }
        return ConfiguracionMarcos()
    }

    var body: some View {
        ZStack {
            AppTheme.background
            if let imagen {
                Image(uiImage: imagen)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("Vista previa del altar")
            } else if fallo {
                Button("Reintentar vista previa", systemImage: "arrow.clockwise") {
                    fallo = false
                    estado = .loading
                    intento += 1
                }
                .ofrendaSecondaryAction()
            } else {
                OfrendaModelView(renderSession: session, fotosMarcos: fotos, configuracionMarcos: marcos,
                                 seleccionElementos: configuracion, onLoad: {
                                     estado = $0
                                     if case .failed = $0 { fallo = true }
                                 },
                                 onSeleccionarMarco: { _ in }, onErrorFoto: { _ in },
                                 mostrarControlesFotos: false)
                    .id(intento)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ProgressView("Preparando vista previa…")
            }
        }
        .frame(height: 230)
        .clipShape(.rect(cornerRadius: 12))
        .task(id: estado == .ready ? intento : nil) {
            guard estado == .ready, imagen == nil else { return }
            do {
                let foto = try await session.capturarOfrenda()
                try Task.checkCancellation()
                guard let png = foto.pngData(),
                      let miniatura = PhotoProcessor.thumbnail(from: png, maxPixelSize: 680) else {
                    throw OfrendaRenderSession.ErrorCaptura.fallida
                }
                let reducida = UIImage(cgImage: miniatura)
                guard let datos = reducida.jpegData(compressionQuality: 0.74), datos.count <= 100_000 else {
                    throw OfrendaRenderSession.ErrorCaptura.fallida
                }
                alCapturar(PortadaAltarSocial(imagen: foto, jpeg: datos))
                imagen = reducida
            } catch is CancellationError { }
            catch { fallo = true }
        }
    }
}
