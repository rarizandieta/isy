# Requerimientos — Mocks de Isy

## Introducción

**Isy** es una app móvil de comercio social donde las personas conviven bajo un mismo
usuario con **perfiles anidados**: nace un perfil **comprador** por defecto y puede crear
múltiples perfiles **vendedor** y de **servicios**. El contenido gira en torno a
publicaciones de tiendas (seguidas o promovidas por el admin), con reacciones, comentarios
y un chat básico de contacto.

Este documento cubre la **fase de mocks**: prototipos navegables en Flutter con datos
simulados (en memoria, sin backend). El objetivo es validar flujos, pantallas y el sistema
de temas por perfil antes de construir la app real. Las publicaciones, cuentas, mensajes y
reacciones viven en memoria y se reinician al cerrar la app.

### Alcance de esta fase
- ✅ Pantallas navegables con datos de ejemplo.
- ✅ Sistema de theming que cambia de color según el perfil activo.
- ✅ Flujos de UI completos (registro, login, perfiles, dashboard, publicación, chat).
- ❌ Backend, autenticación real, persistencia, notificaciones push, pagos.

### Glosario
- **Usuario**: la cuenta raíz (una persona).
- **Perfil**: identidad dentro del usuario (comprador, vendedor o servicios).
- **Publicación (post)**: contenido creado por un perfil vendedor/servicios.
- **Tienda**: un perfil vendedor o de servicios visto desde el lado del comprador.
- **Admin**: rol interno que puede promover tiendas en el dashboard.

---

## Requisito 1 — Registro tradicional

**Historia de usuario:** Como persona nueva, quiero registrarme con correo y contraseña,
para crear mi cuenta en Isy.

**Criterios de aceptación:**
1. CUANDO el usuario abra la app sin sesión iniciada, EL SISTEMA DEBERÁ mostrar una pantalla
   de bienvenida con las opciones "Crear cuenta" e "Iniciar sesión".
2. CUANDO el usuario seleccione "Crear cuenta", EL SISTEMA DEBERÁ mostrar un formulario con
   nombre, correo, contraseña y confirmación de contraseña.
3. CUANDO el usuario envíe el formulario con datos válidos, EL SISTEMA DEBERÁ simular la
   creación de la cuenta y continuar al onboarding del perfil comprador.
4. SI algún campo es inválido (correo mal formado, contraseñas que no coinciden, campos
   vacíos), ENTONCES EL SISTEMA DEBERÁ mostrar un mensaje de error en línea bajo el campo
   correspondiente.
5. MIENTRAS la contraseña esté oculta, EL SISTEMA DEBERÁ ofrecer un control para mostrar/ocultar
   su contenido.

---

## Requisito 2 — Registro e inicio con Single Sign-On (Apple / Google)

**Historia de usuario:** Como persona nueva, quiero registrarme o entrar con mi cuenta de
Apple o Google, para no tener que recordar otra contraseña.

**Criterios de aceptación:**
1. CUANDO el usuario esté en la pantalla de bienvenida o registro, EL SISTEMA DEBERÁ mostrar
   botones de "Continuar con Apple" y "Continuar con Google" con su marca estándar.
2. CUANDO el usuario seleccione un proveedor SSO, EL SISTEMA DEBERÁ simular el flujo de
   autenticación del proveedor y continuar a la app con una cuenta creada.
3. DONDE la plataforma sea iOS, EL SISTEMA DEBERÁ priorizar visualmente el botón de Apple
   según los lineamientos de Apple.
4. CUANDO el SSO devuelva un usuario ya existente, EL SISTEMA DEBERÁ iniciar sesión en lugar
   de crear una cuenta nueva.

---

## Requisito 3 — Inicio de sesión (Login)

**Historia de usuario:** Como usuario registrado, quiero iniciar sesión, para acceder a mis
perfiles y contenido.

**Criterios de aceptación:**
1. CUANDO el usuario seleccione "Iniciar sesión", EL SISTEMA DEBERÁ mostrar un formulario con
   correo y contraseña, además de los botones de SSO.
2. CUANDO el usuario envíe credenciales válidas (simuladas), EL SISTEMA DEBERÁ llevarlo al
   dashboard con su último perfil activo.
