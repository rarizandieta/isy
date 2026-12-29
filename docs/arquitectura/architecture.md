# Arquitectura de Isy

> Generado automáticamente por `tools/arch-map`. No lo edites a mano: ejecuta `npm run build` en `tools/arch-map`.
> Versión interactiva: [`index.html`](./index.html).

## Contenedores y conexiones

```mermaid
flowchart LR
  app["App móvil"]
  nginx["nginx"]
  gateway["API Gateway"]
  identity["identity"]
  ministores["ministores"]
  servicios["servicios"]
  shopping["shopping"]
  postgres["PostgreSQL"]
  redis["Redis"]
  subgraph pg["PostgreSQL"]
    db_identity[("identity")]
    db_media[("media")]
    db_ministores[("ministores")]
    db_servicios[("servicios")]
    db_shopping[("shopping")]
  end
  app -->|"HTTPS :443"| nginx
  nginx -->|"/api/ → /"| gateway
  gateway -->|"/auth"| identity
  gateway -->|"/media/files /feed +4"| ministores
  gateway -->|"/service-feed /service-images +3"| servicios
  gateway -->|"/addresses /carts +1"| shopping
  identity -->|"Drizzle"| db_identity
  ministores -->|"TypeORM"| db_media
  ministores -->|"TypeORM"| db_ministores
  servicios -->|"Drizzle"| db_servicios
  shopping -->|"Drizzle"| db_shopping
  gateway -->|"rl: RW bl: R"| redis
  identity -->|"bl: W"| redis
  shopping -->|"MINISTORES_URL"| ministores
  identity -->|"JWT_SECRET"| gateway
```

## Rutas del gateway

| Servicio | Prefijos | Acceso |
|---|---|---|
| identity (identity) | `/auth` | público |
| ministores (ministores-media-files) | `/media/files` | público |
| ministores (ministores-feed) | `/feed` | público |
| ministores (ministores) | `/stores` `/catalogs` `/audit-logs` `/media` | JWT |
| servicios (servicios-feed) | `/service-feed` | público |
| servicios (servicios-images) | `/service-images` | público |
| servicios (servicios) | `/service-pages` `/service-templates` `/service-requests` | JWT |
| shopping (shopping) | `/addresses` `/carts` `/orders` | JWT |

## Endpoints

