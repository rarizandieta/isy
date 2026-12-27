# Plan de implementación — Mocks de Isy

Tareas incrementales para construir los mocks navegables en Flutter. Cada tarea referencia los
requisitos que cubre. El objetivo es un prototipo que levante en Chrome (web) con datos simulados.

> ✅ **Estado: mocks implementados.** El proyecto Flutter está en `isy_mocks/`.
> `flutter analyze` pasa sin issues y `flutter build web` compila correctamente.
>
> **Cómo correrlo:**
> ```bash
> cd isy_mocks
> flutter run -d chrome        # o: flutter run -d web-server --web-port 8080
> ```
> Nota de implementación: la gestión de perfiles se consolidó dentro de
> `SessionController` (en lugar de un `ProfileController` aparte) para tener una sola
> fuente de verdad del usuario, sus perfiles y el perfil activo.

- [ ] 1. Scaffolding del proyecto y base
  - [ ] 1.1 Crear proyecto Flutter `isy_mocks` y limpiar el contador de ejemplo
  - [ ] 1.2 Agregar dependencia `provider` en `pubspec.yaml` y correr `flutter pub get`
  - [ ] 1.3 Crear la estructura de carpetas (`core/`, `models/`, `data/`, `screens/`, `widgets/`)
  - _Requisitos: base para todos_

- [ ] 2. Sistema de theming y paletas por perfil
  - [ ] 2.1 Implementar `profile_palettes.dart` con los seeds (verde/morado/azul) y mapa `kProfileSeeds`
  - [ ] 2.2 Implementar `app_theme.dart` con `buildTheme(ProfileType, Brightness)` usando `ColorScheme.fromSeed`
  - [ ] 2.3 Implementar `theme_extensions.dart` con colores transversales (promovido, éxito, peligro, "me encanta")
  - _Requisitos: R8_

- [ ] 3. Modelos de datos
  - [ ] 3.1 Crear enums `ProfileType` y `ReactionType`
  - [ ] 3.2 Crear modelos `AppUser`, `Profile`, `Post`, `Comment`, `Conversation`, `Message` (inmutables con `copyWith`)
  - _Requisitos: R4, R5, R6, R9, R11, R12, R13_

- [ ] 4. Datos de ejemplo y controladores de estado
  - [ ] 4.1 Crear `mock_data.dart` con usuario Juan (comprador + 2 vendedores + 1 servicio), tiendas, ~10 posts, 3 chats
  - [ ] 4.2 Implementar `SessionController` (auth simulada, perfil activo, `ThemeMode`)
  - [ ] 4.3 Implementar `ProfileController` (crear/cambiar/eliminar perfiles; comprador no eliminable)
  - [ ] 4.4 Implementar `FeedController` (feed, CRUD de posts, reacciones, comentarios, seguir tiendas)
  - [ ] 4.5 Implementar `ChatController` (conversaciones, enviar mensaje, respuesta automática)
  - _Requisitos: R4, R5, R6, R7, R9, R10, R11, R12, R13, R14_

- [ ] 5. Widgets reutilizables
  - [ ] 5.1 `isy_logo.dart`, `profile_avatar.dart`, `profile_badge.dart`, `empty_state.dart`
  - [ ] 5.2 `sso_buttons.dart` (Apple / Google con estilo de marca)
  - [ ] 5.3 `post_card.dart`, `reaction_bar.dart`, `comment_tile.dart`, `promoted_badge.dart`
  - _Requisitos: R2, R8, R9, R11, R12_

- [ ] 6. Wiring de la app (providers + rutas)
  - [ ] 6.1 `routes.dart` con nombres de ruta y `onGenerateRoute`
  - [ ] 6.2 `app.dart`: `MultiProvider` + `MaterialApp` con tema dinámico según perfil activo
  - [ ] 6.3 `main.dart`: entry point; decide ruta inicial según sesión (welcome vs home)
  - _Requisitos: R7, R8_

- [ ] 7. Flujo de autenticación
  - [ ] 7.1 `welcome_screen.dart` (crear cuenta / iniciar sesión / SSO)
  - [ ] 7.2 `register_screen.dart` con validación en línea y SSO
  - [ ] 7.3 `login_screen.dart` + `forgot_password_screen.dart`
  - [ ] 7.4 Conectar éxito de registro → onboarding; login → home
  - _Requisitos: R1, R2, R3_

- [ ] 8. Onboarding del comprador
  - [ ] 8.1 `buyer_onboarding_screen.dart` (explica perfil comprador, tema verde) → home
  - _Requisitos: R4_