3. SI las credenciales son inválidas, ENTONCES EL SISTEMA DEBERÁ mostrar un mensaje de error
   sin revelar qué campo falló.
4. EL SISTEMA DEBERÁ ofrecer un enlace de "¿Olvidaste tu contraseña?" que lleve a una
   pantalla de recuperación (mock).

---

## Requisito 4 — Perfil comprador por defecto

**Historia de usuario:** Como usuario nuevo, quiero tener automáticamente un perfil de
comprador, para empezar a explorar y seguir tiendas sin configurar nada.

**Criterios de aceptación:**
1. CUANDO se cree una cuenta, EL SISTEMA DEBERÁ generar automáticamente un perfil comprador
   asociado al usuario.
2. EL SISTEMA DEBERÁ aplicar el **tema verde** cuando el perfil comprador esté activo.
3. EL SISTEMA DEBERÁ impedir que el usuario elimine su perfil comprador.
4. CUANDO el usuario entre por primera vez, EL SISTEMA DEBERÁ activar el perfil comprador por
   defecto.

---

## Requisito 5 — Perfiles vendedor (múltiples)

**Historia de usuario:** Como usuario, quiero crear uno o varios perfiles de vendedor, para
gestionar distintas tiendas desde la misma cuenta.

**Criterios de aceptación:**
1. CUANDO el usuario elija "Crear perfil de vendedor", EL SISTEMA DEBERÁ mostrar un formulario
   con nombre de tienda, descripción, categoría y avatar.
2. EL SISTEMA DEBERÁ permitir crear múltiples perfiles de vendedor sin límite en esta fase.
3. CUANDO un perfil vendedor esté activo, EL SISTEMA DEBERÁ aplicar el **tema morado**.
4. CUANDO un perfil vendedor esté activo, EL SISTEMA DEBERÁ habilitar la gestión de
   publicaciones (CRUD) de esa tienda.
5. EL SISTEMA DEBERÁ permitir eliminar un perfil vendedor con confirmación previa.

---

## Requisito 6 — Perfiles de servicios (múltiples)

**Historia de usuario:** Como usuario, quiero crear uno o varios perfiles de servicios, para
ofrecer servicios profesionales de forma independiente a mis tiendas.

**Criterios de aceptación:**
1. CUANDO el usuario elija "Crear perfil de servicios", EL SISTEMA DEBERÁ mostrar un formulario
   con nombre, descripción, categoría de servicio y avatar.
2. EL SISTEMA DEBERÁ permitir crear múltiples perfiles de servicios.
3. CUANDO un perfil de servicios esté activo, EL SISTEMA DEBERÁ aplicar el **tema azul**.
4. CUANDO un perfil de servicios esté activo, EL SISTEMA DEBERÁ habilitar la gestión de
   publicaciones (CRUD) de ese servicio.

---

## Requisito 7 — Perfiles anidados y cambio de perfil

**Historia de usuario:** Como usuario con varios perfiles, quiero cambiar entre ellos
fácilmente, para actuar como comprador, como una de mis tiendas o como un servicio.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar un selector de perfiles accesible desde la barra superior o el
   menú, listando todos los perfiles del usuario agrupados por tipo.
2. CUANDO el usuario seleccione un perfil, EL SISTEMA DEBERÁ activarlo, aplicar su tema de
   color y actualizar las acciones disponibles.
3. EL SISTEMA DEBERÁ indicar visualmente cuál es el perfil activo en todo momento.
4. EL SISTEMA DEBERÁ ofrecer, desde el selector, un acceso para "Crear nuevo perfil"
   (vendedor o servicios).
5. MIENTRAS haya un perfil activo, EL SISTEMA DEBERÁ mantener su tema en toda la navegación
   hasta que se cambie de perfil.

---

## Requisito 8 — Theming por perfil

**Historia de usuario:** Como usuario, quiero que cada perfil tenga su propio color
distintivo, para saber de un vistazo bajo qué identidad estoy actuando.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ aplicar **verde** al perfil comprador, **morado** al vendedor y **azul**
   a servicios, usando esquemas de color Material 3.
2. CUANDO el usuario cambie de perfil, EL SISTEMA DEBERÁ animar la transición de color de la
   UI (barra, botones, acentos).
3. EL SISTEMA DEBERÁ soportar modo claro y oscuro para cada tema.
4. EL SISTEMA DEBERÁ mantener contraste y legibilidad (accesibilidad) en todos los temas.