| Servicio | Método | Ruta pública | Acceso | Descripción |
|---|---|---|---|---|
| gateway | GET | `/api/health` | público |  |
| identity | POST | `/api/auth/register` | público | Capa de presentación (HTTP). |
| identity | POST | `/api/auth/login` | público | Capa de presentación (HTTP). |
| identity | GET | `/api/auth/me` | servicio: JwtAuthGuard | Capa de presentación (HTTP). |
| identity | POST | `/api/auth/refresh` | público | Registro manual. |
| identity | POST | `/api/auth/logout` | público | Usuario actual (requiere access token válido). |
| identity | GET | `/api/auth/profiles` | servicio: JwtAuthGuard | Gestión de perfiles del usuario (requiere access token válido). |
| identity | POST | `/api/auth/profiles` | servicio: JwtAuthGuard | Gestión de perfiles del usuario (requiere access token válido). |
| identity | POST | `/api/auth/profiles/:id/activate` | servicio: JwtAuthGuard | Lista los perfiles del usuario e indica cuál está activo. |
| identity | GET | `/health` | interno |  |
| ministores | GET | `/health` | interno |  |
| ministores | POST | `/api/media/assets` | JWT (gateway) |  |
| ministores | GET | `/api/media/assets/:id` | JWT (gateway) |  |
| ministores | GET | `/api/media/assets/owner/:ownerType/:ownerId` | JWT (gateway) |  |
| ministores | POST | `/api/media/assets/:id/variants` | JWT (gateway) |  |
| ministores | POST | `/api/media/assets/upload` | JWT (gateway) |  |
| ministores | GET | `/api/audit-logs` | JWT (gateway) |  |
| ministores | GET | `/api/catalogs/categories` | JWT (gateway) |  |
| ministores | GET | `/api/catalogs/units` | JWT (gateway) |  |
| ministores | GET | `/api/catalogs/tags` | JWT (gateway) |  |
| ministores | GET | `/api/catalogs/coverage-zones` | JWT (gateway) |  |
| ministores | POST | `/api/catalogs/categories` | JWT (gateway) |  |
| ministores | PATCH | `/api/catalogs/categories/:id` | JWT (gateway) |  |
| ministores | POST | `/api/catalogs/units` | JWT (gateway) |  |
| ministores | PATCH | `/api/catalogs/units/:id` | JWT (gateway) |  |
| ministores | POST | `/api/catalogs/tags` | JWT (gateway) |  |
| ministores | PATCH | `/api/catalogs/tags/:id` | JWT (gateway) |  |
| ministores | GET | `/api/feed` | público |  |
| ministores | GET | `/api/stores/mine` | JWT (gateway) |  |
| ministores | GET | `/api/stores/:id` | JWT (gateway) |  |
| ministores | POST | `/api/stores` | JWT (gateway) |  |
| ministores | POST | `/api/stores/with-image` | JWT (gateway) |  |
| ministores | PATCH | `/api/stores/:id` | JWT (gateway) |  |
| ministores | PATCH | `/api/stores/:id/with-image` | JWT (gateway) |  |
| ministores | DELETE | `/api/stores/:id` | JWT (gateway) |  |
| ministores | GET | `/api/stores/:id/sections` | JWT (gateway) |  |
| ministores | POST | `/api/stores/:id/sections` | JWT (gateway) |  |
| ministores | PATCH | `/api/stores/:id/sections/reorder` | JWT (gateway) | segmento estático 'reorder' no sea capturado por el :sectionId (ParseIntPipe). |
| ministores | PATCH | `/api/stores/:id/sections/:sectionId` | JWT (gateway) |  |
| ministores | DELETE | `/api/stores/:id/sections/:sectionId` | JWT (gateway) |  |
| ministores | GET | `/api/stores/:id/products` | JWT (gateway) |  |
| ministores | GET | `/api/stores/:id/products/:productId` | JWT (gateway) |  |
| ministores | POST | `/api/stores/:id/products` | JWT (gateway) |  |
| ministores | POST | `/api/stores/:id/products/with-image` | JWT (gateway) |  |
| ministores | PATCH | `/api/stores/:id/products/:productId` | JWT (gateway) |  |
| ministores | PATCH | `/api/stores/:id/products/:productId/with-image` | JWT (gateway) |  |
| ministores | DELETE | `/api/stores/:id/products/:productId` | JWT (gateway) |  |
| ministores | GET | `/api/media/files/*` | público | Sirve los archivos del volumen de media (imágenes) directamente. |
| servicios | GET | `/api/service-images/:id` | público |  |
| servicios | POST | `/api/service-pages/:pageId/offerings` | JWT (gateway) | Servicios de una página (con su formulario de solicitud). |
| servicios | GET | `/api/service-pages/:pageId/offerings/:offeringId` | JWT (gateway) | Servicios de una página (con su formulario de solicitud). |
| servicios | PATCH | `/api/service-pages/:pageId/offerings/:offeringId` | JWT (gateway) | Crea un servicio con su formulario. |
| servicios | DELETE | `/api/service-pages/:pageId/offerings/:offeringId` | JWT (gateway) | Edita el servicio. |
| servicios | POST | `/api/service-pages` | JWT (gateway) | Páginas de servicios. |
| servicios | GET | `/api/service-pages/mine` | JWT (gateway) | Páginas de servicios. |
| servicios | GET | `/api/service-pages` | JWT (gateway) | Crea una página de servicios para el perfil activo (opcionalmente desde una plantilla). |
| servicios | GET | `/api/service-pages/:id` | JWT (gateway) | Páginas del perfil activo, con contadores de servicios y solicitudes nuevas. |
| servicios | PATCH | `/api/service-pages/:id` | JWT (gateway) |  |
| servicios | DELETE | `/api/service-pages/:id` | JWT (gateway) | Detalle de una página con sus servicios y formularios (los borradores, solo para el dueño). |
| servicios | GET | `/api/service-templates` | JWT (gateway) |  |
| servicios | GET | `/api/service-feed` | público |  |
| servicios | GET | `/health` | interno |  |
| servicios | POST | `/api/service-requests` | JWT (gateway) | Solicitudes de servicio. |
| servicios | GET | `/api/service-requests/mine` | JWT (gateway) | Envía una solicitud. |
| servicios | GET | `/api/service-requests/received` | JWT (gateway) | Mis solicitudes como cliente. |
| servicios | GET | `/api/service-requests/:id` | JWT (gateway) |  |
| servicios | POST | `/api/service-requests/:id/actions/:action` | JWT (gateway) | Bandeja del proveedor: solicitudes recibidas por las páginas del perfil activo. |
| servicios | GET | `/api/service-requests/:id/files/:fileId` | JWT (gateway) | Acciones del ciclo de vida: quote, accept, reject, start, ready, complete, cancel. |
| shopping | GET | `/api/addresses` | JWT (gateway) |  |
| shopping | POST | `/api/addresses` | JWT (gateway) |  |
| shopping | GET | `/api/addresses/:id` | JWT (gateway) |  |
| shopping | PATCH | `/api/addresses/:id` | JWT (gateway) |  |
| shopping | POST | `/api/addresses/:id/default` | JWT (gateway) |  |
| shopping | DELETE | `/api/addresses/:id` | JWT (gateway) |  |
| shopping | GET | `/api/carts` | JWT (gateway) | Carritos del comprador (uno por tienda). |
| shopping | POST | `/api/carts/items` | JWT (gateway) | Carritos del comprador (uno por tienda). |
| shopping | GET | `/api/carts/:cartId` | JWT (gateway) |  |
| shopping | PATCH | `/api/carts/:cartId/items/:itemId` | JWT (gateway) |  |
| shopping | DELETE | `/api/carts/:cartId/items/:itemId` | JWT (gateway) | Agrega un producto (crea el carrito de esa tienda si no existe). |
| shopping | DELETE | `/api/carts/:cartId` | JWT (gateway) |  |
| shopping | GET | `/health` | interno |  |
| shopping | POST | `/api/orders` | JWT (gateway) | Pedidos. |
| shopping | GET | `/api/orders/mine` | JWT (gateway) | Pedidos. |
| shopping | GET | `/api/orders/received` | JWT (gateway) | Checkout de un carrito. |
| shopping | GET | `/api/orders/:id` | JWT (gateway) |  |
| shopping | POST | `/api/orders/:id/actions/:action` | JWT (gateway) | Pedidos recibidos por la tienda del perfil vendedor activo. |

## Seguridad y tokens

