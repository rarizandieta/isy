# Isy

Marketplace de comunidad: perfiles anidados (comprador, vendedor, servicios), mini tiendas,
páginas de servicios y compras. App Flutter + microservicios NestJS. Responder en español.

## Carpetas
- `mobile/`: la app real (Flutter).
- `backend/`: microservicios; cada uno es un proyecto npm independiente.
- `isy_mocks/`: prototipo de UI. Solo referencia visual; no se modifica salvo que se pida.
- `.kiro/specs/`: requisitos, diseño y seguimiento de tareas.
- `docs/arquitectura/`: generado por `tools/arch-map`. No editar a mano.

## Arranque en desarrollo
```bash
docker compose up -d gateway adminer        # backend completo, sin nginx (requiere certificados)
cd mobile && flutter run -d chrome --web-port 5050
```
- Gateway: http://localhost:3000/health. Adminer: http://localhost:8080 (`isy`/`isy`).
- Mapas (Google Maps): copiar `mobile/env.example.json` a `mobile/env.json` (no versionado), poner la clave y
  añadir `--dart-define-from-file=env.json` a `flutter run`. Sin clave, web e iOS muestran un aviso en vez del mapa.
- El puerto 5000 lo ocupa AirPlay en macOS.
- Aplicar cambios de un servicio: `docker compose up -d --build <servicio>`.
- Nunca usar `docker compose down -v` sin permiso: borra la base de datos y las imágenes subidas.

## Backend
La app entra siempre por el gateway, que valida el JWT e inyecta `x-user-id`, `x-profile-id` y
`x-profile-type`. Rutas públicas y protegidas: `backend/gateway/src/proxy/service-routes.ts`.

| Servicio | Puerto | Datos | Organización de `src/` |
|---|---|---|---|
| gateway | 3000 | Redis | `proxy/`, `security/` |
| identity | 3001 | Drizzle | por capas en `auth/`: domain, application, infrastructure, presentation |
| ministores | 3002 | TypeORM | por capas en `modules/{ministores,media}/`: domain, application, infrastructure, interfaces |
| servicios | 3003 | Drizzle | por funcionalidad: `catalog/`, `feed/`, `requests/` |
| shopping | 3004 | Drizzle | por funcionalidad: `addresses/`, `carts/`, `orders/` |

- Lo desarrollan dos personas con estilos distintos: seguir el estilo del servicio que se toca, sin unificarlos.
- Una base por servicio, sin FK entre bases. `shopping` consulta precios y stock a `ministores` por HTTP.
- Un prefijo de ruta nuevo también se registra en `service-routes.ts`.
- Por servicio: `npm test`, `npm run lint`, `npm run build`. Drizzle: `npm run db:generate` tras cambiar el esquema.

### Migraciones de ministores
Como los servicios con Drizzle, `ministores` aplica las migraciones pendientes al arrancar, antes de
aceptar peticiones (`migrationsRun` en `src/app.module.ts`, una conexión por base: `ministores` y `media`).
- Rutas en `src/database/migration-paths.ts`: sirven para `.ts` en local y `.js` en Docker. Las usan la app
  y los data sources de `npm run migration:run:{ministores,media}`.
- Migración nueva: crearla en `src/database/migrations/{ministores,media}/`; no hay que registrarla.
- `synchronize` se queda en `false`. A diferencia de Drizzle, no crea la base si falta (lo hace `init.sql`).
- Datos base: `backend/ministores/sql/dev-seed.sql`.

## App (`mobile/lib`)
- `ui/<área>/`: vistas (`*_view.dart`) y view models (`*_view_model.dart`, `ChangeNotifier` + `provider`).
- `data/services/`: llamadas HTTP. `data/repositories/`: interfaz + `*_impl.dart`, devuelven `Result`.
- `domain/models/`: modelos. `core/`: configuración, tema y errores.
- Comprobar con `flutter analyze` y `flutter test`.

## Qué leer según la tarea
Los specs son largos: buscar el requisito o la sección con grep y leer solo esa parte.
- Funcionalidad y pantallas: `.kiro/specs/isy-mocks/` (`requirements.md`, `design.md`); tablas en `database.md`.
- Gateway, seguridad e infraestructura: `.kiro/specs/backend-architecture/`.
- Endpoints y tablas existentes: `docs/arquitectura/architecture.md`, también con grep.
- No leer `architecture.json`, `docs/arquitectura/index.html`, `package-lock.json` ni `drizzle/meta/`.

Al terminar una funcionalidad, actualizar el `tasks.md` del spec correspondiente.
