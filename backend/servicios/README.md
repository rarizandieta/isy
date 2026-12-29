# servicios

Microservicio del perfil **Servicios** de Isy: páginas de servicios, catálogo de servicios con su
formulario de solicitud configurable, solicitudes de los clientes (con **archivos adjuntos**) y su
ciclo de vida. Diseño y mocks: `.kiro/specs/isy-mocks` (R16–R23, `design.md` §12, `database.md` Módulo 3).

NestJS + **Drizzle ORM** + PostgreSQL (base `servicios`). Puerto interno **3003**.

## Arrancar

```bash
docker compose up --build        # desde la raíz: levanta todo, incluida esta base
```

No hay que crear nada a mano. Al arrancar, el servicio (`src/database/migrate.ts`):

1. **Crea la base `servicios` si no existe** (`init.sql` solo corre con volúmenes nuevos; esto cubre a
   quien ya tenía el proyecto levantado). Reintenta hasta 30 s mientras Postgres termina de arrancar.
2. **Aplica las migraciones pendientes** (`drizzle/*.sql`): las tablas que falten se crean solas.
3. Recién entonces empieza a aceptar tráfico. Si algo falla, el servicio no arranca.

### Cambiar el esquema (agregar o modificar tablas)

```bash
# 1. editar src/database/schema.ts
npm run db:generate              # 2. genera el SQL nuevo en ./drizzle
git add drizzle/                 # 3. SE COMMITEA: es lo que aplica cada máquina al arrancar
```

Quien haga `git pull` y arranque recibe las tablas nuevas sin hacer nada. Nunca edites una migración
ya aplicada: genera una nueva. `drizzle-kit` es solo de desarrollo; en la imagen solo viaja `drizzle-orm`.

Local sin Docker: 
pm install && npm run build && DATABASE_URL=postgres://isy:isy@localhost:5432/servicios node dist/main.js`
(las rutas son protegidas: pruébalas **a través del gateway**, ver abajo).

## Autorización: cómo se habla con el API Gateway

Este servicio **no lee el JWT ni tiene `JWT_SECRET`**. El contrato es el mismo que usa ministores:

| Quién | Qué hace |
|---|---|
| **Gateway** | Valida la firma del access token y la blocklist de Redis. En rutas **protegidas** descarta las cabeceras `x-user-id` / `x-profile-id` / `x-profile-type` que mande el cliente (anti-spoofing), inyecta las del token y quita `Authorization`. |
| **servicios** (`GatewayAuthGuard`, global) | Exige esas tres cabeceras; sin ellas responde **401**. Rutas con `@Public()` se saltan el guard. |

- Rutas del gateway (`backend/gateway/src/proxy/service-routes.ts`): `/service-pages`, `/service-templates`,
  `/service-requests` → **protegidas**; `/service-feed` y `/service-images` → **públicas**.
- Se actúa "en calidad de" el **perfil activo**: administrar páginas exige `x-profile-type: service_provider`
  (`@RequireProfileType`) y que `x-profile-id` sea el perfil dueño de la página (403 si no).
- ⚠ Como confía en las cabeceras, **su puerto no se publica al host** (ni en dev). Quien lo alcance
  directo podría falsear la identidad. En desarrollo se prueba siempre por el gateway (`http://localhost:3000`).

## API

Todas por el gateway. Errores: `{ statusCode, message, path, timestamp }`.