---

## Requisito 9 — Dashboard de publicaciones

**Historia de usuario:** Como comprador, quiero ver un feed con las publicaciones de las
tiendas que sigo y las que destaca el admin, para descubrir productos y servicios.

**Criterios de aceptación:**
1. CUANDO el usuario entre al dashboard, EL SISTEMA DEBERÁ mostrar un feed con publicaciones
   de las tiendas seguidas y las promovidas por el admin.
2. EL SISTEMA DEBERÁ distinguir visualmente las publicaciones "Promovidas" por el admin.
3. CADA publicación DEBERÁ mostrar: tienda (avatar y nombre), contenido (texto/imagen),
   contador de reacciones y de comentarios.
4. CUANDO el usuario toque una publicación, EL SISTEMA DEBERÁ abrir su detalle con reacciones
   y comentarios.
5. EL SISTEMA DEBERÁ permitir refrescar el feed (pull-to-refresh) mostrando datos de ejemplo.
6. SI el usuario no sigue ninguna tienda, ENTONCES EL SISTEMA DEBERÁ mostrar un estado vacío
   con sugerencias de tiendas a seguir.

---

## Requisito 10 — CRUD de publicaciones

**Historia de usuario:** Como vendedor o servicio, quiero crear, editar y eliminar mis
publicaciones, para mantener mi tienda actualizada.

**Criterios de aceptación:**
1. MIENTRAS un perfil vendedor o de servicios esté activo, EL SISTEMA DEBERÁ mostrar la acción
   "Crear publicación".
2. CUANDO el usuario cree una publicación, EL SISTEMA DEBERÁ pedir título, descripción,
   imagen (placeholder) y precio opcional, y agregarla al feed de esa tienda.
3. CUANDO el autor abra una publicación propia, EL SISTEMA DEBERÁ ofrecer "Editar" y
   "Eliminar".
4. CUANDO el autor elimine una publicación, EL SISTEMA DEBERÁ pedir confirmación antes de
   quitarla del feed.
5. EL SISTEMA DEBERÁ impedir que un perfil comprador cree, edite o elimine publicaciones.

---

## Requisito 11 — Reacciones

**Historia de usuario:** Como usuario, quiero reaccionar a las publicaciones, para expresar
interés rápidamente.

**Criterios de aceptación:**
1. CUANDO el usuario toque el control de reacción, EL SISTEMA DEBERÁ alternar su reacción y
   actualizar el contador al instante.
2. EL SISTEMA DEBERÁ ofrecer un conjunto de reacciones (p. ej. me gusta, me encanta, quiero).
3. EL SISTEMA DEBERÁ mostrar el estado de "ya reaccioné" de forma visual.

---

## Requisito 12 — Comentarios

**Historia de usuario:** Como usuario, quiero comentar en las publicaciones, para preguntar o
dar opinión.

**Criterios de aceptación:**
1. CUANDO el usuario abra el detalle de una publicación, EL SISTEMA DEBERÁ mostrar la lista de
   comentarios con autor, avatar, texto y tiempo relativo.
2. CUANDO el usuario escriba y envíe un comentario, EL SISTEMA DEBERÁ agregarlo al inicio de
   la lista y actualizar el contador.
3. EL SISTEMA DEBERÁ mostrar un estado vacío cuando no haya comentarios.
4. EL SISTEMA DEBERÁ identificar los comentarios del perfil activo del usuario.

---

## Requisito 13 — Chat básico (Contacto)

**Historia de usuario:** Como comprador, quiero contactar a una tienda por chat, para
preguntar por un producto o servicio.

**Criterios de aceptación:**
1. CUANDO el usuario toque "Contactar" en una tienda o publicación, EL SISTEMA DEBERÁ abrir
   una conversación de chat con esa tienda.
2. EL SISTEMA DEBERÁ mostrar una lista de conversaciones con último mensaje y hora.
3. CUANDO el usuario envíe un mensaje, EL SISTEMA DEBERÁ agregarlo a la conversación alineado
   a la derecha y simular una respuesta automática de la tienda.
4. EL SISTEMA DEBERÁ aplicar el tema del perfil activo a la pantalla de chat.
5. EL SISTEMA DEBERÁ mostrar el estado de los mensajes (enviado) y el tiempo relativo.

