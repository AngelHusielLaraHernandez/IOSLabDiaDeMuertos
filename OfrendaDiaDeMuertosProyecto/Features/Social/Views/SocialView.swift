//
//  SocialView.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import SwiftUI
import UIKit
import GoogleSignIn

private enum VisibilidadOfrendaSocial: String, CaseIterable, Identifiable {
    case porEnlace, galeria

    var id: Self { self }
    var titulo: String { self == .porEnlace ? "Solo con enlace" : "Visible en Social" }
    var icono: String { self == .porEnlace ? "link" : "person.2" }
    var descripcion: String {
        switch self {
        case .porEnlace: "Solo las cuentas invitadas que reciban el enlace podrán abrirla."
        case .galeria: "Todas las cuentas invitadas podrán encontrarla en la galería."
        }
    }
    var coleccion: String { self == .porEnlace ? "ofrendasPorEnlace" : "publicaciones" }

    func ruta(id: UUID) -> String { coleccion + "/" + id.uuidString.lowercased() }
}

private struct PublicacionSocial: Identifiable, Hashable {
    let id: UUID
    var propietario: String? = nil
    var elementos: ConfiguracionElementosOfrenda? = nil
    let visibilidad: VisibilidadOfrendaSocial

    init(id: UUID = UUID(), titulo: String, autor: String, recuerdo: String, portada: Portada? = nil,
         propietario: String? = nil, elementos: ConfiguracionElementosOfrenda? = nil,
         visibilidad: VisibilidadOfrendaSocial = .galeria) {
        self.id = id
        self.titulo = titulo
        self.autor = autor
        self.recuerdo = recuerdo
        self.portada = portada
        self.propietario = propietario
        self.elementos = elementos
        self.visibilidad = visibilidad
    }

    static func leer(_ doc: SocialFirebase.Documento, visibilidad: VisibilidadOfrendaSocial = .galeria) -> Self? {
        guard let id = UUID(uuidString: doc.id), doc["modelo"] == "Ofrenda-v1",
              let datos = doc["elementos"].data(using: .utf8),
              let configuracion = try? JSONDecoder().decode(ConfiguracionElementosOfrenda.self, from: datos) else { return nil }
        return Self(id: id, titulo: doc["titulo"], autor: doc["autor"], recuerdo: doc["recuerdo"],
                    propietario: doc["propietario"], elementos: configuracion, visibilidad: visibilidad)
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    let titulo: String
    let autor: String
    let recuerdo: String
    var portada: Portada? = nil

    enum Portada: String {
        case huaquechula, mixquic
    }

    static let ejemplos = [
        Self(titulo: "Para quienes nos enseñaron a recordar", autor: "Mariana",
             recuerdo: "En casa empezamos por las velas. Después ponemos el pan y nos quedamos un rato contando historias.",
             portada: .huaquechula),
        Self(titulo: "El pan que compartíamos", autor: "Victor",
             recuerdo: "Cada año dejamos un lugar para el pan que comprábamos juntos de camino a casa.",
             portada: .mixquic)
    ]
}

private enum DestinoSocial: Hashable {
    case guardadas
    case misEnlaces
    case ofrenda(PublicacionSocial)
}

struct SocialView: View {
    let renderSession: OfrendaRenderSession
    let isActive: Bool

    @Binding var enlacePendiente: EnlaceOfrendaSocial?
    @Binding var solicitudCompartir: SolicitudCompartirSocial?
    var esPrevisualizacion = false
    @EnvironmentObject private var ofrendas: OfrendasManager
    @State private var firebase = SocialFirebase()
    @State private var publicaciones: [PublicacionSocial] = []
    @State private var ruta: [DestinoSocial] = []
    @State private var correo = ""
    @State private var clave = ""
    @State private var idOfrenda: UUID?
    @State private var ocupada = false
    @State private var error: String?
    @State private var retirar: PublicacionSocial?
    @State private var likes: Set<UUID> = []
    @State private var guardadas: Set<UUID> = []
    @State private var publicacionParaComentar: PublicacionSocial?
    @State private var mostrarBorrador = false
    @State private var visibilidad = VisibilidadOfrendaSocial.galeria
    @State private var revisionEnlaces = 0
    @State private var titulo = ""
    @State private var fotosBorrador: FotosMarcosStore?
    @State private var retratosSeleccionados: Set<MarcoOfrenda> = []
    private struct EnvioOfrenda: Identifiable {
        var id: UUID { captura.id }
        let captura: CapturaOfrenda
        let enlace: URL
    }
    @State private var envioConfirmado: EnvioOfrenda?
    @State private var envioParaCompartir: EnvioOfrenda?
    @State private var elementosBorrador: ConfiguracionElementosOfrenda?
    private struct SeleccionPortada: Hashable {
        let ofrenda: UUID?
        let retratos: Set<MarcoOfrenda>
    }
    @State private var portadaGenerada: (seleccion: SeleccionPortada, imagen: PortadaAltarSocial)?
    @State private var errorVistaPrevia: String?
    @State private var mostrarRevision = false
    @State private var reporte: ObjetivoReporte?
    @State private var conteos: [UUID: Int] = [:]
    @State private var revisionGaleria = 0
    @State private var sincronizandoGaleria = false
    @State private var revisionEscrituras = 0

    private var sesionVisible: String? {
        isActive && !esPrevisualizacion ? firebase.uid : nil
    }
    @State private var errorPublicacion: String?
    @State private var recuerdo = ""

