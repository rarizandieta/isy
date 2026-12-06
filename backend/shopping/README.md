# shopping — Compras (comprador y pedidos)

Microservicio NestJS + Drizzle (Node 24, puerto **3004**, base `shopping`). Direcciones de entrega
del comprador, carritos (uno por tienda) y pedidos con su ciclo de vida. Sigue el mismo patrón que
`servicios`.

## Arrancar

```powershell
docker compose up -d --build shopping gateway
```

Al arrancar **crea la base `shopping` si no existe y aplica sus migraciones** (`drizzle/`). No
depende de `infra/postgres/init.sql`.

### Cambiar el esquema

1. Edita `src/database/schema.ts`.
2. `npm run db:generate` (genera el SQL nuevo en `drizzle/`).
3. Reconstruye el contenedor: la migración se aplica sola al arrancar.

## Autorización: cómo se habla con el API Gateway

- El gateway valida el JWT e inyecta `x-user-id`, `x-profile-id` y `x-profile-type`; descarta las
  que mande el cliente y quita `Authorization`. Este servicio **no lee el token**: si faltan esas
  cabeceras responde 401 (`common/gateway-auth.guard.ts`).
- Por eso su puerto **no se publica al host** (ni en dev): siempre se entra por el gateway.
- Rutas en el gateway (`/addresses`, `/carts`, `/orders`): **todas protegidas**.
- **Comprador** (`x-profile-type = buyer`): direcciones, carritos, checkout y "mis pedidos".
  Todo es del **usuario** (`x-user-id`); lo ajeno responde 404.
- **Vendedor** (`x-profile-type = seller`): pedidos de su tienda (`orders.seller_profile_id` = perfil
  activo, que se guarda al comprar).
- La identidad **nunca** sale del body (`userId`, precios, etc. en el body → 400 por whitelist).

## Precios, stock y tienda: la fuente es ministores

`catalog/ministores.client.ts` consulta a ministores **por la red interna**
(`MINISTORES_URL`, sin pasar por el gateway):

- `GET /stores/:id` → dueño, estado, si está abierta, opciones de entrega y pago.
- `GET /stores/:id/products/:productId` → precio, oferta, estado y stock.

La app solo manda **qué** y **cuánto**. Al agregar al carrito se guarda el precio vigente (la oferta
si es menor al precio) y **al pagar se vuelve a verificar todo**. Si ministores no responde: 503 (no
se vende "a ciegas").

## API

| Ruta | Rol | Qué hace |
|---|---|---|
| `GET /addresses` | comprador | Mis direcciones (predeterminada primero) |
| `POST /addresses` | comprador | Crea (la primera queda predeterminada; máx. 20) |
| `GET / PATCH / DELETE /addresses/:id` | comprador | Ver, editar, borrar (si era la predeterminada, pasa a otra) |
| `POST /addresses/:id/default` | comprador | Marcar predeterminada |
| `GET /carts` | comprador | Carritos activos con productos y subtotal |
| `POST /carts/items` | comprador | `{storeId, productId, quantity}`: agrega o suma (crea el carrito de esa tienda) |
| `GET /carts/:cartId` | comprador | Un carrito |
| `PATCH /carts/:cartId/items/:itemId` | comprador | `{quantity}` (cantidad final, 1–999) |
| `DELETE /carts/:cartId/items/:itemId` | comprador | Quita; si era el último, borra el carrito |
| `DELETE /carts/:cartId` | comprador | Vacía y borra el carrito |
| `POST /orders` | comprador | **Checkout** de un carrito (ver abajo) |
| `GET /orders/mine?group=active\|completed\|cancelled&limit&offset` | comprador | Mis pedidos + `counts` |
| `GET /orders/received?group&limit&offset` | vendedor | Pedidos de mi tienda + `counts` |
| `GET /orders/:id` | comprador o vendedor del pedido | Detalle con `history`, `role` y `allowedActions` |
| `POST /orders/:id/actions/:action` | según la acción | `{note?, reference?}` |

### Checkout (`POST /orders`)