- [ ] 9. Shell principal con navegación
  - [ ] 9.1 `home_shell.dart` con `NavigationBar` (Inicio, Explorar, Mensajes, Cuenta)
  - [ ] 9.2 AppBar con avatar que abre el Profile Switcher; FAB "Crear publicación" condicional al perfil
  - _Requisitos: R7, R8, R10_

- [ ] 10. Dashboard / Feed
  - [ ] 10.1 `dashboard_screen.dart`: lista de `PostCard`, badge "Promovido", pull-to-refresh
  - [ ] 10.2 Estado vacío con sugerencias cuando no sigue tiendas
  - _Requisitos: R9_

- [ ] 11. Detalle de publicación (reacciones + comentarios)
  - [ ] 11.1 `post_detail_screen.dart`: contenido, `ReactionBar`, lista de comentarios, input
  - [ ] 11.2 Menú ⋮ con Editar/Eliminar (solo autor) + confirmación de borrado
  - _Requisitos: R10, R11, R12_

- [ ] 12. Editor de publicación (CRUD)
  - [ ] 12.1 `post_editor_screen.dart` para crear y editar (precarga en edición)
  - [ ] 12.2 Bloquear creación/edición para perfil comprador
  - _Requisitos: R10_

- [ ] 13. Perfiles anidados
  - [ ] 13.1 `profile_switcher_sheet.dart` (agrupado por tipo, marca el activo, re-tema animado)
  - [ ] 13.2 `create_profile_screen.dart` (vendedor/servicios, segmented control)
  - [ ] 13.3 `account_screen.dart` (lista de perfiles, ajustes, cerrar sesión)
  - _Requisitos: R5, R6, R7_

- [ ] 14. Perfil de tienda y seguir
  - [ ] 14.1 `store_profile_screen.dart` (header, seguidores, grid de posts, Seguir/Contactar)
  - [ ] 14.2 Conectar seguir/dejar de seguir con el feed
  - _Requisitos: R9, R13, R14_

- [ ] 15. Chat básico
  - [ ] 15.1 `conversations_screen.dart` (lista con último mensaje, no leídos)
  - [ ] 15.2 `chat_screen.dart` (burbujas, envío con color del perfil, respuesta automática)
  - _Requisitos: R13_

- [ ] 16. Verificación y pulido
  - [ ] 16.1 Correr `flutter analyze` y resolver warnings
  - [ ] 16.2 Verificar navegación completa y cambio de tema entre perfiles
  - [ ] 16.3 Correr en Chrome (`flutter run -d chrome`) y validar los flujos principales
  - _Requisitos: todos_