**identity** firma el access token (`HS256`) con `JWT_SECRET` y **gateway** lo verifica con el mismo secreto: no hay llamada de red entre ellos. Comparten el secreto y la blocklist de Redis.

| Dónde se valida | Cómo | ¿Blocklist? | Qué protege |
|---|---|---|---|
| gateway | Firma HS256 con JWT_SECRET + consulta la blocklist en Redis | sí | `/stores` `/catalogs` `/audit-logs` `/media` `/service-pages` `/service-templates` `/service-requests` `/addresses` `/carts` `/orders` |
| identity | JwtAuthGuard: solo firma (HS256), sin consultar la blocklist | no | `GET /api/auth/me` `GET /api/auth/profiles` `POST /api/auth/profiles` `POST /api/auth/profiles/:id/activate` |
| servicios | GatewayAuthGuard: firma + blocklist | sí |  |
| shopping | GatewayAuthGuard: firma + blocklist | sí |  |

**Cabeceras que el gateway inyecta:** `x-correlation-id`, `x-user-id`, `x-profile-id`, `x-profile-type` (y quita `Authorization` en rutas protegidas).

### Hallazgos

- ⚠ **Un token revocado (logout) sigue funcionando en las rutas que valida identity.** identity escribe bl:<jti> en Redis al hacer logout, pero solo el gateway lo lee y solo en rutas protegidas. Estas rutas están marcadas como públicas en el gateway y las valida JwtAuthGuard (backend/identity/src/auth/presentation/guards/jwt-auth.guard.ts), que comprueba la firma pero no la blocklist. Hasta que expire el access token (ACCESS_TTL), un token cerrado puede usarlas: GET /api/auth/me, GET /api/auth/profiles, POST /api/auth/profiles, POST /api/auth/profiles/:id/activate. Algunas emiten un access token nuevo (cambiar/crear perfil). _Qué hacer:_ Hacer que JwtAuthGuard consulte el puerto TokenBlocklist (ya existe en identity) antes de aceptar el token.
- ℹ **JWT_SECRET de desarrollo en docker-compose.yml.** El valor está escrito en el compose (marcado DEV ONLY por el propio archivo) y se comparte entre gateway y identity. Con HS256 (clave simétrica) cualquier servicio que tenga el secreto puede además firmar tokens. El código ya declara el TODO de migrar a RS256. _Qué hacer:_ En producción: secreto desde un gestor de secretos y RS256 (identity firma con la privada; el gateway solo lleva la pública).
- ℹ **En desarrollo, los servicios que confían en cabeceras de identidad tienen el puerto publicado.** ministores (:3002) se pueden llamar directo, sin pasar por el gateway: quien llegue ahí puede enviar su propio x-profile-id / x-user-id. En producción solo nginx está expuesto. _Qué hacer:_ Está bien en desarrollo (docker-compose.override.yml). Verificar que el despliegue use solo docker-compose.yml.
- ℹ **Si Redis cae, la blocklist y el rate limit dejan pasar (fail-open).** Decisión explícita en el código: se prioriza disponibilidad. La ventana de riesgo la acota el TTL corto del access token.

## Estructura interna de los servicios

### identity

```mermaid
flowchart LR
  identity_AuthServiceImpl["AuthServiceImpl"]
  identity_AuthService{{"AuthService"}}
  identity_SessionRepository{{"SessionRepository"}}
  identity_UserRepository{{"UserRepository"}}
  identity_PasswordHasher{{"PasswordHasher"}}
  identity_TokenBlocklist{{"TokenBlocklist"}}
  identity_TokenService{{"TokenService"}}
  identity_DrizzleSessionRepository["DrizzleSessionRepository"]
  identity_DrizzleUserRepository["DrizzleUserRepository"]
  identity_BcryptPasswordHasher["BcryptPasswordHasher"]
  identity_JwtTokenService["JwtTokenService"]
  identity_RedisTokenBlocklist["RedisTokenBlocklist"]
  identity_AuthController["AuthController"]
  identity_JwtAuthGuard["JwtAuthGuard"]
  identity_ProfilesController["ProfilesController"]
  identity_AllExceptionsFilter["AllExceptionsFilter"]
  table_identity_user_sessions[("user_sessions")]
  table_identity_auth_identities[("auth_identities")]
  table_identity_profiles[("profiles")]
  table_identity_roles[("roles")]
  table_identity_user_roles[("user_roles")]
  table_identity_users[("users")]
  lib_identity_bcrypt["bcrypt"]
  lib_identity_nestjwt["@nestjs/jwt"]
  ext_redis["Redis"]
  identity_AuthServiceImpl --> identity_UserRepository
  identity_AuthServiceImpl --> identity_SessionRepository
  identity_AuthServiceImpl --> identity_PasswordHasher
  identity_AuthServiceImpl --> identity_TokenService
  identity_AuthServiceImpl --> identity_TokenBlocklist
  identity_DrizzleSessionRepository -->|"CRU"| table_identity_user_sessions
  identity_DrizzleUserRepository -->|"CR"| table_identity_auth_identities
  identity_DrizzleUserRepository -->|"CRU"| table_identity_profiles
  identity_DrizzleUserRepository -->|"R"| table_identity_roles
  identity_DrizzleUserRepository -->|"CR"| table_identity_user_roles
  identity_DrizzleUserRepository -->|"CRU"| table_identity_users
  identity_BcryptPasswordHasher -.-> lib_identity_bcrypt
  identity_JwtTokenService -.-> lib_identity_nestjwt
  identity_RedisTokenBlocklist --> ext_redis
  identity_AuthController --> identity_AuthService
  identity_AuthController --> identity_TokenService
  identity_AuthController --> identity_JwtAuthGuard
  identity_JwtAuthGuard --> identity_TokenService
  identity_ProfilesController --> identity_AuthService
  identity_ProfilesController --> identity_JwtAuthGuard
  identity_AuthService -.->|"implementa"| identity_AuthServiceImpl
  identity_UserRepository -.->|"implementa"| identity_DrizzleUserRepository
  identity_SessionRepository -.->|"implementa"| identity_DrizzleSessionRepository
  identity_PasswordHasher -.->|"implementa"| identity_BcryptPasswordHasher
  identity_TokenService -.->|"implementa"| identity_JwtTokenService
  identity_TokenBlocklist -.->|"implementa"| identity_RedisTokenBlocklist
```