---

## Requisito 14 — Seguir tiendas

**Historia de usuario:** Como comprador, quiero seguir o dejar de seguir tiendas, para
controlar qué aparece en mi feed.

**Criterios de aceptación:**
1. CUANDO el usuario abra el perfil de una tienda, EL SISTEMA DEBERÁ mostrar un botón
   "Seguir"/"Siguiendo".
2. CUANDO el usuario siga una tienda, EL SISTEMA DEBERÁ incluir sus publicaciones en el feed.
3. CUANDO el usuario deje de seguir, EL SISTEMA DEBERÁ retirar sus publicaciones del feed
   (salvo las promovidas por el admin).
4. EL SISTEMA DEBERÁ mostrar contadores de seguidores y publicaciones en el perfil de la
   tienda.

---

## Requisito 15 — Verificación de cuenta por código OTP

**Historia de usuario:** Como persona que se registra con correo, quiero confirmar mi correo
con un código, para asegurar que la cuenta es mía antes de entrar.

> Relacionado con R1 (Registro tradicional). El SSO (R2) no requiere este paso.

**Criterios de aceptación:**
1. CUANDO el usuario envíe el formulario de registro con datos válidos, EL SISTEMA DEBERÁ
   (al implementarse) enviar un código OTP de 6 dígitos al correo indicado y mostrar la
   pantalla de verificación en lugar de entrar directamente a la app.
2. EL SISTEMA DEBERÁ mostrar a qué correo se envió el código y un campo de 6 casillas para
   ingresarlo.
3. EL SISTEMA DEBERÁ mostrar un contador con la vigencia del código de **15 minutos**
   (formato mm:ss) que descuenta en tiempo real.
4. MIENTRAS el código no haya expirado y no esté completo (6 dígitos), EL SISTEMA DEBERÁ
   mantener deshabilitada la acción "Verificar".
5. CUANDO el usuario ingrese un código válido antes de expirar, EL SISTEMA DEBERÁ crear la
   cuenta (con su perfil comprador) y continuar al onboarding.
6. CUANDO el contador llegue a 00:00, EL SISTEMA DEBERÁ marcar el código como expirado y
   mostrar la opción "Solicitar código de nuevo".
7. CUANDO el usuario solicite un nuevo código, EL SISTEMA DEBERÁ reiniciar el contador a
   15:00, limpiar el campo y (al implementarse) reenviar el código.
8. EL SISTEMA DEBERÁ permitir volver atrás para corregir el correo.

> **Nota de la fase mock:** no hay envío real de correo; se acepta cualquier código de 6
> dígitos para avanzar.


---

# Feature — Perfil de Servicios (Página de Servicios)

> Amplía los Requisitos 6 y 10 para el perfil **Servicios** (tema azul). Define una
> estructura **genérica y configurable** capaz de albergar cualquier tipo de servicio
> (belleza, plomería, fotocopias e impresiones, jardinería, carwash, clases, etc.) sin
> tener que prever cada giro de antemano.

## Principio rector

En lugar de crear una pantalla por cada tipo de servicio, el perfil de servicios se
compone de **cuatro piezas configurables** que combinadas cubren casi cualquier caso:

1. **Página de servicios** (identidad, cobertura, horario, pagos).
2. **Servicios ofrecidos** (catálogo, cada uno con su modelo de precio).
3. **Formulario de solicitud personalizable** por servicio (el proveedor decide qué
   le pregunta al cliente, incluido **adjuntar archivos**).
4. **Flujo de atención** por servicio: **con cita**, **con cotización** o **pedido directo**.

Las **plantillas** aceleran el arranque (Belleza, Plomería, Impresiones…) pero todo lo que
traen es editable, y existe siempre una plantilla **"En blanco"** para giros no previstos.

### Glosario adicional
- **Página de servicios**: vitrina pública de un perfil de servicios (análoga a la Mini Tienda).
- **Servicio ofrecido**: cada ítem del catálogo (ej. "Corte de cabello", "Impresión de documentos").
- **Campo de solicitud**: pregunta del formulario que llena el cliente (texto, opciones, fecha, archivo…).
- **Solicitud**: lo que envía el cliente para contratar un servicio; recorre un ciclo de estados.
- **Flujo de atención**: forma de contratar un servicio — con cita, con cotización o pedido directo.