    var body: some View {
        NavigationStack(path: $ruta) {
            ZStack {
                if esPrevisualizacion {
                    feed(PublicacionSocial.ejemplos, esColeccion: false)
                } else if firebase.uid == nil {
                    acceso
                } else {
                    feed(publicaciones, esColeccion: false)
                        .guiaContextual(.social)
                        .refreshable { await actualizar() }
                }
            }
                .navigationTitle("Social")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if firebase.uid != nil || esPrevisualizacion {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink(value: DestinoSocial.guardadas) {
                                Label("Guardadas", systemImage: "bookmark")
                            }
                        }
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Publicar", systemImage: "plus") {
                                solicitudCompartir = nil
                                visibilidad = .galeria
                                idOfrenda = ofrendas.ofrendasGuardadas.first?.id
                                mostrarBorrador = true
                            }
                        }
                        if !esPrevisualizacion {
                            ToolbarItem(placement: .topBarTrailing) {
                                if firebase.esModerador {
                                    Button("Revisar reportes", systemImage: "flag") { mostrarRevision = true }
                                }
                                Button("Salir", systemImage: "rectangle.portrait.and.arrow.right", action: cerrarSesion)
                            }
                        }
                    }
                }
                .navigationDestination(for: DestinoSocial.self) { destino in
                    switch destino {
                    case .guardadas:
                        let disponibles = esPrevisualizacion ? PublicacionSocial.ejemplos : publicaciones
                        feed(disponibles.filter { guardadas.contains($0.id) }, esColeccion: true)
                            .navigationTitle("Guardadas")
                            .navigationBarTitleDisplayMode(.inline)
                    case .misEnlaces:
                        MisEnlacesSocialView(firebase: firebase, revision: revisionEnlaces)
                    case .ofrenda(let publicacion):
                        DetalleSocialView(
                            publicacion: publicacion,
                            renderSession: renderSession,
                            isActive: isActive,
                            firebase: firebase,
                            revocarEnlace: { try await retirarPublicacion(publicacion) }
                        )
                    }
                }
                .sheet(isPresented: $mostrarBorrador, onDismiss: {
                    envioParaCompartir = envioConfirmado
                    envioConfirmado = nil
                }) { borrador.ofrendaSheet(detents: [.large]) }
                .sheet(item: $envioParaCompartir) { envio in
                    CompartirOfrendaView(captura: envio.captura, enlace: envio.enlace)
                }
                .sheet(isPresented: $mostrarRevision, onDismiss: { Task { await actualizar() } }) {
                    RevisionSocialView(firebase: firebase).ofrendaSheet(detents: [.large])
                }
                .sheet(item: $reporte) { objetivo in
                    ReportarSocialView(firebase: firebase, objetivo: objetivo).ofrendaSheet(detents: [.medium, .large])
                }
                .onChange(of: solicitudCompartir?.id, initial: true) { _, _ in prepararCompartir() }
                .onChange(of: firebase.uid) { _, _ in prepararCompartir() }
                .sheet(item: $publicacionParaComentar) { publicacion in
                    NavigationStack {
                        ScrollView {
                            ComentariosSocialView(publicacion: publicacion, firebase: firebase, isActive: isActive, mostrarTitulo: false)
                                .padding(.vertical, 20)
                                .anchoSocial()
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .fondoSocial()
                        .navigationTitle("Comentarios")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Listo") { publicacionParaComentar = nil }
                            }
                        }
                    }
                    .ofrendaSheet(detents: [.medium, .large])
                }
                .task(id: sesionVisible) { await sincronizarGaleria() }
                .task(id: enlacePendiente) { await abrirEnlace() }
                .alert("Social", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("Aceptar", role: .cancel) { error = nil }
                } message: { Text(error ?? "") }
                .alert("¿Retirar esta publicación?", isPresented: Binding(get: { retirar != nil },
                       set: { if !$0 { retirar = nil } }), presenting: retirar) { publicacion in
                    Button("Retirar", role: .destructive) {
                        Task {
                            do { try await retirarPublicacion(publicacion) }
                            catch { self.error = error.localizedDescription }
                        }
                    }
                    Button("Cancelar", role: .cancel) { retirar = nil }
                } message: { _ in
                    Text("Dejará de aparecer en la galería y su enlace dejará de abrirla.")
                }

        }
    }

    private func feed(_ entradas: [PublicacionSocial], esColeccion: Bool) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if !esColeccion {
                    HStack(alignment: .top) {
                        EncabezadoSocial(titulo: "Galería", descripcion: "Ofrendas y recuerdos del equipo.")
                            .objetivoGuiaContextual("social.galeria")
                        Spacer(minLength: 8)
                        AyudaGuiaContextualButton()
                    }
                    if firebase.uid != nil {
                        NavigationLink(value: DestinoSocial.misEnlaces) {
                            Label("Mis enlaces", systemImage: "link")
                        }
                        .ofrendaSecondaryAction()
                        .objetivoGuiaContextual("social.enlaces")
                    }
                }
                if esPrevisualizacion && !esColeccion {
                    Text("Publicaciones de ejemplo")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                if entradas.isEmpty {
                    ContentUnavailableView(esColeccion ? "Aún no guardas ofrendas" : "Todavía no hay publicaciones",
                                           systemImage: esColeccion ? "bookmark" : "photo.on.rectangle",
                                           description: Text(esColeccion ? "Toca el marcador de una publicación para encontrarla aquí." :
                                                "Publica una ofrenda para compartirla con las personas invitadas."))
                }
                ForEach(entradas) { publicacion in
                    tarjeta(publicacion)
                }
            }
            .padding(.vertical, 16)
            .anchoSocial()
        }
        .fondoSocial()
    }

    private func tarjeta(_ publicacion: PublicacionSocial) -> some View {
        let tieneLike = likes.contains(publicacion.id)
        let guardada = guardadas.contains(publicacion.id)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Text(String(publicacion.autor.prefix(1)))
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 34, height: 34)
                    .background(AppTheme.accent.opacity(0.14), in: .circle)
                    .accessibilityHidden(true)
                Text(publicacion.autor).font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                if let uid = firebase.uid, publicacion.propietario != nil {
                    Spacer()
                    Menu("Opciones", systemImage: "ellipsis") {
                        if publicacion.propietario == uid {
                            Button("Retirar publicación", systemImage: "trash", role: .destructive) { retirar = publicacion }
                        } else {
                            Button("Reportar publicación", systemImage: "flag") { reporte = .init(publicacion: publicacion.id) }
                        }
                    }
                }
            }
            if let portada = publicacion.portada {
                FotografiaCulturalView(idFoto: portada.rawValue, altura: 230)
                    .clipShape(.rect(cornerRadius: 12))
            } else if publicacion.propietario != nil {
                PortadaPublicacionSocial(id: publicacion.id, firebase: firebase)
            }
            HStack(spacing: 2) {
                accion(tieneLike ? "Quitar Me gusta" : "Me gusta", icono: tieneLike ? "heart.fill" : "heart",
                       destacado: tieneLike) {
                    Task { await cambiarMarca(publicacion, favorita: false) }
                }
                accion("Comentarios", icono: "bubble") { publicacionParaComentar = publicacion }
                ShareLink(item: textoCompartido(publicacion)) {
                    iconoAccion("square.and.arrow.up")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Compartir publicación")
                Spacer(minLength: 0)
                accion(guardada ? "Quitar de guardadas" : "Guardar ofrenda",
                       icono: guardada ? "bookmark.fill" : "bookmark", destacado: guardada) {
                    Task { await cambiarMarca(publicacion, favorita: true) }
                }
            }
            if let total = conteos[publicacion.id] {
                Text(total == 1 ? "1 Me gusta" : "\(total) Me gusta")
                    .font(.caption.weight(.semibold))
            }
            Text(publicacion.titulo).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Text(publicacion.recuerdo).font(.subheadline).foregroundStyle(AppTheme.secondaryText)
            NavigationLink(value: DestinoSocial.ofrenda(publicacion)) {
                Label("Ver ofrenda en 3D", systemImage: "cube")
            }
            .ofrendaSecondaryAction()
        }
        .padding(16)
        .ofrendaSurface(cornerRadius: 16)
        .task(id: sesionVisible == nil ? nil : revisionGaleria) {
            if sesionVisible != nil { await cargarLikes(publicacion) }
        }
    }

    private func accion(_ titulo: String, icono: String, destacado: Bool = false, alTocar: @escaping () -> Void) -> some View {
        Button(action: alTocar) {
            iconoAccion(icono, destacado: destacado)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(titulo)
    }

    private func iconoAccion(_ icono: String, destacado: Bool = false) -> some View {
        Image(systemName: icono)
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(destacado ? AppTheme.accent : .white)
            .frame(width: 26, height: 26, alignment: .center)
            // La flecha sobresale del contorno y desplaza el peso visual del símbolo.
            .offset(y: icono == "square.and.arrow.up" ? -2 : 0)
            .frame(width: 44, height: 44, alignment: .center)
            .contentShape(.rect)
    }

    private var borrador: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Menu {
                            Picker("Privacidad", selection: $visibilidad) {
                                ForEach(VisibilidadOfrendaSocial.allCases) { opcion in
                                    Label(opcion.titulo, systemImage: opcion.icono).tag(opcion)
                                }
                            }
                        } label: {
                            Label(visibilidad.titulo, systemImage: visibilidad == .porEnlace ? "lock" : "person.2")
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        .ofrendaSecondaryAction()
                        .accessibilityLabel("Privacidad")
                        .accessibilityValue(visibilidad.titulo)
                        .accessibilityHint(visibilidad.descripcion)
                        .disabled(ocupada)
                        .objetivoGuiaContextual("social.privacidad")
                        Spacer(minLength: 8)
                        AyudaGuiaContextualButton()
                    }
                    CampoSocial(titulo: "Título de la ofrenda") {
                        TextField("Ej. Para mi abuela", text: $titulo, prompt: Text("Ej. Para mi abuela").foregroundStyle(AppTheme.secondaryText))
                    }
                    CampoSocial(titulo: "Recuerdo") {
                        TextField("¿Qué te gustaría recordar?", text: $recuerdo, prompt: Text("¿Qué te gustaría recordar?").foregroundStyle(AppTheme.secondaryText), axis: .vertical)
                            .lineLimit(3...6)
                    }
                    if solicitudCompartir == nil && !ofrendas.ofrendasGuardadas.isEmpty {
                        Picker("Ofrenda", selection: $idOfrenda) {
                            Text("Ofrenda general").tag(nil as UUID?)
                            ForEach(ofrendas.ofrendasGuardadas) { perfil in
                                Text(perfil.nombresResumen).tag(Optional(perfil.id))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .ofrendaSurface(cornerRadius: 14)
                    }
                    if fotosBorrador == nil && errorVistaPrevia == nil {
                        ProgressView("Cargando retratos…")
                    }
                    if let fotosBorrador, !retratosDisponibles.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Compartir retratos").font(.headline)
                            Text("Activa los retratos que quieras mostrar en la foto y en la ofrenda 3D compartidas.")
                                .font(.footnote).foregroundStyle(AppTheme.secondaryText)
                            ForEach(retratosDisponibles) { marco in
                                Toggle(isOn: Binding(get: { retratosSeleccionados.contains(marco) }, set: { activo in
                                    if activo { retratosSeleccionados.insert(marco) }
                                    else { retratosSeleccionados.remove(marco) }
                                })) {
                                    HStack {
                                        if let foto = fotosBorrador.fotos[marco] {
                                            Image(uiImage: foto.imagen).resizable().scaledToFill()
                                                .frame(width: 34, height: 40).clipped().accessibilityHidden(true)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(marco.titulo)
                                            if fotosBorrador.fotos[marco]?.esPredeterminada == true {
                                                Text("Foto de ejemplo")
                                                    .font(.caption)
                                                    .foregroundStyle(AppTheme.secondaryText)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .ofrendaSurface()
                        .disabled(ocupada)
                    }
                    if let elementosBorrador, perfilBorradorCargado {
                        let seleccion = seleccionPortada
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Vista previa de la ofrenda").font(.headline)
                            VistaPreviaAltarSocial(elementos: elementosBorrador, fotos: fotosPortada) { portada in
                                guard seleccion == seleccionPortada else { return }
                                portadaGenerada = (seleccion, portada)
                            }
                            .id(seleccion)
                        }
                    } else if let errorVistaPrevia {
                        Text(errorVistaPrevia).foregroundStyle(AppTheme.accent)
                    }
                    Button {
                        Task { await publicar() }
                    } label: {
                        Text(tituloAccionBorrador).frame(maxWidth: .infinity)
                    }
                    .accionPrincipalSocial()
                    .disabled(ocupada || portadaBorrador == nil || !perfilBorradorCargado || titulo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              titulo.count > 100 || recuerdo.count > 800)
                    if let errorPublicacion { Text(errorPublicacion).font(.footnote).foregroundStyle(AppTheme.accent) }
                }
                .padding(.vertical, 20)
                .anchoSocial()
            }
            .scrollDismissesKeyboard(.interactively)
            .fondoSocial()
            .guiaContextual(.publicarSocial)
            .navigationTitle("Nueva publicación")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        solicitudCompartir = nil
                        mostrarBorrador = false
                    }
                    .disabled(ocupada)
                }
            }
        }
        .task(id: idOfrenda) {
            portadaGenerada = nil
            elementosBorrador = nil
            errorVistaPrevia = nil
            retratosSeleccionados.removeAll()
            let id = idOfrenda ?? OfrendasManager.ofrendaGeneralID
            let almacen = FotosMarcosStore(idOfrenda: id)
            fotosBorrador = nil
            do {
                await almacen.cargar()
                try Task.checkCancellation()
                if let mensaje = almacen.mensajeError {
                    errorVistaPrevia = mensaje
                    return
                }
                let configuracion: ConfiguracionElementosOfrenda
                if let solicitudCompartir { configuracion = solicitudCompartir.elementos }
                else { configuracion = try await ElementosOfrendaStore.configuracionGuardada(idOfrenda: id) }
                try Task.checkCancellation()
                fotosBorrador = almacen
                elementosBorrador = configuracion
            } catch is CancellationError { }
            catch { errorVistaPrevia = error.localizedDescription }
        }
        .interactiveDismissDisabled(ocupada || solicitudCompartir != nil)
    }

    private var seleccionPortada: SeleccionPortada {
        SeleccionPortada(ofrenda: idOfrenda, retratos: retratosSeleccionados)
    }

    private var fotosPortada: [MarcoOfrenda: FotoMarco] {
        let permitidos = retratosSeleccionados.intersection(retratosDisponibles)
        return fotosBorrador?.fotos.filter { permitidos.contains($0.key) } ?? [:]
    }

    private var portadaBorrador: PortadaAltarSocial? {
        guard let portadaGenerada, portadaGenerada.seleccion == seleccionPortada else { return nil }
        return portadaGenerada.imagen
    }

    private var perfilBorradorCargado: Bool {
        fotosBorrador?.idOfrenda == (idOfrenda ?? OfrendasManager.ofrendaGeneralID)
    }

    private var tituloAccionBorrador: String {
        if ocupada { return "Preparando…" }
        if visibilidad == .porEnlace { return "Compartir foto y enlace" }
        return solicitudCompartir == nil ? "Publicar en Social" : "Publicar y compartir"
    }

    private var acceso: some View {
        AccesoGaleriaSocial(
            correo: $correo,
            clave: $clave,
            configurada: firebase.configuracion != nil,
            googleClientID: firebase.configuracion?.googleClientID,
            uidPendiente: firebase.uidPendiente,
            ocupada: ocupada,
            comparteCaptura: solicitudCompartir != nil,
            entrar: { recordar in Task { await entrar(recordar: recordar) } },
            entrarConGoogle: { cliente in Task { await entrarConGoogle(cliente) } }
        )
    }

    private func entrar(recordar: Bool) async {
        guard !ocupada else { return }
        ocupada = true
        defer { ocupada = false; clave = "" }
        do {
            let credencial = CredencialGaleriaSocial(correo: correo.trimmingCharacters(in: .whitespacesAndNewlines),
                                                      clave: clave)
            try await firebase.entrar(correo: credencial.correo, clave: credencial.clave)
            if recordar {
                do { try credencial.guardar() }
                catch { self.error = "Iniciaste sesión, pero el llavero no pudo guardar la cuenta." }
            }
            await abrirEnlace()
        } catch { self.error = error.localizedDescription }
    }

    private func entrarConGoogle(_ cliente: String) async {
        guard !ocupada else { return }
        ocupada = true
        defer { ocupada = false }
        let esquema = cliente.split(separator: ".").reversed().joined(separator: ".")
        let tipos = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        guard tipos.contains(where: { ($0["CFBundleURLSchemes"] as? [String])?.contains(esquema) == true }),
              let escena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                  .first(where: { $0.activationState == .foregroundActive }),
              let raiz = escena.keyWindow?.rootViewController else {
            error = "Esta compilación no tiene configurado el retorno de Google."
            return
        }
        var presentador = raiz
        while let siguiente = presentador.presentedViewController { presentador = siguiente }
        do {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: cliente)
            let resultado = try await GIDSignIn.sharedInstance.signIn(withPresenting: presentador)
            guard let token = resultado.user.idToken?.tokenString else { throw SocialFirebase.Fallo.respuesta }
            try await firebase.entrarConGoogle(idToken: token, accessToken: resultado.user.accessToken.tokenString)
            await abrirEnlace()
        } catch {
            GIDSignIn.sharedInstance.signOut()
            if firebase.uidPendiente != nil { return }
            let fallo = error as NSError
            if fallo.domain != kGIDSignInErrorDomain || fallo.code != -5 {
                self.error = error.localizedDescription
            }
        }
    }

    private func cerrarSesion() {
        GIDSignIn.sharedInstance.signOut()
        correo = ""
        clave = ""
        firebase.salir()
        ruta.removeAll()
        publicaciones.removeAll()
        likes.removeAll()
        guardadas.removeAll()
        conteos.removeAll()
    }

    private func sincronizarGaleria() async {
        guard sesionVisible != nil else { return }
        await actualizar()
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(8)) }
            catch { return }
            guard sesionVisible != nil else { return }
            await actualizar(automaticamente: true)
        }
    }

    private func actualizar(automaticamente: Bool = false) async {
        guard let uid = firebase.uid, !sincronizandoGaleria, !automaticamente || !ocupada else { return }
        sincronizandoGaleria = true
        defer { sincronizandoGaleria = false }
        let revision = revisionEscrituras
        do {
            let documentos = try await firebase.listar("publicaciones", orden: "creada desc", campos: ["titulo", "autor", "recuerdo", "modelo", "elementos", "propietario"])
            let marcas = try await firebase.listar("miembros/\(uid)/marcas", tamanioPagina: 150)
            guard uid == firebase.uid, !Task.isCancelled, revision == revisionEscrituras else { return }
            let vigentes = documentos.compactMap { PublicacionSocial.leer($0) }
            // Conserva los likes guardados antes de que existiera el contador compartido.
            for marca in marcas where marca["tipo"] == "like" {
                guard vigentes.contains(where: { $0.id.uuidString.lowercased() == marca["publicacion"] }) else { continue }
                let reaccion = "publicaciones/\(marca["publicacion"])/likes/\(uid)"
                try await firebase.guardar(reaccion, campos: ["tipo": .texto("like")])
                try await firebase.borrar("miembros/\(uid)/marcas/\(marca.id)")
            }
            guard uid == firebase.uid, !Task.isCancelled, revision == revisionEscrituras else { return }
            publicaciones = vigentes
            let ids = Set(vigentes.map(\.id))
            likes.formIntersection(ids)
            conteos = conteos.filter { ids.contains($0.key) }
            guardadas = Set(marcas.filter { $0["tipo"] == "guardada" }.compactMap { UUID(uuidString: $0["publicacion"]) })
            revisionGaleria += 1
        } catch {
            if !automaticamente && uid == firebase.uid && !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func publicar() async {
        guard let uid = firebase.uid, let portadaBorrador, var seleccion = elementosBorrador,
              perfilBorradorCargado, !ocupada else { return }
        ocupada = true
        errorPublicacion = nil
        defer { ocupada = false }
        do {
            let retratos = try retratosParaPublicar()
            seleccion.establecer(.retrato, visible: !retratos.isEmpty)
            let publicacionID = UUID()
            let envio: EnvioOfrenda?
            if solicitudCompartir != nil || visibilidad == .porEnlace {
                guard let enlace = firebase.enlace(id: publicacionID, soloConEnlace: visibilidad == .porEnlace) else { throw SocialFirebase.Fallo.configuracion }
                let captura = CapturaOfrenda(imagen: portadaBorrador.imagen,
                                             titulo: titulo.trimmingCharacters(in: .whitespacesAndNewlines))
                envio = EnvioOfrenda(captura: captura, enlace: enlace)
            } else {
                envio = nil
            }
            let datos = try JSONEncoder().encode(seleccion)
            let destino = visibilidad
            var campos: [String: SocialFirebase.Campo] = [
                "propietario": .texto(uid), "autor": .texto(firebase.alias),
                "titulo": .texto(titulo.trimmingCharacters(in: .whitespacesAndNewlines)),
                "recuerdo": .texto(recuerdo.trimmingCharacters(in: .whitespacesAndNewlines)),
                "modelo": .texto("Ofrenda-v1"), "elementos": .texto(String(decoding: datos, as: UTF8.self)),
                "portadaAltar": .init(bytesValue: portadaBorrador.jpeg),
                "creada": .init(timestampValue: ISO8601DateFormatter().string(from: Date()))
            ]
            for (marco, foto) in retratos { campos[marco == .izquierdo ? "retratoIzquierdo" : "retratoDerecho"] = .init(bytesValue: foto) }
            try await firebase.guardar(destino.ruta(id: publicacionID), campos: campos)
            guard firebase.uid == uid else { return }
            if destino == .porEnlace { revisionEnlaces += 1 }
            else { revisionEscrituras += 1 }
            if let envio {
                envioConfirmado = envio
                self.solicitudCompartir = nil
            }
            titulo = ""
            recuerdo = ""
            mostrarBorrador = false
            if destino == .galeria { await actualizar() }
        } catch { errorPublicacion = error.localizedDescription }
    }

    private func retirarPublicacion(_ publicacion: PublicacionSocial) async throws {
        try await firebase.borrar(publicacion.visibilidad.ruta(id: publicacion.id))
        if publicacion.visibilidad == .porEnlace {
            revisionEnlaces += 1
            if ruta.last == .ofrenda(publicacion) { ruta.removeLast() }
        } else {
            if ruta.last == .ofrenda(publicacion) { ruta.removeLast() }
            revisionEscrituras += 1
            publicaciones.removeAll { $0.id == publicacion.id }
            await actualizar()
        }
    }

    private func cambiarMarca(_ publicacion: PublicacionSocial, favorita: Bool) async {
        let id = publicacion.id
        var marcas = favorita ? guardadas : likes
        let agregar = !marcas.contains(id)
        if !esPrevisualizacion {
            guard let uid = firebase.uid, !ocupada else { return }
            ocupada = true
            defer { ocupada = false }
            let tipo = favorita ? "guardada" : "like"
            let publicacionID = id.uuidString.lowercased()
            let ruta = favorita ? "miembros/\(uid)/marcas/\(tipo)_\(publicacionID)" :
                "publicaciones/\(publicacionID)/likes/\(uid)"
            do {
                if agregar {
                    try await firebase.guardar(ruta, campos: favorita ? ["tipo": .texto(tipo), "publicacion": .texto(publicacionID)] : ["tipo": .texto("like")])
                } else { try await firebase.borrar(ruta) }
                guard uid == firebase.uid else { return }
                revisionEscrituras += 1
            } catch { self.error = error.localizedDescription; return }
        }
        if agregar { marcas.insert(id) } else { marcas.remove(id) }
        if favorita { guardadas = marcas }
        else {
            likes = marcas
            if esPrevisualizacion { conteos[id] = agregar ? 1 : 0 }
            else { await cargarLikes(publicacion) }
        }
    }

    private func prepararCompartir() {
        guard let solicitudCompartir, firebase.uid != nil else { return }
        ruta.removeAll()
        visibilidad = .porEnlace
        idOfrenda = solicitudCompartir.ofrendaID
        titulo = String(solicitudCompartir.captura.titulo.prefix(100))
        recuerdo = ""
        errorPublicacion = nil
        mostrarBorrador = true
    }

    private var retratosDisponibles: [MarcoOfrenda] {
        guard perfilBorradorCargado, let fotosBorrador,
              elementosBorrador?.muestra(.retrato) == true else { return [] }
        return fotosBorrador.configuracion.visibles.filter { fotosBorrador.fotos[$0] != nil }
    }

    private func retratosParaPublicar() throws -> [MarcoOfrenda: Data] {
        var retratos: [MarcoOfrenda: Data] = [:]
        for marco in retratosDisponibles where retratosSeleccionados.contains(marco) {
            guard let foto = fotosBorrador?.fotos[marco],
                  let jpg = foto.imagen.jpegData(compressionQuality: 0.42),
                  let reducida = PhotoProcessor.thumbnail(from: jpg, maxPixelSize: 360),
                  let datos = UIImage(cgImage: reducida).jpegData(compressionQuality: 0.72),
                  datos.count <= 100_000 else { throw SocialFirebase.Fallo.respuesta }
            retratos[marco] = datos
        }
        return retratos
    }

    private func cargarLikes(_ publicacion: PublicacionSocial) async {
        guard let uid = firebase.uid, publicacion.propietario != nil else { return }
        let id = publicacion.id.uuidString.lowercased()
        let revision = revisionEscrituras
        do {
            let total = try await firebase.contarLikes(publicacion: id)
            let propia = try await firebase.leer("publicaciones/\(id)/likes/\(uid)")
            guard !Task.isCancelled, uid == firebase.uid, revision == revisionEscrituras else { return }
            conteos[publicacion.id] = total
            if propia != nil { likes.insert(publicacion.id) }
            else { likes.remove(publicacion.id) }
        } catch {
            // Un fallo puntual no borra la reacción ya confirmada.
        }
    }

    private func abrirEnlace() async {
        guard let enlace = enlacePendiente, let uid = firebase.uid else { return }
        do {
            let destino: VisibilidadOfrendaSocial = enlace.soloConEnlace ? .porEnlace : .galeria
            let campos = ["propietario", "titulo", "autor", "recuerdo", "modelo", "elementos"]
            let documento = try await firebase.leer(destino.ruta(id: enlace.id), campos: campos)
            guard !Task.isCancelled, enlacePendiente == enlace, firebase.uid == uid else { return }
            guard let documento, let publicacion = PublicacionSocial.leer(documento, visibilidad: destino) else {
                throw SocialFirebase.Fallo.sinOfrenda
            }
            ruta = [.ofrenda(publicacion)]
            enlacePendiente = nil
        } catch {
            guard !Task.isCancelled, enlacePendiente == enlace, firebase.uid == uid else { return }
            enlacePendiente = nil
            self.error = error.localizedDescription
        }
    }

    private func textoCompartido(_ publicacion: PublicacionSocial) -> String {
        let texto = "\(publicacion.titulo)\n\n\(publicacion.recuerdo)\n\nHanal Pixan"
        guard publicacion.propietario != nil, let enlace = firebase.enlace(id: publicacion.id) else { return texto }
        return texto + "\n" + enlace.absoluteString
    }
}

private struct MisEnlacesSocialView: View {
    let firebase: SocialFirebase
    let revision: Int
    @State private var enlaces: [PublicacionSocial] = []
    @State private var cargando = true
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if cargando {
                    ProgressView("Cargando enlaces…")
                } else if let error {
                    Text(error).foregroundStyle(AppTheme.secondaryText)
                    Button("Reintentar") { Task { await cargar() } }.ofrendaSecondaryAction()
                } else if enlaces.isEmpty {
                    ContentUnavailableView("Aún no tienes enlaces", systemImage: "link")
                } else {
                    ForEach(enlaces) { ofrenda in
                        NavigationLink(value: DestinoSocial.ofrenda(ofrenda)) {
                            HStack {
                                Label(ofrenda.titulo, systemImage: "link")
                                Spacer()
                                Image(systemName: "chevron.right").accessibilityHidden(true)
                            }
                            .padding(14)
                            .ofrendaSurface()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 16)
            .anchoSocial()
        }
        .navigationTitle("Mis enlaces")
        .navigationBarTitleDisplayMode(.inline)
        .fondoSocial()
        .task(id: revision) { await cargar() }
        .refreshable { await cargar() }
    }

    private func cargar() async {
        error = nil
        defer { cargando = false }
        do {
            let docs = try await firebase.listarEnlacesPropios()
            try Task.checkCancellation()
            enlaces = docs.compactMap { PublicacionSocial.leer($0, visibilidad: .porEnlace) }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}

private extension SocialFirebase.Documento {
    func retratosCompartidos(maxPixelSize: Int) -> [MarcoOfrenda: FotoMarco] {
        var retratos: [MarcoOfrenda: FotoMarco] = [:]
        for (marco, campo) in [(MarcoOfrenda.izquierdo, "retratoIzquierdo"), (.derecho, "retratoDerecho")] {
            guard let datos = fields[campo]?.bytesValue, datos.count <= 100_000,
                  let imagen = PhotoProcessor.thumbnail(from: datos, maxPixelSize: maxPixelSize) else { continue }
            retratos[marco] = FotoMarco(imagen: UIImage(cgImage: imagen))
        }
        return retratos
    }
}

private struct DetalleSocialView: View {
    let publicacion: PublicacionSocial
    let renderSession: OfrendaRenderSession
    let isActive: Bool
    let firebase: SocialFirebase
    let revocarEnlace: () async throws -> Void
    @State private var confirmarRevocacion = false
    @State private var revocandoEnlace = false
    @State private var errorRevocacion: String?
    @EnvironmentObject private var ofrendas: OfrendasManager
    @State private var guardandoCopia = false
    @State private var errorCopia: String?
    @State private var mostrarVisor = true
    @State private var estadoModelo = ModelLoadState.loading
    @State private var fotos: [MarcoOfrenda: FotoMarco] = [:]
    @State private var detallesListos = false
    @State private var errorDetalle: String?

    private var marcos: ConfiguracionMarcos {
        if fotos.count == 1, let marco = fotos.keys.first { return ConfiguracionMarcos(cantidad: .uno, principal: marco) }
        return ConfiguracionMarcos()
    }

    private var configuracion: ConfiguracionElementosOfrenda {
        var seleccion = publicacion.elementos ?? ConfiguracionElementosOfrenda()
        seleccion.establecer(.retrato, visible: !fotos.isEmpty)
        return seleccion
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(publicacion.titulo)
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(publicacion.autor).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.accent)
                Text(publicacion.recuerdo).foregroundStyle(AppTheme.secondaryText)
                Label(publicacion.propietario == nil ? "Altar 3D de ejemplo" : "Ofrenda en 3D", systemImage: "cube")
                    .font(.headline).foregroundStyle(AppTheme.accent)
                    .accessibilityAddTraits(.isHeader)
                if let errorDetalle {
                    Text(errorDetalle).foregroundStyle(AppTheme.secondaryText)
                    Button("Reintentar") { Task { await cargarDetalle() } }.ofrendaSecondaryAction()
                } else if !detallesListos && publicacion.propietario != nil {
                    ProgressView("Cargando la ofrenda…")
                } else if mostrarVisor && isActive {
                    ZStack {
                        OfrendaModelView(renderSession: renderSession, fotosMarcos: fotos, configuracionMarcos: marcos,
                                         seleccionElementos: configuracion, onLoad: { estadoModelo = $0 },
                                         onSeleccionarMarco: { _ in }, onErrorFoto: { _ in }, mostrarControlesFotos: false)
                        switch estadoModelo {
                        case .loading: ProgressView("Cargando modelo 3D…")
                        case .ready: EmptyView()
                        case .failed: Text("No se pudo cargar el altar.")
                        }
                    }
                    .frame(height: 290)
                    .ofrendaSurface()
                    Text("Arrastra para girar y pellizca para acercar.")
                        .font(.caption).foregroundStyle(AppTheme.secondaryText)
                } else {
                    Button("Cargar altar 3D", systemImage: "cube") {
                        estadoModelo = .loading
                        mostrarVisor = true
                    }
                    .accionPrincipalSocial()
                }
                if detallesListos && publicacion.id != OfrendasManager.ofrendaGeneralID {
                    if ofrendas.ofrendasGuardadas.contains(where: { $0.id == publicacion.id }) {
                        Label("Guardada en Mi ofrenda", systemImage: "checkmark.circle")
                            .foregroundStyle(AppTheme.accent)
                    } else {
                        Button(guardandoCopia ? "Guardando…" : "Guardar en este dispositivo", systemImage: "square.and.arrow.down") {
                            Task { await guardarCopia() }
                        }
                        .accionPrincipalSocial()
                        .disabled(guardandoCopia)
                    }
                    if let errorCopia { Text(errorCopia).foregroundStyle(AppTheme.accent) }
                }
                if publicacion.visibilidad == .galeria {
                    Divider().overlay(AppTheme.secondaryText.opacity(0.15))
                    ComentariosSocialView(publicacion: publicacion, firebase: firebase, isActive: isActive)
                } else if let enlace = firebase.enlace(id: publicacion.id, soloConEnlace: true) {
                    ShareLink(item: enlace) { Label("Compartir enlace", systemImage: "link") }
                        .ofrendaSecondaryAction()
                    if let uid = firebase.uid, publicacion.propietario == uid {
                        Button(revocandoEnlace ? "Desactivando…" : "Desactivar enlace", systemImage: "trash", role: .destructive) {
                            confirmarRevocacion = true
                        }
                        .ofrendaSecondaryAction()
                        .disabled(revocandoEnlace)
                        if let errorRevocacion {
                            Text(errorRevocacion).font(.footnote).foregroundStyle(AppTheme.accent)
                        }
                    }
                }
            }
            .padding(.vertical, 20)
            .anchoSocial()
        }
        .fondoSocial()
        .scrollDismissesKeyboard(.interactively)
        .task(id: publicacion.id) { await cargarDetalle() }
        .navigationTitle("Ofrenda compartida")
        .navigationBarTitleDisplayMode(.inline)
        .alert("¿Desactivar este enlace?", isPresented: $confirmarRevocacion) {
            Button("Desactivar enlace", role: .destructive) { Task { await desactivarEnlace() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("El enlace dejará de abrir la ofrenda. Las copias ya guardadas en otros dispositivos seguirán allí.")
        }
    }

    private func desactivarEnlace() async {
        guard !revocandoEnlace else { return }
        revocandoEnlace = true
        errorRevocacion = nil
        defer { revocandoEnlace = false }
        do { try await revocarEnlace() }
        catch { errorRevocacion = error.localizedDescription }
    }

    private func guardarCopia() async {
        let id = publicacion.id
        guard detallesListos, !guardandoCopia, id != OfrendasManager.ofrendaGeneralID,
              ofrendas.iniciarCopiaRecibida(id) else { return }
        guardandoCopia = true
        errorCopia = nil
        defer {
            guardandoCopia = false
            ofrendas.finalizarCopiaRecibida(id)
        }

        let almacen = FotosMarcosStore(idOfrenda: id)
        await almacen.cargar()
        guard await almacen.guardarRetratosRecibidos(marcos, imagenes: fotos.mapValues(\.imagen)) else {
            errorCopia = almacen.mensajeError ?? "No se pudieron guardar los retratos en este dispositivo."
            return
        }
        do {
            try await ElementosOfrendaStore.guardarConfiguracionRecibida(configuracion, idOfrenda: id)
            let perfil = PersonalizacionOfrenda(id: id, retratos: almacen.configuracion,
                                                recuerdoCompartido: publicacion.recuerdo, tituloRecibido: publicacion.titulo)
            if !ofrendas.agregarOfrenda(perfil) {
                errorCopia = ofrendas.mensajeError
            }
        } catch {
            errorCopia = "No se pudo guardar la ofrenda en este dispositivo. Inténtalo de nuevo."
        }
    }

    private func cargarDetalle() async {
        guard publicacion.propietario != nil else { return }
        errorDetalle = nil
        do {
            let ruta = publicacion.visibilidad.ruta(id: publicacion.id)
            guard let doc = try await firebase.leer(ruta, campos: ["retratoIzquierdo", "retratoDerecho"]) else { throw SocialFirebase.Fallo.sinOfrenda }
            try Task.checkCancellation()
            fotos = doc.retratosCompartidos(maxPixelSize: 360)
            detallesListos = true
        } catch { if !Task.isCancelled { errorDetalle = error.localizedDescription } }
    }

}

private struct ComentariosSocialView: View {
    let publicacion: PublicacionSocial
    let firebase: SocialFirebase
    let isActive: Bool
    var mostrarTitulo = true
    @State private var sincronizando = false
    @State private var revision = 0
    @State private var comentarios: [SocialFirebase.Documento] = []
    @State private var nuevoComentario = ""
    @State private var reporte: ObjetivoReporte?
    @State private var enviando = false
    @State private var error: String?
    private var coleccion: String { "publicaciones/\(publicacion.id.uuidString.lowercased())/comentarios" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if mostrarTitulo {
                Text("Comentarios").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            }
            if comentarios.isEmpty {
                Text("Sé la primera persona en dejar un comentario.")
                    .font(.subheadline).foregroundStyle(AppTheme.secondaryText)
            }
            ForEach(comentarios, id: \.id) { comentario in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(comentario["autor"]).font(.caption.bold()).foregroundStyle(AppTheme.accent)
                        Spacer()
                        if let uid = firebase.uid {
                            Menu("Opciones de comentario", systemImage: "ellipsis") {
                                if comentario["propietario"] == uid {
                                    Button("Borrar mi comentario", systemImage: "trash", role: .destructive) {
                                        Task { await borrar(comentario.id) }
                                    }
                                } else {
                                    Button("Reportar comentario", systemImage: "flag") {
                                        reporte = .init(publicacion: publicacion.id, comentario: comentario.id)
                                    }
                                }
                            }
                        }
                    }
                    Text(comentario["texto"])
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12).ofrendaSurface()
            }
            if publicacion.propietario != nil {
                CampoSocial(titulo: "Tu comentario") {
                    TextField("Escribe un comentario", text: $nuevoComentario, prompt: Text("Escribe un comentario").foregroundStyle(AppTheme.secondaryText), axis: .vertical)
                        .lineLimit(1...4)
                }
                Button(enviando ? "Enviando…" : "Agregar comentario", systemImage: "paperplane") {
                    Task { await comentar() }
                }
                .accionPrincipalSocial()
                .disabled(enviando || nuevoComentario.count > 500 ||
                          nuevoComentario.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let error { Text(error).font(.footnote).foregroundStyle(AppTheme.accent) }
            }
        }
        .task(id: isActive ? firebase.uid : nil) {
            guard isActive, firebase.uid != nil, publicacion.propietario != nil else { return }
            await actualizar()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) }
                catch { return }
                await actualizar(automaticamente: true)
            }
        }
        .sheet(item: $reporte) { objetivo in
            ReportarSocialView(firebase: firebase, objetivo: objetivo).ofrendaSheet(detents: [.medium, .large])
        }
    }

    private func borrar(_ id: String) async {
        do {
            try await firebase.borrar(coleccion + "/" + id)
            revision += 1
            comentarios.removeAll { $0.id == id }
        } catch { self.error = error.localizedDescription }
    }

    private func actualizar(automaticamente: Bool = false) async {
        guard !sincronizando, !automaticamente || !enviando else { return }
        sincronizando = true
        defer { sincronizando = false }
        let revisionInicial = revision
        do {
            let recientes = try await firebase.listar(coleccion, orden: "creada desc")
            guard !Task.isCancelled, revisionInicial == revision else { return }
            comentarios = recientes
        } catch {
            if !automaticamente && !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func comentar() async {
        guard let uid = firebase.uid, !enviando else { return }
        enviando = true
        error = nil
        defer { enviando = false }
        do {
            try await firebase.guardar(coleccion + "/" + UUID().uuidString.lowercased(), campos: [
                "propietario": .texto(uid), "autor": .texto(firebase.alias),
                "texto": .texto(nuevoComentario.trimmingCharacters(in: .whitespacesAndNewlines)),
                "creada": .init(timestampValue: ISO8601DateFormatter().string(from: Date()))
            ])
            revision += 1
            nuevoComentario = ""
            await actualizar()
        } catch { self.error = error.localizedDescription }
    }
}

#Preview("Social · Galería") {
    SocialView(renderSession: OfrendaRenderSession(), isActive: true, enlacePendiente: .constant(nil), solicitudCompartir: .constant(nil), esPrevisualizacion: true)
        .environmentObject(OfrendasManager())
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
}