### ministores

```mermaid
flowchart LR
  ministores_DatabaseExceptionFilter["DatabaseExceptionFilter"]
  ministores_MediaService["MediaService"]
  ministores_MediaController["MediaController"]
  ministores_MinistoresService["MinistoresService"]
  ministores_AuditLogsController["AuditLogsController"]
  ministores_CatalogsController["CatalogsController"]
  ministores_FeedController["FeedController"]
  ministores_MinistoresController["MinistoresController"]
  table_media_media_assets[("media_assets")]
  table_media_media_asset_variants[("media_asset_variants")]
  lib_ministores_sharp["sharp"]
  lib_ministores_fs["Disco"]
  table_ministores_mini_stores[("mini_stores")]
  table_ministores_store_categories[("store_categories")]
  table_ministores_product_units[("product_units")]
  table_ministores_product_tags[("product_tags")]
  table_ministores_store_sections[("store_sections")]
  table_ministores_mini_store_delivery_options[("mini_store_delivery_options")]
  table_ministores_mini_store_payment_methods[("mini_store_payment_methods")]
  table_ministores_store_products[("store_products")]
  table_ministores_store_product_tags[("store_product_tags")]
  table_ministores_audit_logs[("audit_logs")]
  table_ministores_coverage_zones[("coverage_zones")]
  table_ministores_mini_store_coverage_zones[("mini_store_coverage_zones")]
  table_ministores_coverage_sectors[("coverage_sectors")]
  table_ministores_mini_store_coverage_sectors[("mini_store_coverage_sectors")]
  ministores_MediaService -->|"CRU"| table_media_media_assets
  ministores_MediaService -->|"CRU"| table_media_media_asset_variants
  ministores_MediaService -.-> lib_ministores_sharp
  ministores_MediaService -.-> lib_ministores_fs
  ministores_MediaController --> ministores_MediaService
  ministores_MinistoresService -->|"CRU"| table_ministores_mini_stores
  ministores_MinistoresService -->|"CRU"| table_ministores_store_categories
  ministores_MinistoresService -->|"CRU"| table_ministores_product_units
  ministores_MinistoresService -->|"CRU"| table_ministores_product_tags
  ministores_MinistoresService -->|"CRU"| table_ministores_store_sections
  ministores_MinistoresService -->|"CRUD"| table_ministores_mini_store_delivery_options
  ministores_MinistoresService -->|"CRUD"| table_ministores_mini_store_payment_methods
  ministores_MinistoresService -->|"CRU"| table_ministores_store_products
  ministores_MinistoresService -->|"CRUD"| table_ministores_store_product_tags
  ministores_MinistoresService -->|"CRU"| table_ministores_audit_logs
  ministores_MinistoresService -->|"R"| table_ministores_coverage_zones
  ministores_MinistoresService -->|"CRUD"| table_ministores_mini_store_coverage_zones
  ministores_MinistoresService -->|"R"| table_ministores_coverage_sectors
  ministores_MinistoresService -->|"CRUD"| table_ministores_mini_store_coverage_sectors
  ministores_MinistoresService --> ministores_MediaService
  ministores_AuditLogsController --> ministores_MinistoresService
  ministores_CatalogsController --> ministores_MinistoresService
  ministores_FeedController --> ministores_MinistoresService
  ministores_MinistoresController --> ministores_MinistoresService
```

### servicios