| Método y ruta | Quién | Qué hace |
|---|---|---|
| `GET /service-templates` | autenticado | Plantillas (Belleza, Plomería, Impresiones, Jardinería, Carwash, En blanco), categorías y unidades |
| `POST /service-pages` | `service_provider` | Crea página; con `templateId` precarga categoría, color, modalidades y servicios de ejemplo en **borrador** |
| `GET /service-pages/mine` | `service_provider` | Mis páginas, con contadores (servicios, solicitudes nuevas) |
| `GET /service-pages?providerProfileId=` | autenticado | Páginas de un proveedor (botón "Ver servicios") |
| `GET /service-pages/:id` | autenticado | Página con servicios y formularios (los borradores, solo el dueño) |
| `PATCH` / `DELETE /service-pages/:id` | dueño | Editar / borrado lógico (409 si hay solicitudes activas) |
| `POST /service-pages/:id/offerings` | dueño | Crea servicio con su formulario; `status: "published"` lo publica |
| `GET` / `PATCH` / `DELETE …/offerings/:offeringId` | ver / dueño | `PATCH` con `fields` **reemplaza el formulario conservando los ids existentes** |
| `POST /service-requests` | cualquier perfil (no el dueño) | Envía una solicitud (JSON, o multipart con archivos) |
| `GET /service-requests/mine` | autenticado | Mis solicitudes como cliente (`?group=new\|active\|closed`) |
| `GET /service-requests/received` | `service_provider` | Bandeja del proveedor (`?group=` `&pageId=`), con `counts` |
| `GET /service-requests/:id` | cliente o proveedor | Detalle: respuestas, adjuntos (metadatos), línea de tiempo y `allowedActions` |
| `POST /service-requests/:id/actions/:action` | según rol | `quote` `accept` `reject` `start` `ready` `complete` `cancel` |
| `GET /service-requests/:id/files/:fileId` | cliente o proveedor | Descarga un adjunto (`?inline=1` solo para imágenes seguras) |
| `GET /service-feed` | **público** | Servicios publicados (`limit` ≤ 50), solo datos públicos. Misma forma que `/feed` de ministores: `{items, total, limit, offset}`; cada ítem trae `page {id, name, category, accentColor, zone, logoUrl, coverUrl}` e `isFeatured` |
| `GET /service-images/:id` | **público** | Logo o portada de una página (`logoUrl` / `coverUrl` apuntan aquí). Se sirve con caché `immutable`: cada imagen nueva tiene id nuevo |

### Enviar una solicitud con archivos

`POST /service-requests` acepta dos formas:

- `application/json`: el cuerpo es el payload (sin archivos).
- `multipart/form-data`: parte **`payload`** (JSON) + **una parte por archivo, llamada como el id del campo
  de archivos** del formulario (p. ej. `12`).

```jsonc
// payload
{
  "offeringId": 5,
  "mode": "in_person",                    // obligatorio solo si la página ofrece más de una modalidad
  "scheduledAt": "2026-12-01T15:00:00Z",  // obligatorio en servicios "con cita", prohibido en los demás
  "note": "Para las 5 pm",
  "clientName": "Marta R.",               // solo informativo
  "answers": [
    { "fieldId": 11, "value": "3" },                    // número / texto / opción / "true"|"false" / YYYY-MM-DD / HH:mm
    { "fieldId": 12, "values": ["Poda", "Fertilizado"] } // opción múltiple
  ]
}
```

El **servidor** valida todo contra el formulario vigente (obligatorios, opciones, tipos) y **calcula el
estimado**: `(precio + extras de las opciones elegidas) × cantidad`. Nunca acepta uno del cliente.

### Ciclo de vida

```
pending ─quote(prov, flujo cotización)─► quoted ─accept(cliente)─► accepted ─start─► in_progress ─ready─► ready ─complete─► completed
   ├─accept(prov, cita/pedido)──────────────────────────────────────▲
   ├─reject(prov) ► rejected
   └─cancel(cliente, también desde quoted/accepted) ► cancelled
```

Rol y estado los valida una máquina de estados (`src/domain/request-state.ts`); el cambio es un
`UPDATE … WHERE status = <previo>` (dos acciones simultáneas: una gana, la otra recibe **409**).

## Cobertura de entrega

Reemplaza el texto libre `zone` (se conserva solo como dato heredado, ya no se edita desde la app).
`POST` y `PATCH /service-pages` aceptan, igual que las Mini Tiendas:

- `coverageZoneIds`: condados cubiertos **completos** (incluye los sectores que se agreguen después).
- `coverageSectorIds`: sectores cubiertos individualmente.

El catálogo (condados y sectores, con su área o punto en el mapa) lo posee **ministores**
(`GET /catalogs/coverage-zones`); servicios solo guarda los ids y los valida/resuelve por la red interna
(`MINISTORES_URL`, caché de 5 min). Reglas:

- Solo aplica con la modalidad `at_client`: sin ella la cobertura se limpia, y la que se envíe se ignora.
- En `PATCH`, `undefined` conserva; `[]` quita. Si llega solo una de las dos listas, la otra se conserva.
- Si un condado está completo, sus sectores sueltos se descartan.
- Un id que no existe en el catálogo → 400. Si ministores no responde al guardar → 503.
- La página devuelve `coverageZones[{id,name}]` y `coverageSectors[{id,zoneId,zoneName,name}]`; si ministores
  no responde al **leer**, vienen vacías (la página sigue funcionando). En el feed, `page.zone` pasa a ser el
  resumen de la cobertura (o el texto heredado si no hay).