```json
{ "cartId": 7, "fulfillmentType": "delivery", "paymentMethod": "transfer",
  "addressId": 3, "notes": "Tocar timbre", "paymentReference": "TRX-778899", "expectedTotal": 215 }
```

- Verifica: tienda **activa y abierta**, que ofrezca esa **entrega** y ese **pago**, la **dirección**
  (obligatoria salvo `pickup`, y del mismo usuario) y cada producto **publicado y con existencias**.
- Recalcula con los precios vigentes. Si `expectedTotal` (lo que el comprador ve) no coincide,
  responde **409** con el total real y deja el carrito con los precios actualizados.
- Tarifa de envío la pone el servidor: `pickup` 0, `delivery` `DELIVERY_FEE`, `shipping` `SHIPPING_FEE`.
- Una sola transacción con el carrito bloqueado (`FOR UPDATE`): dos "pagar" simultáneos crean **un**
  pedido. Cabecera opcional `Idempotency-Key` (8–80): un reintento devuelve el mismo pedido.
- Guarda **fotos** de la tienda, productos y dirección: editar algo después no cambia el pedido.
- Número de pedido `ISY-AAAAMMDD-000123` (fecha de Guatemala + id).

### Ciclo de vida (`domain/order-state.ts`)

| Acción | Rol | Desde | Hacia |
|---|---|---|---|
| `pay` (exige `reference`) | comprador | pending_payment (no efectivo) | payment_submitted |
| `cancel` | comprador | pending_payment, payment_submitted | cancelled |
| `verify_payment` | vendedor | payment_submitted | payment_verified |
| `confirm` | vendedor | payment_verified · pending_payment (solo efectivo) | confirmed |
| `reject` (exige `note`) | vendedor | pending_payment, payment_submitted, payment_verified | rejected |
| `cancel` (exige `note`) | vendedor | payment_verified, confirmed, preparing | cancelled |
| `prepare` | vendedor | confirmed | preparing |
| `ready` | vendedor | preparing (recoger) | ready_for_pickup |
| `dispatch` | vendedor | preparing (entrega / envío) | out_for_delivery / shipped |
| `deliver` | vendedor | ready_for_pickup, out_for_delivery, shipped | delivered |

Rol equivocado → 403; estado inválido → 409; si otro lo cambió a la vez → 409.

## Variables de entorno

| Variable | Por defecto | |
|---|---|---|
| `PORT` | 3004 | |
| `DATABASE_URL` | — | obligatoria |
| `MINISTORES_URL` | `http://ministores:3002` | red interna |
| `DELIVERY_FEE` | 15.00 | quetzales |
| `SHIPPING_FEE` | 30.00 | quetzales |

## Decisiones a tener presentes

- **Del usuario, no del perfil.** Direcciones, carritos y pedidos son de la cuenta; comprar exige el
  perfil comprador activo (`buyer_profile_id` se guarda como dato informativo).
- **Stock** de ministores es un estado (`available` / `sold_out` / `made_to_order`), no cantidades:
  no se descuenta inventario al vender.
- **Pagos**: no hay pasarela. El comprador informa una referencia y el vendedor la verifica; en
  efectivo el vendedor confirma directo (se cobra al entregar).
- No se puede detectar que alguien compre en su propia tienda (ministores solo guarda el perfil
  vendedor, no el usuario); queda pendiente.
- Respecto a la rama original (`feature/shopping-service`, TypeORM): se rehízo con Drizzle,
  identidad del gateway, precios desde ministores y transacciones; se quitaron `audit_logs` y
  `order_payments` (el historial vive en `order_events` y la referencia en el pedido).

## Estructura

```
src/
  main.ts · app.module.ts · shopping.module.ts · health.controller.ts
  common/      guard del gateway, actor, pipe de ids, filtro de errores
  config/      validación del entorno
  database/    schema (Drizzle), módulo, migrador
  domain/      dinero (centavos) y máquina de estados del pedido
  catalog/     cliente de ministores
  addresses/ · carts/ · orders/   controller + service + DTOs + vistas
drizzle/       migraciones SQL generadas
```