```mermaid
flowchart LR
  servicios_ImagesController["ImagesController"]
  servicios_OfferingsController["OfferingsController"]
  servicios_OfferingsService["OfferingsService"]
  servicios_PageAccess["PageAccess"]
  servicios_PagesController["PagesController"]
  servicios_PagesService["PagesService"]
  servicios_TemplatesController["TemplatesController"]
  servicios_AllExceptionsFilter["AllExceptionsFilter"]
  servicios_GatewayAuthGuard["GatewayAuthGuard"]
  servicios_FeedController["FeedController"]
  servicios_FeedService["FeedService"]
  servicios_RequestsController["RequestsController"]
  servicios_RequestsService["RequestsService"]
  table_servicios_service_offerings[("service_offerings")]
  table_servicios_service_request_fields[("service_request_fields")]
  table_servicios_service_pages[("service_pages")]
  table_servicios_service_page_images[("service_page_images")]
  table_servicios_service_requests[("service_requests")]
  table_servicios_service_request_answers[("service_request_answers")]
  table_servicios_service_request_events[("service_request_events")]
  table_servicios_service_request_files[("service_request_files")]
  servicios_ImagesController --> servicios_PagesService
  servicios_OfferingsController --> servicios_OfferingsService
  servicios_OfferingsService --> servicios_PageAccess
  servicios_OfferingsService -->|"CRU"| table_servicios_service_offerings
  servicios_OfferingsService -->|"CRUD"| table_servicios_service_request_fields
  servicios_PageAccess -->|"R"| table_servicios_service_pages
  servicios_PagesController --> servicios_PagesService
  servicios_PagesService --> servicios_OfferingsService
  servicios_PagesService --> servicios_PageAccess
  servicios_PagesService -->|"RU"| table_servicios_service_offerings
  servicios_PagesService -->|"CRD"| table_servicios_service_page_images
  servicios_PagesService -->|"CRU"| table_servicios_service_pages
  servicios_PagesService -->|"R"| table_servicios_service_requests
  servicios_FeedController --> servicios_FeedService
  servicios_FeedService -->|"R"| table_servicios_service_offerings
  servicios_FeedService -->|"R"| table_servicios_service_pages
  servicios_RequestsController --> servicios_RequestsService
  servicios_RequestsService -->|"R"| table_servicios_service_offerings
  servicios_RequestsService -->|"R"| table_servicios_service_pages
  servicios_RequestsService -->|"CR"| table_servicios_service_request_answers
  servicios_RequestsService -->|"CR"| table_servicios_service_request_events
  servicios_RequestsService -->|"R"| table_servicios_service_request_fields
  servicios_RequestsService -->|"CR"| table_servicios_service_request_files
  servicios_RequestsService -->|"CRU"| table_servicios_service_requests
```

### shopping

```mermaid
flowchart LR
  shopping_AddressesController["AddressesController"]
  shopping_AddressesService["AddressesService"]
  shopping_CartsController["CartsController"]
  shopping_CartsService["CartsService"]
  shopping_MinistoresClient["MinistoresClient"]
  shopping_AllExceptionsFilter["AllExceptionsFilter"]
  shopping_GatewayAuthGuard["GatewayAuthGuard"]
  shopping_OrdersController["OrdersController"]
  shopping_OrdersService["OrdersService"]
  table_shopping_buyer_addresses[("buyer_addresses")]
  table_shopping_cart_items[("cart_items")]
  table_shopping_carts[("carts")]
  table_shopping_order_events[("order_events")]
  table_shopping_order_items[("order_items")]
  table_shopping_orders[("orders")]
  shopping_AddressesController --> shopping_AddressesService
  shopping_AddressesService -->|"CRU"| table_shopping_buyer_addresses
  shopping_CartsController --> shopping_CartsService
  shopping_CartsService --> shopping_MinistoresClient
  shopping_CartsService -->|"CRUD"| table_shopping_cart_items
  shopping_CartsService -->|"CRUD"| table_shopping_carts
  shopping_OrdersController --> shopping_OrdersService
  shopping_OrdersService --> shopping_MinistoresClient
  shopping_OrdersService --> shopping_CartsService
  shopping_OrdersService --> shopping_AddressesService
  shopping_OrdersService -->|"U"| table_shopping_cart_items
  shopping_OrdersService -->|"U"| table_shopping_carts
  shopping_OrdersService -->|"CR"| table_shopping_order_events
  shopping_OrdersService -->|"CR"| table_shopping_order_items
  shopping_OrdersService -->|"CRU"| table_shopping_orders
```

### gateway

```mermaid
flowchart LR
  gateway_step0["0. CORS"]
  gateway_step1["1. Correlation id"]
  gateway_step2["2. Log mínimo del tráfico que entra por el borde."]
  gateway_step3["3. Rate limiting por IP"]
  gateway_createRateLimitMiddleware["createRateLimitMiddleware"]
  ext_redis["Redis"]
  gateway_step4["4. Autorización"]
  gateway_matchRoute["matchRoute"]
  gateway_isTokenBlocked["isTokenBlocked"]
  gateway_jsonwebtoken["jsonwebtoken"]
  gateway_step5["5. Un proxy por microservicio, según la tabla de rutas."]
  gateway_createServiceProxies["createServiceProxies"]
  peer_identity["identity"]
  peer_ministores["ministores"]
  peer_servicios["servicios"]
  peer_shopping["shopping"]
  gateway_step0 --> gateway_step1
  gateway_step1 --> gateway_step2
  gateway_step2 --> gateway_step3
  gateway_step3 --> gateway_createRateLimitMiddleware
  gateway_createRateLimitMiddleware --> ext_redis
  gateway_step3 --> gateway_step4
  gateway_step4 --> gateway_matchRoute
  gateway_step4 --> gateway_isTokenBlocked
  gateway_isTokenBlocked --> ext_redis
  gateway_step4 -.-> gateway_jsonwebtoken
  gateway_step4 --> gateway_step5
  gateway_step5 --> gateway_createServiceProxies
  gateway_createServiceProxies --> peer_identity
  gateway_createServiceProxies --> peer_ministores
  gateway_createServiceProxies --> peer_servicios
  gateway_createServiceProxies --> peer_shopping
```

## Bases de datos

### identity (identity · Drizzle)

