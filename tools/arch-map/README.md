# arch-map — Mapa visual de la arquitectura de Isy

Lee el repositorio y genera un mapa interactivo de cómo se orquesta la plataforma:
contenedores, quién habla con quién, rutas del gateway, endpoints, tablas y flujos.
**No hay nada que dibujar a mano**: si el código cambia, se regenera.

## Uso

```bash
cd tools/arch-map
npm install        # una sola vez (única dependencia: yaml)
npm run build      # genera docs/arquitectura/
npm run open       # genera y abre index.html en el navegador
npm run check      # falla (exit 1) si el mapa guardado está desactualizado
npm run smoke      # abre el visor en Edge/Chrome headless, hace clic en todo y falla si hay errores
```

Salida en `docs/arquitectura/`:

| Archivo | Para qué |
|---|---|
| `index.html` | Visor interactivo autocontenido (se abre con doble clic, sin servidor) |
| `architecture.md` | Misma información en Mermaid (se ve en GitHub y en el preview del IDE) |
| `architecture.json` | Modelo completo, por si otra herramienta lo quiere consumir |

## Qué muestra

- **Sistema:** grafo de contenedores (app → nginx → gateway → servicios → bases / Redis).
  Clic en un nodo o conexión para ver puertos, variables (secretos ocultos), endpoints,
  tablas y quién lo usa. Rueda para zoom, arrastrar para moverse. La línea dorada
  identity → gateway es la confianza por secreto JWT compartido (no es una llamada de red).
- **Por dentro:** la estructura interna de cada servicio: controllers → casos de uso →
  puertos → adaptadores → tablas / Redis / librerías, con las operaciones **C/R/U/D** que cada
  clase hace sobre cada tabla. Para el gateway muestra el pipeline de middlewares. Con
  "Unir puerto + implementación" cada contrato se ve junto a su adaptador.
- **Seguridad y tokens:** quién firma y quién valida el JWT, claims, contrato de cabeceras
  `x-*`, blocklist de Redis y **hallazgos automáticos** (p. ej. un guard que no consulta la blocklist).
- **Datos:** **diagrama ER** reconstruido del código (flechas FK, selección con detalle y
  "código que toca esta tabla"), vista "Todas" con referencias lógicas entre bases, y la
  vista clásica de tablas y columnas.
- **API y rutas:** pipeline del gateway, tabla de rutas (público / JWT) y los endpoints
  reales con su ruta pública (`/api/...`), filtrables.
- **Flujos:** diagramas de secuencia (login, JWT, petición protegida, refresh, logout…).

## De dónde sale cada cosa

| Información | Fuente |
|---|---|
| Contenedores, puertos, env, `depends_on`, volúmenes | `docker-compose.yml` + `docker-compose.override.yml` (lo del override se marca *solo desarrollo*) |
| Qué entra por el borde | `infra/nginx/nginx.conf` |
| Prefijos, destino y si exigen JWT | `backend/gateway/src/proxy/service-routes.ts` |
| Pasos del pipeline del gateway | comentarios numerados `// 1) …` de `backend/gateway/src/main.ts` |
| Endpoints y guards | `*.controller.ts` de cada servicio (+ `useStaticAssets`) |
| Tablas Drizzle (identity) | `src/database/schema.ts` |
| Tablas TypeORM (ministores, media) | migraciones `src/database/migrations/<db>/` (solo el `up`) |
| Qué base usa cada servicio | variables `*DATABASE_URL` del compose |
| Uso de Redis | archivos que importan `ioredis`: prefijos de clave y operaciones |
| Clases, inyección y módulos | `*.ts` de cada servicio: `@Controller/@Injectable`, parámetros del constructor, `@Module({ providers: [{ provide, useClass }] })` |
| Operaciones C/R/U/D por tabla | Drizzle: `insert/select/update/delete(tabla)`; TypeORM: métodos de cada `@InjectRepository` |
| Claims y cabeceras | `AccessTokenClaims` (identity), `AccessClaims` y `create-service-proxies.ts` (gateway), `@Headers('x-…')` |

## Lo que no se puede inferir: `curated.json`

Los **flujos** y las **referencias lógicas entre bases** (sin FK) se escriben a mano en
`curated.json`. El generador los **valida contra el código** y avisa si algo quedó
obsoleto (un endpoint que ya no existe, una columna renombrada, un nodo desaparecido).

## Avisos que detecta

- Un endpoint que lee `x-profile-id` pero cuya ruta del gateway es pública (el gateway nunca inyectaría la cabecera).
- Un guard del servicio que valida el JWT sin consultar la blocklist en rutas que el gateway deja públicas.
- Endpoints no cubiertos por ninguna ruta del gateway, o prefijos del gateway sin endpoints.
- FK a tablas inexistentes, entidades TypeORM sin tabla en migraciones.
- Flujos o referencias de `curated.json` que apuntan a algo que ya no existe.

## Agregar un servicio nuevo

Si sigue las convenciones actuales (servicio en `backend/<nombre>`, entrada en
`docker-compose.yml`, ruta en `service-routes.ts`, `*DATABASE_URL`), aparece solo al
correr `npm run build`. Para que salga en un flujo, agrégalo a `curated.json`.

## Límites

Es análisis estático por patrones (regex), no ejecuta el código. Si cambian las
convenciones (otro ORM, otro formato de rutas), hay que ajustar el colector
correspondiente en `src/collectors/`.

- Las operaciones C/R/U/D son por **clase**, no por endpoint: dice qué tablas toca
  `MinistoresService`, no cuál de sus métodos toca cuál. Con `createQueryBuilder` se
  asume lectura salvo que la cadena llame a `.insert()/.update()/.delete()`.
- La app Flutter (`mobile/`) aparece como un nodo; su estructura interna no se analiza.
- Los flujos de `curated.json` se validan, pero se escriben a mano.