## Logo y portada de la página

Mismo contrato que las Mini Tiendas: `POST` y `PATCH /service-pages` aceptan `logoImageBase64` y
`coverImageBase64` (data URI o base64 puro). En `PATCH`: ausente = sin cambios, 
ull` o `""` = quitar.
La respuesta trae `logoUrl` / `coverUrl` como ruta relativa (`/service-images/:id`); la app les antepone
la base del gateway.

- Formatos: JPG, PNG y WebP, máx. 3 MB. El tipo se decide por la **firma del archivo**, no por el
  `data:image/...` declarado (un SVG/HTML disfrazado de PNG da 415).
- Se guardan como BLOB en `service_page_images`. Al reemplazar o quitar una imagen se borra la anterior, y
  al eliminar la página se borran todas (no quedan huérfanas).
- A diferencia de ministores no se reprocesa con `sharp` (la app ya reescala a 1280/640 px antes de enviar).
- `main.ts` sube el límite del JSON a 12 MB (dos imágenes de 3 MB en base64).

## Adjuntos (BLOB en Postgres)

Se guardan en `service_request_files.data` (`bytea`), con nombre, MIME, tamaño y SHA-256. Nunca se
seleccionan en listados, solo al descargar. Antes de aceptar un archivo se valida:

- **Extensión permitida**: pdf, png, jpg/jpeg, gif, webp, heic/heif, txt, csv, doc/docx, xls/xlsx, ppt/pptx, odt/ods (sin ejecutables, scripts ni SVG/HTML).
- **Firma real del contenido** (magic bytes) coherente con la extensión; el MIME lo decide el servidor, no el cliente.
- Campos tipo `photo` solo aceptan imágenes. Tamaño y cantidad según los límites de abajo.
- Descarga: privada (solo cliente y proveedor de esa solicitud), `attachment`, 
osniff`, CSP `sandbox`, 
o-store`.

> BLOB en la base es sencillo y transaccional (un backup lo incluye todo) pero infla Postgres y la
> memoria por solicitud. Para volúmenes grandes conviene migrar a almacenamiento de objetos (S3/MinIO)
> guardando solo la clave; el contrato de la API no cambiaría.

## Variables de entorno

| Variable | Defecto | Descripción |
|---|---|---|
| `DATABASE_URL` | — (obligatoria) | `postgres://usuario:clave@host:5432/servicios` |
| `PORT` | `3003` | Puerto interno |
| `MAX_FILE_BYTES` | `10485760` (10 MB) | Máximo por archivo |
| `MAX_FILES_PER_REQUEST` | `8` | Máximo de archivos por solicitud |
| `MAX_REQUEST_BYTES` | `26214400` (25 MB) | Máximo sumado de adjuntos por solicitud |
| `MIGRATIONS_DIR` | `./drizzle` | Carpeta de migraciones (rara vez se toca) |

Si subes los límites, sube también `client_max_body_size` en `infra/nginx/nginx.conf` (hoy 30 MB).

## Decisiones a tener presentes

- **Una página por perfil.** Igual que ministores (una tienda por perfil vendedor): índice único parcial
  `service_pages_provider_profile_unique` (las borradas no cuentan) y 409 si se intenta una segunda. Otro
  negocio = otro perfil: identity permite N perfiles `service_provider` por usuario, con nombre único.
- **Dueño = perfil activo.** Para administrar una página hay que tener activo su perfil de servicios.
- **Borrado lógico** de páginas y servicios; las solicitudes guardan una copia (nombre, unidad, flujo) y
  siguen siendo legibles.
- **`client_name` lo manda el cliente** (identity no lo propaga en las cabeceras): es solo informativo.
  La identidad real es `client_user_id`, que viene del gateway.
- Sin límite de solicitudes por usuario ni escaneo antivirus de adjuntos (pendientes si se publica).

## Estructura

```
src/
  main.ts                    # migra y arranca (ValidationPipe estricto, filtro de errores)
  common/                    # GatewayAuthGuard, actor (x-* del gateway), filtro de errores
  database/                  # schema.ts (Drizzle), migrate.ts (crea BD + migra), módulo
  domain/                    # reglas puras: estimado, máquina de estados, adjuntos, formulario
  catalog/                   # páginas, servicios + formulario, plantillas
  requests/                  # solicitudes, adjuntos, acciones
  feed/                      # feed público
drizzle/                     # migraciones SQL (se commitean)
```