```mermaid
erDiagram
  users {
    serial id PK
    varchar_120_ full_name
    text email
    text avatar_url
    user_status status
    timestamp email_verified_at
    timestamp last_login_at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  auth_identities {
    serial id PK
    integer user_id FK
    auth_provider provider
    varchar_255_ provider_uid
    text password_hash
    text email
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  roles {
    serial id PK
    varchar_32_ code
    varchar_60_ name
    text description
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  user_roles {
    serial id PK
    integer user_id FK
    integer role_id FK
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  profiles {
    serial id PK
    integer user_id FK
    profile_type type
    varchar_120_ display_name
    boolean is_default
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  user_sessions {
    serial id PK
    integer user_id FK
    text refresh_token_hash
    text user_agent
    text ip_address
    timestamp last_used_at
    timestamp expires_at
    timestamp revoked_at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  users ||--o{ auth_identities : "user_id"
  users ||--o{ user_roles : "user_id"
  roles ||--o{ user_roles : "role_id"
  users ||--o{ profiles : "user_id"
  users ||--o{ user_sessions : "user_id"
```

### media (ministores · TypeORM)

```mermaid
erDiagram
  media_assets {
    bigint id PK
    media_owner_type owner_type
    bigint owner_id
    media_quality_mode quality_mode
    media_asset_status status
    varchar_100_ mime_type
    varchar_255_ original_filename
    char_64_ checksum_sha256
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
    timestamptz deleted_at
  }
  media_asset_variants {
    bigint id PK
    bigint media_asset_id FK
    media_variant_type variant
    varchar_120_ bucket
    varchar_400_ storage_key
    text public_url
    bigint size_bytes
    int width_px
    int height_px
    boolean is_default
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  media_processing_logs {
    bigint id PK
    bigint media_asset_id FK
    text message
    jsonb metadata
    timestamptz created_at
  }
  media_assets ||--o{ media_asset_variants : "media_asset_id"
  media_assets ||--o{ media_processing_logs : "media_asset_id"
```

### ministores (ministores · TypeORM)

```mermaid
erDiagram
  store_categories {
    bigint id PK
    varchar_40_ code
    varchar_80_ name
    text description
    text image_url
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  product_units {
    bigint id PK
    varchar_30_ code
    varchar_60_ name
    text description
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  product_tags {
    bigint id PK
    varchar_40_ code
    varchar_80_ name
    text description
    text image_url
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  mini_stores {
    bigint id PK
    bigint seller_profile_id
    varchar_120_ slug
    varchar_80_ name
    varchar_120_ tagline
    text description
    bigint category_id FK
    text logo_url
    text cover_url
    char_7_ accent_color
    store_status status
    boolean is_open
    varchar_120_ schedule_text
    varchar_120_ zone_text
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
    timestamptz deleted_at
    bytea logo_image
    varchar_64_ logo_image_mime
    bytea cover_image
    varchar_64_ cover_image_mime
  }
  mini_store_delivery_options {
    bigint store_id PK
    delivery_option option PK
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  mini_store_payment_methods {
    bigint store_id PK
    payment_method method PK
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  store_sections {
    bigint id PK
    bigint store_id FK
    varchar_60_ name
    text description
    text image_url
    int position
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
    timestamptz deleted_at
  }
  store_products {
    bigint id PK
    bigint store_id FK
    bigint section_id FK
    varchar_100_ name
    text description
    numeric_12_2_ price
    numeric_12_2_ offer_price
    bigint unit_id FK
    text image_url
    stock_status stock
    product_status status
    boolean is_featured
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
    timestamptz deleted_at
    bytea image_blob
    varchar_64_ image_mime
  }
  store_product_tags {
    bigint product_id PK
    bigint tag_id PK
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  audit_logs {
    bigint id PK
    varchar_80_ entity_name
    bigint entity_id
    audit_action action
    bigint actor_profile_id
    varchar_100_ request_id
    jsonb changes
    jsonb metadata
    timestamptz created_at
  }
  coverage_zones {
    bigint id PK
    varchar_40_ code
    varchar_80_ name
    double_precision latitude
    double_precision longitude
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  mini_store_coverage_zones {
    bigint store_id PK
    bigint zone_id PK
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  coverage_sectors {
    bigint id PK
    bigint zone_id FK
    varchar_40_ code
    varchar_80_ name
    integer position
    double_precision latitude
    double_precision longitude
    jsonb polygon
    boolean is_active
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  mini_store_coverage_sectors {
    bigint store_id PK
    bigint sector_id PK
    timestamptz created_at
    bigint created_by
    timestamptz updated_at
    bigint updated_by
  }
  store_categories ||--o{ mini_stores : "category_id"
  mini_stores ||--o{ mini_store_delivery_options : "store_id"
  mini_stores ||--o{ mini_store_payment_methods : "store_id"
  mini_stores ||--o{ store_sections : "store_id"
  mini_stores ||--o{ store_products : "store_id"
  store_sections ||--o{ store_products : "section_id"
  product_units ||--o{ store_products : "unit_id"
  store_products ||--o{ store_product_tags : "product_id"
  product_tags ||--o{ store_product_tags : "tag_id"
  mini_stores ||--o{ mini_store_coverage_zones : "store_id"
  coverage_zones ||--o{ mini_store_coverage_zones : "zone_id"
  coverage_zones ||--o{ coverage_sectors : "zone_id"
  mini_stores ||--o{ mini_store_coverage_sectors : "store_id"
  coverage_sectors ||--o{ mini_store_coverage_sectors : "sector_id"
```

### servicios (servicios · Drizzle)