---

## Requisito 16 — Página de servicios

**Historia de usuario:** Como proveedor de servicios, quiero tener una página propia y
personalizable, para presentar lo que ofrezco y cómo trabajo.

**Criterios de aceptación:**
1. CUANDO el perfil de servicios activo no tenga página, EL SISTEMA DEBERÁ ofrecer "Crear mi
   página de servicios" desde **Cuenta**.
2. EL SISTEMA DEBERÁ permitir configurar: nombre, eslogan, descripción, **categoría**
   (presets + "Otro" libre), foto de portada y de perfil (placeholders), **color de acento**,
   horario, zona de cobertura y **métodos de pago**.
3. EL SISTEMA DEBERÁ permitir indicar las **modalidades** de atención: *en mi local*, *a
   domicilio* y/o *en línea* (selección múltiple).
4. EL SISTEMA DEBERÁ permitir marcar la página como **Disponible / No disponible**.
5. CUANDO un visitante abra la página, EL SISTEMA DEBERÁ mostrar identidad, modalidades,
   cobertura, pagos y la lista de servicios **publicados**, con botón **Contactar**.
6. CUANDO el dueño abra su página, EL SISTEMA DEBERÁ mostrar además los servicios en
   **borrador**, acceso a "Personalizar", "Solicitudes" y un botón para agregar servicios.
7. EL SISTEMA DEBERÁ permitir que un mismo usuario tenga **varias páginas**: una por perfil
   de servicios (un usuario puede tener N perfiles de servicios, con nombres únicos). Un perfil
   tiene a lo sumo una página.

---

## Requisito 17 — Plantillas de servicio

**Historia de usuario:** Como proveedor, quiero empezar desde una plantilla de mi giro, para
no armar todo desde cero, y poder cambiarlo después.

**Criterios de aceptación:**
1. CUANDO el usuario cree su página, EL SISTEMA DEBERÁ mostrar plantillas: **Belleza y
   cuidado personal**, **Plomería y reparaciones**, **Copias e impresiones**, **Jardinería**,
   **Lavado de autos** y **En blanco**.
2. CUANDO el usuario elija una plantilla, EL SISTEMA DEBERÁ precargar categoría, modalidades,
   color sugerido y **servicios de ejemplo en estado borrador**, cada uno con su flujo,
   modelo de precio y formulario.
3. EL SISTEMA DEBERÁ permitir editar, eliminar o agregar todo lo que trae la plantilla.
4. EL SISTEMA DEBERÁ ofrecer la plantilla **"En blanco"** para giros no contemplados; con
   ella el proveedor define libremente su categoría ("Otro") y sus servicios.

---

## Requisito 18 — Servicios ofrecidos (catálogo)

**Historia de usuario:** Como proveedor, quiero publicar cada servicio con su forma de
cobro, para que el cliente sepa qué incluye y cuánto cuesta.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ permitir crear, editar y eliminar servicios (con confirmación al eliminar).
2. CADA servicio DEBERÁ tener: nombre, descripción, **flujo de atención**, **modelo de
   precio**, unidad, duración estimada (opcional), destacado y **estado de publicación**
   (Publicado / Borrador).
3. EL SISTEMA DEBERÁ soportar los modelos de precio: **Fijo**, **Desde**, **Por unidad**
   (hora, página, m², visita…), **A cotizar** y **Gratis**.
4. EL SISTEMA DEBERÁ permitir elegir la unidad entre un listado común o escribir una propia.
5. CUANDO un servicio pase a **Publicado** por primera vez, EL SISTEMA DEBERÁ anunciarlo
   automáticamente en el **Feed** (igual que los productos de la Mini Tienda).
6. EL SISTEMA DEBERÁ ocultar los borradores a los visitantes.

---

## Requisito 19 — Formulario de solicitud personalizable

**Historia de usuario:** Como proveedor, quiero decidir qué información necesito del
cliente para cada servicio, para recibir solicitudes completas (por ejemplo, los archivos
a imprimir).

**Criterios de aceptación:**
1. CADA servicio DEBERÁ tener un **constructor de formulario** donde el proveedor agregue,
   edite, elimine y **reordene** campos.
