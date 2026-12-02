import SwiftUI
import UIKit

struct ObjetivoReporte: Identifiable {
    let publicacion: UUID
    var comentario: String? = nil
    var id: String { publicacion.uuidString.lowercased() + (comentario.map { "/" + $0 } ?? "") }
}

struct ReportarSocialView: View {
    let firebase: SocialFirebase
    let objetivo: ObjetivoReporte
    @Environment(\.dismiss) private var dismiss
    @State private var motivo = "Contenido inapropiado"
    @State private var enviando = false
    @State private var enviado = false
    @State private var error: String?
    private let motivos = ["Contenido inapropiado", "Datos personales", "Acoso o spam", "Otro"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if enviado {
                        Label("Reporte enviado", systemImage: "checkmark.circle.fill")
                            .font(.headline).foregroundStyle(AppTheme.accent)
                        Text("El equipo podrá revisar el contenido reportado.")
                            .foregroundStyle(AppTheme.secondaryText)
                    } else {
                        Text("El reporte se envía en privado al equipo de moderación.")
                            .foregroundStyle(AppTheme.secondaryText)
                        Picker("Motivo", selection: $motivo) {
                            ForEach(motivos, id: \.self) { Text($0) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .ofrendaSurface(cornerRadius: 14)
                        Button(enviando ? "Enviando…" : "Enviar reporte") { Task { await enviar() } }
                            .accionPrincipalSocial().disabled(enviando)
                        if let error { Text(error).foregroundStyle(AppTheme.accent) }
                    }
                }
                .padding(.vertical, 22)
                .anchoSocial()
            }
            .fondoSocial()
            .navigationTitle(objetivo.comentario == nil ? "Reportar publicación" : "Reportar comentario")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(enviado ? "Listo" : "Cerrar") { dismiss() }.disabled(enviando)
                }
            }
            .interactiveDismissDisabled(enviando)
        }
    }

    private func enviar() async {
        guard let uid = firebase.uid, !enviando else { return }
        enviando = true
        error = nil
        defer { enviando = false }
        do {
            try await firebase.guardar("reportes/" + UUID().uuidString.lowercased(), campos: [
                "reportante": .texto(uid), "publicacion": .texto(objetivo.publicacion.uuidString.lowercased()),
                "comentario": .texto(objetivo.comentario ?? ""), "motivo": .texto(motivo),
                "creada": .init(timestampValue: ISO8601DateFormatter().string(from: Date()))
            ])
            enviado = true
        } catch { self.error = error.localizedDescription }
    }
}

struct RevisionSocialView: View {
    let firebase: SocialFirebase
    @Environment(\.dismiss) private var dismiss
    @State private var reportes: [SocialFirebase.Documento] = []
    @State private var fragmentos: [String: String] = [:]
    @State private var retratos: [String: [UIImage]] = [:]
    @State private var pendientes: Set<String> = []
    @State private var seleccionado: String?
    @State private var cargando = true
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    contenidoReportes
                }
                .padding(.vertical, 20)
                .anchoSocial()
            }
            .fondoSocial()
            .navigationTitle("Revisar reportes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } } }
            .refreshable { await cargar() }
            .task { await cargar() }
            .confirmationDialog("¿Retirar el contenido reportado?", isPresented: Binding(
                get: { seleccionado != nil }, set: { if !$0 { seleccionado = nil } }
            ), presenting: seleccionado) { id in
                Button("Retirar contenido", role: .destructive) {
                    if let reporte = reportes.first(where: { $0.id == id }) {
                        Task { await resolver(reporte, retirar: true) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var contenidoReportes: some View {
        if cargando { ProgressView("Cargando reportes…") }
        else if reportes.isEmpty && error == nil {
            ContentUnavailableView("Sin reportes pendientes", systemImage: "flag")
        }
        if let error { Text(error).foregroundStyle(AppTheme.accent) }
        ForEach(reportes, id: \.id) { reporte in
            VStack(alignment: .leading, spacing: 10) {
                Text(reporte["motivo"]).font(.headline)
                Text(reporte["comentario"].isEmpty ? "Publicación" : "Comentario")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppTheme.accent)
                Text(fragmentos[reporte.id] ?? "Contenido no disponible.")
                    .foregroundStyle(AppTheme.secondaryText)
                if let fotos = retratos[reporte.id], !fotos.isEmpty {
                    HStack {
                        ForEach(fotos.indices, id: \.self) { indice in
                            Image(uiImage: fotos[indice]).resizable().scaledToFit()
                                .frame(height: 100)
                                .clipShape(.rect(cornerRadius: 8))
                                .accessibilityLabel("Retrato adjunto \(indice + 1)")
                        }
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack { acciones(reporte) }
                    VStack(alignment: .leading) { acciones(reporte) }
                }
                .disabled(pendientes.contains(reporte.id))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .ofrendaSurface(cornerRadius: 16)
        }
    }

    @ViewBuilder private func acciones(_ reporte: SocialFirebase.Documento) -> some View {
        Button("Descartar reporte") { Task { await resolver(reporte, retirar: false) } }
            .buttonStyle(.borderless)
        Button("Retirar contenido", role: .destructive) { seleccionado = reporte.id }
            .buttonStyle(.borderless)
    }

    private func ruta(_ reporte: SocialFirebase.Documento) -> String {
        let base = "publicaciones/" + reporte["publicacion"]
        return reporte["comentario"].isEmpty ? base : base + "/comentarios/" + reporte["comentario"]
    }

    private func cargar() async {
        error = nil
        defer { cargando = false }
        do {
            reportes = try await firebase.listar("reportes", orden: "creada desc")
            for reporte in reportes {
                let contenido = try await firebase.leer(ruta(reporte))
                if let contenido, reporte["comentario"].isEmpty {
                    retratos[reporte.id] = ["retratoIzquierdo", "retratoDerecho"].compactMap { campo in
                        guard let datos = contenido.fields[campo]?.bytesValue, datos.count <= 100_000,
                              let imagen = PhotoProcessor.thumbnail(from: datos, maxPixelSize: 360) else { return nil }
                        return UIImage(cgImage: imagen)
                    }
                }
                fragmentos[reporte.id] = contenido.map {
                    reporte["comentario"].isEmpty ? $0["titulo"] + "\n" + $0["recuerdo"] : $0["texto"]
                }
            }
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }

    private func resolver(_ reporte: SocialFirebase.Documento, retirar: Bool) async {
        guard pendientes.insert(reporte.id).inserted else { return }
        defer { pendientes.remove(reporte.id) }
        do {
            if retirar, try await firebase.leer(ruta(reporte)) != nil { try await firebase.borrar(ruta(reporte)) }
            try await firebase.borrar("reportes/" + reporte.id)
            reportes.removeAll { $0.id == reporte.id }
        } catch { self.error = error.localizedDescription }
    }
}
