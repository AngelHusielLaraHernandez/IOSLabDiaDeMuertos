# Beta social de Hanal Pixan

Social usa Firebase Authentication y Cloud Firestore con sus APIs REST. El resto de la app sigue funcionando con sus datos locales. La compilación muestra un estado de configuración en Social hasta que se vincule a Firebase.

## Entorno desplegado

La beta usa el proyecto `hanal-pixan-beta` en plan Spark, con Firestore en `northamerica-south1` y acceso por cuentas invitadas. El origen de enlaces es `https://hanal-pixan-beta.web.app`. Las reglas y Hosting están desplegados, y el plist local se incluye al compilar en la Mac configurada.

Las cinco cuentas sintéticas para la prueba están guardadas en el archivo privado `Descargas/Hanal Pixan Beta - cuentas privadas.json`. Usa una por iPhone y evita añadir datos reales durante la prueba.

La configuración de Hosting sirve el archivo de asociación de Apple. Los Universal Links requieren que la compilación de los teléfonos esté firmada por el equipo de Apple configurado en Xcode, con Associated Domains en el perfil. La prueba de Firebase con dos cuentas ya pasó por API. Sigue pendiente abrir el enlace desde Mensajes o WhatsApp en dos iPhones físicos.

## Vincular el proyecto de pruebas

1. Registra la app Apple `Tenshi.OfrendaDiaDeMuertosProyecto` en el proyecto de Firebase de la beta.
2. Descarga `GoogleService-Info.plist` y cópialo en `OfrendaDiaDeMuertosProyecto/Resources/`. La app utiliza `PROJECT_ID` y `API_KEY`. Guarda el archivo localmente y nunca incluyas una clave de cuenta de servicio en la app.
3. Activa Authentication con correo y contraseña y crea Cloud Firestore en el proyecto de pruebas. Crea las cuentas invitadas en Authentication. En Firestore crea un documento `miembros/{UID}` por cuenta con el campo de texto `alias`. La existencia del documento da acceso. Bórralo para retirar el acceso.
4. Revisa y despliega `firestore.rules` al proyecto de pruebas explícito. Desde la raíz, con Firebase CLI autenticado, usa `firebase deploy --only firestore:rules --project ID_DEL_PROYECTO_DE_BETA`. Revisa las reglas activas antes si el proyecto ya tiene datos o aplicaciones.
5. Compila e instala en los dos iPhones de prueba. Entra con cuentas distintas y comprueba: publicar, actualizar la galería desde el otro teléfono, abrir el altar, comentar, marcar favoritos, dar like y retirar. Verifica además que una cuenta sin documento de miembro queda fuera y que un miembro no pueda retirar una publicación ajena.

Mientras la pestaña Social está activa, la beta consulta las publicaciones y los Me gusta cada 8 segundos y actualiza los comentarios abiertos cada 5 segundos. Los intervalos se suman al tiempo de red y las consultas se detienen al salir de Social o al pasar la app a segundo plano.

## Enlaces

SwiftUI reconoce enlaces HTTPS del origen `SOCIAL_LINK_ORIGIN` en el plist. Las rutas son `/ofrendas/{UUID}` para la galería y `/ofrendas/enlace/{UUID}` para las ofrendas compartidas solo por enlace.

Debug y Release se pueden firmar con un Personal Team. Esa firma permite instalar y probar la app en un dispositivo. Cuando iOS abra el enlace HTTPS en el navegador, pulsa **Abrir en Hanal Pixan**. La página usa `hanalpixan-beta://abrir` para pasar la ruta de la ofrenda a la app instalada. Para probar la apertura automática en la app, usa un equipo y perfil compatibles con Associated Domains. En esa compilación, configura `Code Signing Entitlements` con `HanalPixan.entitlements` en Xcode, o pasa `CODE_SIGN_ENTITLEMENTS=HanalPixan.entitlements` a `xcodebuild`. Verifica que el identificador del equipo y el bundle coincidan con `/.well-known/apple-app-site-association` en Hosting.

## Compartir y moderar

- Toca **Compartir** en el altar para elegir **Solo con enlace** o **Visible en Social**. El menú de iOS recibe la captura y el enlace HTTPS como elementos separados. Las ofrendas que se comparten solo por enlace quedan fuera de la galería y se abren en 3D para las cuentas invitadas que lo reciban. Su autor puede volver a compartirlo o desactivarlo en **Social > Mis enlaces**.
- Los retratos del enlace están desmarcados por defecto. Se guardan solo los elegidos, como JPEG reducidos con un máximo de 100 KB por marco. La captura que se envía desde iOS conserva lo que se veía en el altar. La portada de la galería es una captura del altar completo con los marcos ocultos. El visor recupera los retratos elegidos al abrir el detalle. No se publican los nombres ni los gustos cargados en los marcos.
- En la ofrenda recibida, **Guardar en este dispositivo** crea una copia en **Mi ofrenda**, con los elementos y retratos autorizados. Desactivar un enlace impide nuevas aperturas desde la beta. Las copias locales y las fotos ya enviadas permanecen en los dispositivos que las recibieron.
- El conteo de Me gusta agrega las reacciones de las cuentas invitadas. Solo se permite una reacción por cuenta y se conservan los likes de la primera versión al entrar.
- Los reportes son privados. Un administrador puede asignar el campo `rol: "moderador"` en `miembros/{UID}` de la persona encargada. Esa cuenta verá **Revisar reportes** al iniciar sesión. Los miembros pueden borrar sus propios comentarios. Un moderador puede descartar el reporte o retirar el contenido.
- Retirar una publicación deshabilita sus enlaces y la lectura de sus comentarios y reacciones por miembros. Firestore conserva las subcolecciones y marcas antiguas hasta una limpieza administrativa.

## Google Sign-In

La app usa el SDK de Google para solicitar credenciales y Firebase Authentication REST para recibir la sesión. El acceso a la galería se comprueba contra `miembros/{UID}` también con Google. Si falta la invitación, la app permite copiar el UID para que un administrador lo admita.

Google está habilitado en `hanal-pixan-beta`. Usa el plist actualizado, con `CLIENT_ID`, `REVERSED_CLIENT_ID` y `SOCIAL_LINK_ORIGIN`. El ajuste `SOCIAL_GOOGLE_URL_SCHEME` de Xcode coincide con `REVERSED_CLIENT_ID` para recibir el retorno de Google.

## Prueba local de reglas

Con Firebase CLI, Java y Python 3 instalados, ejecuta desde la raíz:

```sh
firebase emulators:exec --project demo-hanal-social --only auth,firestore 'python3 Tests/FirebaseSocialRegression.py'
```

La prueba se limita a los servicios del emulador en localhost y usa dos miembros y una cuenta externa. No usa cuentas de producción.