```



---

## Feature — Perfil de Servicios (Página de Servicios)

> Diseño en `design.md` §12 · Requisitos R16–R23 · BD en `database.md` Módulo 3.

- [x] 17. Modelos y datos de Servicios
  - [x] 17.1 `models/service_page.dart`: enums (flujo, modalidad, precio, tipo de campo, estado) y modelos (`ServicePage`, `ServiceOffering`, `RequestField`, `ServiceRequest`, `RequestAnswer`, `StatusEvent`)
  - [x] 17.2 `data/service_templates.dart`: plantillas Belleza, Plomería, Impresiones, Jardinería, Carwash y En blanco
  - [x] 17.3 `data/service_controller.dart`: páginas, servicios, solicitudes, transiciones de estado y seeds
  - [x] 17.4 Registrar `ServiceController` en `app.dart`; agregar perfiles de demo (`p_copias`, `ext_glam`, `ext_carwash`)
  - _Requisitos: R16–R22_

- [x] 18. Página de servicios
  - [x] 18.1 `service_page_screen.dart` (visitante y dueño, detalle de servicio en bottom sheet)
  - [x] 18.2 `service_page_editor_screen.dart` (selector de plantillas, identidad, modalidades, cobertura, pagos)
  - _Requisitos: R16, R17_

- [x] 19. Servicios y constructor de formulario
  - [x] 19.1 `service_offering_editor_screen.dart` (flujo, precio, unidad, publicación)
  - [x] 19.2 Constructor de campos: agregar / editar / eliminar / reordenar, opciones con extra, cantidad
  - [x] 19.3 Vista previa del formulario
  - [x] 19.4 Publicar servicio → anuncio automático en el Feed
  - _Requisitos: R18, R19_

- [x] 20. Solicitud del cliente
  - [x] 20.1 `service_request_screen.dart`: render dinámico de los 11 tipos de campo
  - [x] 20.2 Adjuntar / quitar archivos y fotos (simulado), fecha y hora para citas, modalidad
  - [x] 20.3 Estimado en vivo y validación de obligatorios
  - _Requisitos: R20_

- [x] 21. Gestión y seguimiento de solicitudes
  - [x] 21.1 `service_requests_screen.dart` (bandeja proveedor / mis solicitudes, filtros)
  - [x] 21.2 `service_request_detail_screen.dart` (respuestas, archivos, línea de tiempo)
  - [x] 21.3 Acciones por rol y estado (cotizar, aceptar, rechazar, iniciar, lista, completar, cancelar)
  - [x] 21.4 "Simular respuesta del proveedor" (solo mock) y contacto por chat
  - _Requisitos: R21, R22_

- [x] 22. Navegación
  - [x] 22.1 Cuenta: "Mi página de servicios", "Solicitudes recibidas" y "Mis solicitudes"
  - [x] 22.2 Perfil de tienda: botón "Ver servicios"
  - _Requisitos: R23_

- [x] 23. Verificación
  - [x] 23.1 `flutter analyze` sin issues
  - [x] 23.2 `flutter build web` compila
  - _Requisitos: todos_


---

## Backend — microservicio `servicios` (R16–R23)

> Código en `backend/servicios` (ver su README). Verificado de extremo a extremo a través del gateway
> con JWT reales (135 comprobaciones: autorización, plantillas, formulario, adjuntos, ciclo de vida,
> concurrencia y borrado). La app Flutter (`mobile/`) ya los consume (ver 29.1).

- [x] 24. Servicio y base de datos
  - [x] 24.1 Proyecto NestJS + Drizzle ORM (`backend/servicios`, puerto 3003, Dockerfile)
  - [x] 24.2 Esquema de 7 tablas, enums, checks e índices; migración inicial generada (`drizzle/`)
  - [x] 24.3 Arranque que **crea la base si falta y aplica las migraciones pendientes**
  - [x] 24.4 Registrado en compose, `init.sql`, `.env.example`; puerto **no** publicado al host
- [x] 25. Autorización con el gateway
  - [x] 25.1 Rutas en el gateway: `/service-pages`, `/service-templates`, `/service-requests` (protegidas) y `/service-feed` (pública)
  - [x] 25.2 `GatewayAuthGuard` global: exige `x-user-id` / `x-profile-id` / `x-profile-type`; `@Public()`, `@RequireProfileType()`
  - [x] 25.3 `client_max_body_size 30m` en nginx para los adjuntos
- [x] 26. Catálogo (R16–R19)
  - [x] 26.1 Páginas: crear (con plantilla), listar, ver, editar, borrado lógico
  - [x] 26.2 Servicios con precio validado, publicación y borrado lógico
  - [x] 26.3 Formulario configurable: 11 tipos de campo, opciones con extra, un campo cantidad, reconciliación por id
  - [x] 26.4 Plantillas de arranque (6) en el servidor
- [x] 27. Solicitudes (R20–R22)
  - [x] 27.1 Envío JSON o multipart; validación contra el formulario; estimado calculado en el servidor
  - [x] 27.2 Adjuntos como `bytea` con validación de extensión, firma real y límites; descarga privada
  - [x] 27.3 Máquina de estados con control de concurrencia y `allowedActions` por rol
  - [x] 27.4 Bandejas del cliente y del proveedor con contadores por grupo
- [x] 28. Feed público de servicios publicados (R18.5)
- [ ] 29. Pendiente / siguientes pasos
  - [x] 29.1 Consumir la API desde Flutter: `mobile/` ya implementa Servicios (`ServiciosApi`, `ServiceRepository`, `ui/services/*`; pestaña Explorar = feed de servicios; sección en Cuenta). Compila (`flutter analyze` limpio, APK debug OK); falta prueba manual contra el backend levantado
  - [x] 29.2 Fotos de portada y logo de la página: `logoImageBase64`/`coverImageBase64` en POST/PATCH `/service-pages` (mismo contrato que Mini Tiendas), guardadas como BLOB (`service_page_images`) y servidas en `GET /service-images/:id` (público). Verificado por HTTP (35 comprobaciones); falta probar la selección de foto en el teléfono
  - [ ] 29.3 Hacer que `JwtAuthGuard` de identity consulte la blocklist (hallazgo de seguridad abierto)
  - [ ] 29.4 Tope de solicitudes abiertas por cliente y escaneo de adjuntos si se publica

- [ ] 30. Módulo Comprador: Modelos y Enums de Shipping
  - [ ] 30.1 Crear `buyer_address.dart` con tipos de dirección y georreferencia
  - [ ] 30.2 Crear `cart.dart` con carritos independientes por tienda y cálculo de totales en GTQ
  - [ ] 30.3 Crear `order.dart` con estados de orden, métodos de pago y snapshots de productos
  - [ ] 30.4 Crear `buyer_notification.dart` para avisos de compra
  - _Requisitos: R24, R27, R28, R29, R30_

- [ ] 31. Estado global en memoria: `BuyerController`
  - [ ] 31.1 Gestión de carritos por tienda (crear, actualizar cantidad, eliminar)
  - [ ] 31.2 Gestión de direcciones (agregar, predeterminada, activa)
  - [ ] 31.3 Gestión de órdenes (crear orden, simular avance de estados)
  - [ ] 31.4 Datos seed en `mock_data.dart` para tiendas, productos, direcciones y órdenes
  - _Requisitos: R24 a R31_

- [ ] 32. Pantallas de Descubrimiento y Producto
  - [ ] 32.1 `buyer_home_screen.dart` con header de ubicación, chips y carrusel de tiendas
  - [ ] 32.2 `buyer_explore_screen.dart` con búsqueda y pestañas de Productos / Tiendas
  - [ ] 32.3 `product_detail_screen.dart` con selector de cantidades y compra directa
  - _Requisitos: R24, R25, R26_

- [ ] 33. Pantallas de Carrito, Checkout y Direcciones
  - [ ] 33.1 `carts_list_screen.dart` y `cart_detail_screen.dart`
  - [ ] 33.2 `address_management_screen.dart` y `address_form_screen.dart`
  - [ ] 33.3 `checkout_screen.dart` y `order_success_screen.dart`
  - _Requisitos: R27, R28, R29_

- [ ] 34. Pedidos, Rastrear y Notificaciones
  - [ ] 34.1 `orders_list_screen.dart` (pestañas Activos/Completados/Cancelados)
  - [ ] 34.2 `order_detail_screen.dart` con timeline visual de estados
  - [ ] 34.3 `notifications_screen.dart` y conexión a la barra de navegación de `home_shell.dart`
  - _Requisitos: R30, R31_

## Backend `shopping` (microservicio de Compras)

> Código en `backend/shopping` (ver su README). Rehecho sobre la rama `feature/shopping-service`
> con el patrón de `servicios` (Drizzle, migraciones al arrancar, identidad del gateway). Verificado de
> extremo a extremo por el gateway con usuarios, tienda y productos reales (75 comprobaciones).

- [x] 35. Servicio y base de datos
  - [x] 35.1 Base `shopping` creada por el propio servicio al arrancar + migración `0000_init_shopping`
  - [x] 35.2 Tablas `buyer_addresses`, `carts`, `cart_items`, `orders`, `order_items`, `order_events`
  - [x] 35.3 Conexión en gateway (`/addresses`, `/carts`, `/orders`, protegidas), docker-compose, `init.sql`
- [x] 36. Autorización con el gateway: comprador (`buyer`) dueño por `x-user-id`; vendedor (`seller`) por `seller_profile_id`; lo ajeno = 404
- [x] 37. Direcciones (R28): CRUD, una predeterminada por usuario (índice parcial), coordenadas válidas
  - [x] 37.1 App: marcar la ubicación en el mapa (Google Maps) y "Usar mi ubicación actual"
- [x] 38. Carritos por tienda (R27): uno activo por tienda, precio/stock/estado consultados a ministores
- [x] 39. Checkout (R29): revalidación completa, `expectedTotal`, tarifas del servidor, transacción con bloqueo, `Idempotency-Key`, snapshots
- [x] 40. Pedidos (R30): bandejas comprador/vendedor con `counts`, detalle con `allowedActions`, máquina de estados por rol
- [ ] 41. Pendiente / siguientes pasos
  - [x] 41.0 Búsqueda del Home en el servidor (R24.3): `GET /feed?q=` por producto, descripción, tienda, etiquetas y categoría
  - [x] 41.1 Pantallas en `mobile/` (comprador: explorar, carrito, checkout, pedidos; vendedor: bandeja de pedidos)
  - [ ] 41.2 Notificaciones de compra (R31): el backend aún no las genera
  - [ ] 41.3 Impedir que un usuario compre en su propia tienda (ministores no guarda el usuario dueño)
  - _Requisitos: R27, R28, R29, R30_
