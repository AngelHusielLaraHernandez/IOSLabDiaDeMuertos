import SwiftUI

extension View {
    func fondoSocial() -> some View {
        fondoAplicacion()
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    func anchoSocial(padding: CGFloat = 22) -> some View {
        frame(maxWidth: 520)
            .padding(.horizontal, padding)
            .frame(maxWidth: .infinity)
    }

    func accionPrincipalSocial() -> some View {
        buttonStyle(AccionPrincipalSocial())
    }
}

private struct AccionPrincipalSocial: ButtonStyle {
    @Environment(\.isEnabled) private var habilitada

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(habilitada ? AppTheme.background : AppTheme.secondaryText)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(habilitada ? AppTheme.accent : AppTheme.surface, in: .capsule)
            .opacity(configuration.isPressed ? 0.78 : 1)
            .contentShape(.capsule)
    }
}

struct CampoSocial<Contenido: View>: View {
    let titulo: LocalizedStringKey
    var icono: String? = nil
    @ViewBuilder let contenido: () -> Contenido

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(titulo)
                .font(.subheadline.weight(.semibold))
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                if let icono {
                    Image(systemName: icono)
                        .foregroundStyle(AppTheme.accent)
                        .accessibilityHidden(true)
                }
                contenido()
                    .accessibilityLabel(Text(titulo))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 50)
            .ofrendaSurface(cornerRadius: 14)
        }
    }
}

struct EncabezadoSocial: View {
    let titulo: String
    let descripcion: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                ilustracion
                texto
            }
            VStack(alignment: .leading, spacing: 12) {
                ilustracion
                texto
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ilustracion: some View {
        Image(.arteGaleriaSocial)
            .resizable()
            .scaledToFit()
            .frame(width: 86, height: 86)
            .clipShape(.rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }

    private var texto: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(titulo)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text(descripcion)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)
        }
    }
}

struct AccesoGoogleSocial: View {
    let accion: () -> Void
    @Environment(\.isEnabled) private var habilitado

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 12) {
                Image(.marcaAccesoGoogle)
                    .resizable()
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
                Text("Continuar con Google")
                    .font(.custom("GoogleSans-TextMedium", size: 14, relativeTo: .subheadline))
            }
            .foregroundStyle(Color(red: 227 / 255, green: 227 / 255, blue: 227 / 255))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Color(red: 19 / 255, green: 19 / 255, blue: 20 / 255), in: .capsule)
            .overlay {
                Capsule().strokeBorder(Color(red: 142 / 255, green: 145 / 255, blue: 143 / 255))
                    .allowsHitTesting(false)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .opacity(habilitado ? 1 : 0.65)
    }
}