```mermaid
erDiagram
  service_pages {
    serial id PK
    integer provider_profile_id
    integer provider_user_id
    varchar_80_ name
    varchar_120_ tagline
    text description
    varchar_60_ category
    varchar_7_ accent_color
    boolean is_available
    varchar_120_ schedule
    varchar_120_ zone
    integer logo_image_id
    integer cover_image_id
    service_mode modes
    payment_method payment_methods
    timestamp deleted_at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_page_images {
    serial id PK
    integer page_id FK
    varchar_5_ kind
    varchar_30_ mime_type
    integer size_bytes
    varchar_64_ sha256
    bytea data
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_offerings {
    serial id PK
    integer page_id FK
    varchar_100_ name
    text description
    service_flow flow
    pricing_model pricing
    numeric price
    varchar_24_ unit
    integer duration_minutes
    boolean is_featured
    offering_status status
    timestamp published_at
    integer position
    timestamp deleted_at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_request_fields {
    serial id PK
    integer offering_id FK
    varchar_80_ label
    field_type type
    boolean is_required
    varchar_120_ hint
    jsonb options
    boolean is_quantity
    integer position
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_requests {
    serial id PK
    integer page_id FK
    integer offering_id FK
    integer client_user_id
    integer client_profile_id
    varchar_120_ client_name
    service_mode mode
    timestamp scheduled_at
    text note
    numeric estimate
    numeric quote
    request_status status
    varchar_80_ page_name
    varchar_100_ offering_name
    varchar_24_ unit
    service_flow flow
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_request_answers {
    serial id PK
    integer request_id FK
    integer field_id FK
    varchar_80_ label
    field_type type
    text value
    integer position
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_request_files {
    serial id PK
    integer request_id FK
    integer answer_id FK
    varchar_200_ file_name
    varchar_100_ mime_type
    integer size_bytes
    varchar_64_ sha256
    bytea data
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_request_events {
    serial id PK
    integer request_id FK
    request_status status
    text note
    integer actor_profile_id
    timestamp at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  service_pages ||--o{ service_page_images : "page_id"
  service_pages ||--o{ service_offerings : "page_id"
  service_offerings ||--o{ service_request_fields : "offering_id"
  service_pages ||--o{ service_requests : "page_id"
  service_offerings ||--o{ service_requests : "offering_id"
  service_requests ||--o{ service_request_answers : "request_id"
  service_request_fields ||--o{ service_request_answers : "field_id"
  service_requests ||--o{ service_request_files : "request_id"
  service_request_answers ||--o{ service_request_files : "answer_id"
  service_requests ||--o{ service_request_events : "request_id"
```

### shopping (shopping · Drizzle)

```mermaid
erDiagram
  buyer_addresses {
    serial id PK
    integer user_id
    varchar_80_ label
    address_type address_type
    varchar_120_ contact_name
    varchar_30_ phone
    varchar_80_ country
    varchar_80_ state
    varchar_80_ city
    varchar_120_ zone
    varchar_250_ address_line1
    varchar_250_ address_line2
    varchar_300_ reference
    coordinate latitude
    coordinate longitude
    boolean is_default
    timestamp deleted_at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  carts {
    serial id PK
    integer user_id
    integer buyer_profile_id
    integer store_id
    varchar_80_ store_name
    text store_logo_url
    varchar_7_ store_accent_color
    cart_status status
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  cart_items {
    serial id PK
    integer cart_id FK
    integer product_id
    varchar_120_ name
    varchar_60_ unit_name
    text image_url
    money unit_price
    integer quantity
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  orders {
    serial id PK
    varchar_30_ order_number
    integer user_id
    integer buyer_profile_id
    integer store_id
    integer seller_profile_id
    varchar_80_ store_name
    text store_logo_url
    integer cart_id FK
    fulfillment_type fulfillment_type
    payment_method payment_method
    order_status status
    varchar_3_ currency_code
    money subtotal
    money delivery_fee
    money total
    jsonb delivery_address
    varchar_500_ notes
    varchar_120_ payment_reference
    varchar_80_ idempotency_key
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  order_items {
    serial id PK
    integer order_id FK
    integer product_id
    varchar_120_ name
    varchar_60_ unit_name
    text image_url
    money unit_price
    integer quantity
    money line_total
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  order_events {
    serial id PK
    integer order_id FK
    order_status status
    varchar_500_ note
    order_actor_role actor_role
    integer actor_profile_id
    timestamp at
    timestamp created_at
    integer created_by
    timestamp updated_at
    integer updated_by
  }
  carts ||--o{ cart_items : "cart_id"
  carts ||--o{ orders : "cart_id"
  orders ||--o{ order_items : "order_id"
  orders ||--o{ order_events : "order_id"
```

### Referencias lógicas entre bases

- `ministores.mini_stores.seller_profile_id` → `identity.profiles.id`: Referencia lógica: no hay FK entre bases. El perfil llega en el header x-profile-id que inyecta el gateway.

## Redis

| Servicio | Clave | Acceso | Para qué |
|---|---|---|---|
| gateway | `rl:` | lee y escribe | Rate limiting en el borde (por IP), respaldado por Redis. |
| gateway | `bl:` | lee | Blocklist de access tokens revocados. |
| identity | `bl:` | escribe | Implementación de la blocklist con Redis (clave `bl:<jti>` con TTL). |

## Flujos

### Inicio de sesión