2. EL SISTEMA DEBERÁ ofrecer los tipos de campo: **texto corto**, **texto largo**,
   **número**, **opción única**, **opción múltiple**, **sí / no**, **fecha**, **hora**,
   **dirección**, **archivos adjuntos** y **fotos**.
3. CADA campo DEBERÁ permitir: etiqueta, texto de ayuda y **obligatorio** sí/no.
4. EN los campos de opciones, EL SISTEMA DEBERÁ permitir definir las opciones y un **costo
   extra** opcional por opción (ej. "Color +$0.10 por página").
5. EN los campos numéricos, EL SISTEMA DEBERÁ permitir marcarlo como **cantidad** para
   calcular el estimado (ej. número de copias). Solo un campo por servicio puede ser cantidad.
6. EL SISTEMA DEBERÁ ofrecer una **vista previa** del formulario tal como lo verá el cliente.
7. EL SISTEMA DEBERÁ incluir siempre, sin configurarlo, un campo de **notas** opcional.

---

## Requisito 20 — Solicitar un servicio (cliente)

**Historia de usuario:** Como cliente, quiero pedir un servicio llenando un formulario
claro, para que el proveedor tenga todo lo necesario.

**Criterios de aceptación:**
1. CUANDO el cliente toque un servicio publicado, EL SISTEMA DEBERÁ mostrar su detalle
   (descripción, precio, duración, flujo) y el botón de acción acorde al flujo:
   **Agendar cita**, **Pedir cotización** o **Hacer pedido**.
2. CUANDO el cliente abra el formulario, EL SISTEMA DEBERÁ renderizar los campos definidos
   por el proveedor según su tipo.
3. EN servicios **con cita**, EL SISTEMA DEBERÁ pedir fecha y hora preferidas.
4. DONDE el servicio admita varias modalidades, EL SISTEMA DEBERÁ pedir cuál prefiere el cliente.
5. EN campos de **archivos** y **fotos**, EL SISTEMA DEBERÁ permitir adjuntar y quitar
   archivos (simulado en el mock) mostrando nombre y tamaño.
6. MIENTRAS el servicio tenga precio calculable, EL SISTEMA DEBERÁ mostrar un **estimado**
   que se actualiza al cambiar la cantidad y las opciones con costo extra.
7. SI faltan campos obligatorios, ENTONCES EL SISTEMA DEBERÁ marcarlos en línea y no enviar.
8. CUANDO el cliente envíe la solicitud, EL SISTEMA DEBERÁ crearla en estado **Nueva** y
   abrir su seguimiento.
9. EL SISTEMA DEBERÁ impedir que el dueño solicite sus propios servicios.

---

## Requisito 21 — Gestión de solicitudes (proveedor)

**Historia de usuario:** Como proveedor, quiero recibir y atender solicitudes ordenadas
por estado, para organizar mi trabajo.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar una bandeja de **Solicitudes recibidas** con filtros
   **Nuevas / En curso / Cerradas** y un contador de nuevas en el acceso de **Cuenta**.
2. CADA solicitud DEBERÁ mostrar servicio, cliente, respuestas del formulario, archivos
   adjuntos, fecha/hora preferida, estimado y línea de tiempo de estados.
3. EL SISTEMA DEBERÁ modelar el ciclo de estados:
   `Nueva → (Cotizada) → Aceptada → En proceso → Lista → Completada`, con salidas
   **Rechazada** (proveedor) y **Cancelada** (cliente).
4. EN el flujo **con cotización**, EL SISTEMA DEBERÁ permitir al proveedor **enviar un
   precio** que pasa la solicitud a *Cotizada*.
5. EN los flujos **con cita** y **pedido directo**, EL SISTEMA DEBERÁ permitir **Aceptar**
   directamente la solicitud.
6. EL SISTEMA DEBERÁ mostrar al proveedor únicamente las acciones válidas para el estado actual.
7. EL SISTEMA DEBERÁ permitir **Rechazar** una solicitud nueva con un motivo opcional.

---

## Requisito 22 — Seguimiento del cliente

**Historia de usuario:** Como cliente, quiero ver el estado de mis solicitudes y responder
cotizaciones, para saber en qué va mi servicio.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ ofrecer **Mis solicitudes** en **Cuenta** con filtros por estado.
2. CUANDO una solicitud esté *Cotizada*, EL SISTEMA DEBERÁ permitir **Aceptar cotización**
   o **Cancelar**.
