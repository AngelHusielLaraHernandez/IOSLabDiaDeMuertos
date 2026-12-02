import SwiftUI
import UIKit

struct AccesoGaleriaSocial: View {
    @Binding var correo: String
    @Binding var clave: String
    let configurada: Bool
    let googleClientID: String?
    let uidPendiente: String?
    let ocupada: Bool
    let comparteCaptura: Bool
    let entrar: (Bool) -> Void
    let entrarConGoogle: (String) -> Void

    @FocusState private var campoActivo: Campo?
    @State private var recordar = false
    @State private var errorLlavero = false

    private enum Campo: Hashable { case correo, clave }

    private var puedeEntrar: Bool {
        !ocupada && !correo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !clave.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                EncabezadoSocial(titulo: "Galería privada", descripcion: "Un espacio para compartir y explorar las ofrendas del equipo.")
                if comparteCaptura {
                    Label("Inicia sesión para compartir la foto junto con el enlace de la ofrenda.", systemImage: "square.and.arrow.up")
                        .font(.footnote).foregroundStyle(AppTheme.accent)
                }
                if configurada {
                    if let uidPendiente { invitacion(uidPendiente) }
                    formulario
                } else {
                    ContentUnavailableView("Firebase sin vincular", systemImage: "person.crop.circle.badge.exclamationmark",
                                           description: Text("Esta compilación necesita la configuración de la beta."))
                }
            }
            .padding(.vertical, 24)
            .anchoSocial()
        }
        .scrollDismissesKeyboard(.interactively)
        .fondoSocial()
        .task {
            guard correo.isEmpty, clave.isEmpty, let guardada = CredencialGaleriaSocial.cargar() else { return }
            correo = guardada.correo
            clave = guardada.clave
            recordar = true
        }
    }

    private var formulario: some View {
        VStack(alignment: .leading, spacing: 15) {
            if let googleClientID {
                AccesoGoogleSocial {
                    campoActivo = nil
                    entrarConGoogle(googleClientID)
                }
                .disabled(ocupada)
                HStack(spacing: 12) {
                    Rectangle().frame(height: 1).foregroundStyle(AppTheme.secondaryText.opacity(0.25)).accessibilityHidden(true)
                    Text("O con tu correo de prueba")
                        .font(.footnote.weight(.medium))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AppTheme.secondaryText)
                        .layoutPriority(1)
                    Rectangle().frame(height: 1).foregroundStyle(AppTheme.secondaryText.opacity(0.25)).accessibilityHidden(true)
                }
            }
            CampoSocial(titulo: "Correo de prueba", icono: "envelope") {
                TextField("Correo de prueba", text: $correo, prompt: Text(verbatim: "nombre@ejemplo.com").foregroundStyle(AppTheme.secondaryText))
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($campoActivo, equals: .correo)
                    .submitLabel(.next)
                    .onSubmit { campoActivo = .clave }
            }
            CampoSocial(titulo: "Contraseña", icono: "lock") {
                SecureField("Contraseña", text: $clave, prompt: Text("Tu contraseña").foregroundStyle(AppTheme.secondaryText))
                    .textContentType(.password)
                    .focused($campoActivo, equals: .clave)
                    .submitLabel(.go)
                    .onSubmit { enviar() }
            }
            Toggle("Recordar cuenta en este dispositivo", isOn: $recordar)
                .tint(AppTheme.accent)
                .disabled(ocupada)
                .onChange(of: recordar) { _, activo in
                    if !activo { errorLlavero = !CredencialGaleriaSocial.olvidar() }
                    else { errorLlavero = false }
                }
            if errorLlavero {
                Text("No se pudo borrar la cuenta del llavero.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.accent)
            }
            Button(action: enviar) {
                if ocupada {
                    HStack(spacing: 9) {
                        ProgressView().tint(AppTheme.secondaryText)
                        Text("Iniciando sesión…")
                    }
                } else {
                    Text("Iniciar sesión")
                }
            }
            .accionPrincipalSocial()
            .disabled(!puedeEntrar)
        }
    }

    private func invitacion(_ uid: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Invitación pendiente", systemImage: "lock.badge.clock")
                .font(.headline).foregroundStyle(AppTheme.accent)
            Text("Google verificó tu cuenta. Envía este identificador al equipo para que active tu acceso y vuelve a iniciar sesión.")
                .font(.subheadline).foregroundStyle(AppTheme.secondaryText)
            Button("Copiar identificador", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = uid
            }
            .ofrendaSecondaryAction()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .ofrendaSurface(cornerRadius: 16)
    }

    private func enviar() {
        guard puedeEntrar else { return }
        campoActivo = nil
        entrar(recordar)
    }
}

#Preview("Social · Acceso") {
    NavigationStack {
        AccesoGaleriaSocial(correo: .constant(""), clave: .constant(""), configurada: true,
                            googleClientID: "preview", uidPendiente: nil, ocupada: false, comparteCaptura: false,
                            entrar: { _ in }, entrarConGoogle: { _ in })
            .navigationTitle("Social")
            .navigationBarTitleDisplayMode(.inline)
    }
}