Credenciales → tokens. Es una ruta pública del gateway, con rate limit estricto.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant redis as Redis
  participant identity as identity
  participant db_identity as identity
  app->>nginx: POST /api/auth/login
  nginx->>gateway: POST /auth/login
  gateway->>redis: INCR rl:* por IP
  gateway->>identity: proxy /auth (público)
  identity->>db_identity: credenciales, roles, perfil activo
  identity->>db_identity: crea user_sessions + last_login_at
  identity-->>app: 200 accessToken + refreshToken
```

### Petición protegida

Cómo llega la identidad a un microservicio sin que este lea el JWT.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant redis as Redis
  participant ministores as ministores
  participant db_ministores as ministores
  app->>nginx: GET /api/stores/mine
  nginx->>gateway: GET /stores/mine
  gateway->>gateway: valida firma HS256
  gateway->>redis: EXISTS bl:<jti>
  gateway->>ministores: proxy + x-user-id, x-profile-id, x-profile-type
  ministores->>db_ministores: mini_stores por seller_profile_id
  ministores-->>app: 200 tienda del perfil
```

### Emisión y validación del JWT

identity firma, el gateway verifica. No hay llamadas de red entre ellos: comparten el secreto y la blocklist de Redis.

```mermaid
sequenceDiagram
  participant identity as identity
  participant app as App móvil
  participant gateway as API Gateway
  participant redis as Redis
  identity->>identity: firma el JWT (HS256)
  identity-->>app: accessToken + refreshToken
  app->>gateway: Authorization: Bearer <JWT>
  gateway->>gateway: verifica la firma HS256
  gateway->>redis: EXISTS bl:<jti>
  gateway->>gateway: inyecta cabeceras x-*
```

### Ruta que valida identity (GET /auth/me)

El prefijo /auth es público en el gateway, así que el token lo valida el propio identity con su JwtAuthGuard.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant identity as identity
  participant db_identity as identity
  app->>nginx: GET /api/auth/me
  nginx->>gateway: GET /auth/me
  gateway->>gateway: /auth es pública: no valida
  gateway->>identity: proxy /auth
  identity->>identity: JwtAuthGuard: verifica firma
  identity->>db_identity: usuario y roles por sub
  identity-->>app: 200 usuario
```

### Solicitar un servicio con archivos

El cliente envía su pedido (p. ej. documentos a imprimir). El servidor valida contra el formulario del proveedor y guarda los archivos como BLOB en Postgres.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant redis as Redis
  participant servicios as servicios
  participant db_servicios as servicios
  app->>nginx: POST /api/service-requests (multipart)
  nginx->>gateway: POST /service-requests
  gateway->>gateway: valida firma HS256
  gateway->>redis: EXISTS bl:<jti>
  gateway->>servicios: proxy + x-user-id, x-profile-id, x-profile-type
  servicios->>servicios: GatewayAuthGuard
  servicios->>servicios: valida contra el formulario
  servicios->>db_servicios: solicitud + respuestas + adjuntos (bytea)
  servicios-->>app: 201 detalle de la solicitud
```

### Descargar un adjunto

Los adjuntos son privados: solo el cliente de la solicitud y el proveedor dueño de la página.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant gateway as API Gateway
  participant servicios as servicios
  participant db_servicios as servicios
  app->>gateway: GET /service-requests/:id/files/:fileId
  gateway->>servicios: proxy protegido + x-*
  servicios->>db_servicios: ¿eres cliente o proveedor de esta solicitud?
  servicios->>db_servicios: lee el BLOB del archivo
  servicios-->>app: 200 archivo
```

### Renovar sesión

Rotación del refresh token: cada uso emite uno nuevo.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant identity as identity
  participant db_identity as identity
  app->>nginx: POST /api/auth/refresh
  nginx->>gateway: POST /auth/refresh
  gateway->>identity: proxy /auth (público)
  identity->>db_identity: busca sesión activa por hash
  identity->>db_identity: rota el hash + last_used_at
  identity-->>app: 200 nuevo access + refresh
```

### Cerrar sesión

Revoca el refresh token y bloquea el access token restante en Redis.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant identity as identity
  participant db_identity as identity
  participant redis as Redis
  app->>nginx: POST /api/auth/logout
  nginx->>gateway: POST /auth/logout
  gateway->>identity: proxy /auth (público)
  identity->>db_identity: revoca user_sessions
  identity->>redis: SET bl:<jti> EX <vida restante>
  identity-->>app: 204 sin contenido
```

### Cambiar de perfil

El perfil activo viaja dentro del token, así que cambiarlo re-emite el access token.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant identity as identity
  participant db_identity as identity
  app->>nginx: POST /api/auth/profiles/:id/activate
  nginx->>gateway: POST /auth/profiles/:id/activate
  gateway->>identity: proxy /auth (público)
  identity->>db_identity: activa el perfil del usuario
  identity-->>app: 200 nuevo accessToken + perfiles
```

### Feed público

Se puede navegar sin token: no hay contexto de perfil.

```mermaid
sequenceDiagram
  participant app as App móvil
  participant nginx as nginx
  participant gateway as API Gateway
  participant ministores as ministores
  participant db_ministores as ministores
  app->>nginx: GET /api/feed
  nginx->>gateway: GET /feed
  gateway->>ministores: proxy /feed (público)
  ministores->>db_ministores: productos publicados de tiendas activas
  ministores-->>app: 200 lista del feed
```