3. MIENTRAS la solicitud no esté cerrada, EL SISTEMA DEBERÁ permitir **Cancelar** (con confirmación).
4. EL SISTEMA DEBERÁ permitir **Contactar** al proveedor por chat desde el detalle.
5. DONDE se esté en el mock, EL SISTEMA DEBERÁ ofrecer "Simular respuesta del proveedor"
   para recorrer el ciclo completo sin cambiar de perfil.

---

## Requisito 23 — Descubrimiento y navegación

**Criterios de aceptación:**
1. CUANDO un visitante abra el perfil de un servicio que tenga página, EL SISTEMA DEBERÁ
   mostrar el botón **"Ver servicios"**.
2. CUANDO el perfil activo sea de servicios, **Cuenta** DEBERÁ mostrar "Mi página de
   servicios" y "Solicitudes recibidas".
3. EL SISTEMA DEBERÁ mostrar "Mis solicitudes" en **Cuenta** para cualquier perfil.
4. EL SISTEMA DEBERÁ aplicar el **tema azul** del perfil de servicios en el chrome de la app,
   y el **color de acento** de la página únicamente en su vitrina (portada, precios, botones).

## Requisito 24 — Home de Comprador (Descubrimiento y Ubicación)

**Historia de usuario:** Como comprador, quiero ver tiendas y productos cercanos según mi ubicación actual, para descubrir opciones de compra convenientes.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar en la cabecera la ubicación activa seleccionada con selector rápido a "Mis Direcciones".
2. EL SISTEMA DEBERÁ mostrar acceso directo a Notificaciones (con indicador de no leídos) y al Carrito de compras (con badge de cantidad de productos).
3. EL SISTEMA DEBERÁ contar con una barra de búsqueda rápida que permita buscar por nombre de producto, descripción, nombre de tienda, etiquetas y categorías.
4. EL SISTEMA DEBERÁ proveer filtros rápidos horizontales ("Cercanos", "Nuevos", "Destacados", "A domicilio", "Para recoger", "Envíos", "Abierto ahora").
5. EL SISTEMA DEBERÁ listar tiendas cercanas en carrusel horizontal con foto, nombre, giro, distancia estimada, métodos de entrega y estado abierto/cerrado.
6. EL SISTEMA DEBERÁ listar productos destacados con foto, precio en GTQ, precio de oferta, tienda emisora, botón de favoritos y botón de acción rápida "Agregar al carrito".
7. CUANDO el usuario agregue un producto al carrito desde el Home, EL SISTEMA DEBERÁ mostrar una confirmación (SnackBar) con acción para ir al carrito y actualizar el contador global.

---

## Requisito 25 — Exploración avanzada y filtros

**Historia de usuario:** Como comprador, quiero buscar y filtrar productos y tiendas con múltiples criterios, para encontrar exactamente lo que necesito.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ permitir filtrar por distancia máxima, categoría de tienda, modalidad de entrega (recoger, domicilio, envío), rango de precio y horarios (abierto ahora).
2. EL SISTEMA DEBERÁ organizar los resultados en dos pestañas: **Productos** y **Tiendas**.
3. La pestaña de productos deberá mostrar precio, tienda, distancia y botón para agregar o ver detalle.
4. La pestaña de tiendas deberá mostrar logo, categoría, distancia y opciones de entrega soportadas.

---

## Requisito 26 — Detalle de Producto

**Historia de usuario:** Como comprador, quiero ver la información detallada de un producto y elegir la cantidad deseada, para decidir si comprarlo.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar galería de imágenes grande, nombre, información de la tienda, descripción completa, etiquetas y estado de disponibilidad (Disponible, Agotado, Por encargo).
2. EL SISTEMA DEBERÁ mostrar precio unitario y precio de oferta tachado en caso de existir descuento.
3. EL SISTEMA DEBERÁ ofrecer controles de cantidad `[-] [cantidad] [+]`.
4. EL SISTEMA DEBERÁ proveer dos acciones principales: "Agregar al carrito" y "Comprar ahora" (que añade y navega directo al Checkout).

---

## Requisito 27 — Carritos independientes por tienda

**Historia de usuario:** Como comprador, quiero mantener carritos separados por cada tienda donde seleccione productos, para gestionar mis compras de forma ordenada.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ crear y mantener un carrito independiente por cada tienda (`store_id`).
2. La pantalla de Carritos deberá listar todas las tiendas con carritos activos, indicando cantidad de productos, subtotal en GTQ y fecha de actualización.
3. En el detalle del carrito de una tienda, EL SISTEMA DEBERÁ permitir modificar cantidades, eliminar artículos individuales o vaciar el carrito completo.
4. EL SISTEMA DEBERÁ calcular el subtotal, el costo estimado de entrega y el total estimado.

---

## Requisito 28 — Gestión de Direcciones y Geolocalización

**Historia de usuario:** Como comprador, quiero guardar mis direcciones de entrega con referencias y ubicación en mapa, para agilizar mis pedidos.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ listar las direcciones guardadas identificando tipo (Casa, Trabajo, Otro), dirección completa, contacto y etiqueta de predeterminada.
2. EL SISTEMA DEBERÁ permitir agregar nuevas direcciones solicitando: etiqueta, tipo, nombre de contacto, teléfono, país, departamento, municipio/ciudad, zona, dirección línea 1, línea 2, referencia y coordenadas (latitud/longitud).
3. EL SISTEMA DEBERÁ incluir vista previa interactiva/placeholder de mapa y botón "Usar mi ubicación actual".
4. EL SISTEMA DEBERÁ permitir marcar una dirección como predeterminada y seleccionarla como dirección activa de navegación.

---

## Requisito 29 — Checkout y Confirmación de Compra

**Historia de usuario:** Como comprador, quiero completar el proceso de compra seleccionando tipo de entrega y método de pago en un solo flujo claro, para confirmar mi orden.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar la dirección de entrega activa con opción "Cambiar dirección".
2. EL SISTEMA DEBERÁ permitir seleccionar el tipo de entrega: Recoger en tienda (`pickup`), Entrega local (`delivery`) o Envío nacional (`shipping`), actualizando el costo de entrega en el total.
3. EL SISTEMA DEBERÁ permitir seleccionar el método de pago: Efectivo (`cash`), Transferencia bancaria (`transfer`) o Tarjeta (`card`).
4. En caso de transferencia bancaria, EL SISTEMA DEBERÁ proveer opción para adjuntar comprobante de pago o registrar número de referencia.
5. EL SISTEMA DEBERÁ permitir agregar notas o instrucciones especiales para el pedido.
6. AL confirmar la compra, EL SISTEMA DEBERÁ generar una orden con número único (`ORD-...`), vaciar el carrito correspondiente y navegar a la pantalla de éxito con opciones "Rastrear pedido" y "Seguir comprando".

---

## Requisito 30 — Historial de Pedidos y Línea de Tiempo de Rastrear (Tracking)

**Historia de usuario:** Como comprador, quiero dar seguimiento en tiempo real al estado de mis órdenes, para saber cuándo llegará mi producto.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ mostrar el historial de pedidos agrupado en pestañas: "Activos", "Completados" y "Cancelados".
2. En el detalle del pedido, EL SISTEMA DEBERÁ mostrar resumen de productos adquiridos con sus snapshots de precios, montos desglosados y método de entrega/pago.
3. EL SISTEMA DEBERÁ presentar una línea de tiempo visual con los estados del ciclo de vida (`pending_payment`, `payment_submitted`, `payment_verified`, `confirmed`, `preparing`, `ready_for_pickup`, `out_for_delivery`, `shipped`, `delivered`).
4. Para la fase de prototipo, EL SISTEMA DEBERÁ ofrecer un control de simulación para avanzar el estado del pedido y verificar la reactividad visual.

---

## Requisito 31 — Notificaciones de Compras

**Historia de usuario:** Como comprador, quiero recibir notificaciones sobre cambios en el estado de mis pedidos, para mantenerme informado.

**Criterios de aceptación:**
1. EL SISTEMA DEBERÁ listar eventos de compra (pedido confirmado, pago verificado, en preparación, en camino, entregado).
2. Cada notificación deberá mostrar hora/fecha relativa, icono temático y estado de lectura.
3. Al tocar una notificación, EL SISTEMA DEBERÁ dirigir al usuario al detalle y seguimiento de la orden correspondiente.
