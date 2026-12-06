# Diseño de base de datos — Isy (PostgreSQL)

Ingeniería inversa de los mocks, **módulo por módulo**, para una BD **relacional
(PostgreSQL 14+)**. Este documento es de diseño: muestra qué tablas salen de cada pantalla,
su estructura y cómo se relacionan (sin scripts de creación).

> **Convenciones**
> - Llaves primarias `serial` (entero autoincrementable; una secuencia por tabla `<tabla>_id_seq`).
> - Fechas en `timestamptz` (UTC).
> - **Auditoría en TODAS las tablas:** `created_at`, `created_by`, `updated_at`, `updated_by`.
>   Los `*_at` son `timestamptz`; los `*_by` son `integer → users(id)` (nulos si la acción la hace el sistema).
> - Correos como `citext` (sin distinción de mayúsculas).
> - Secretos (contraseñas, códigos OTP, tokens) se guardan **hasheados**, nunca en claro.
> - Leyenda de llaves: **PK** primaria · **FK** foránea · **U** única · **IX** índice.

---

## Módulo 1 — Usuarios y Autenticación

Derivado de las pantallas **Registro**, **Verificación OTP** y **Login**.

### 1.1 De dónde sale cada tabla

| Pantalla | Tabla(s) que origina |
|---|---|
| Registro tradicional | `users` + `auth_identities` (contraseña) |
| Botones SSO (Apple / Google) | `auth_identities` (identidad externa) |
| Verificación OTP | `email_verification_codes` |
| Login | `user_sessions` (+ lectura de `users`/`auth_identities`) |
| ¿Olvidaste tu contraseña? | `password_reset_tokens` |

**Idea central:** la *cuenta* (`users`) se separa de la *forma de entrar*
(`auth_identities`). Así una misma persona puede tener contraseña **y** Apple **y** Google
sobre la misma cuenta, y agregar proveedores sin tocar `users`. Quien entra solo con SSO no
tiene contraseña (sin columnas vacías en `users`).

### 1.2 Diagrama entidad-relación

```mermaid
erDiagram
    users ||--o{ auth_identities          : "métodos de acceso"
    users ||--o{ email_verification_codes : "códigos OTP"
    users ||--o{ password_reset_tokens    : "reseteos de clave"
    users ||--o{ user_sessions            : "sesiones activas"
    users ||--o{ user_roles               : "tiene roles"
    roles ||--o{ user_roles               : "asignado a"

    users {
        serial      id PK
        varchar     full_name
        citext      email "U"
        user_status status
        timestamptz email_verified_at
        timestamptz last_login_at
    }
    auth_identities {
        serial        id PK
        integer       user_id FK
        auth_provider provider
        varchar       provider_uid
        text          password_hash
        citext        email
    }
    email_verification_codes {
        serial      id PK
        integer     user_id FK
        text        code_hash
        citext      destination
        smallint    attempts
        timestamptz expires_at
        timestamptz consumed_at
    }
    password_reset_tokens {
        serial      id PK
        integer     user_id FK
        text        token_hash
        timestamptz expires_at
        timestamptz consumed_at
    }
    user_sessions {
        serial      id PK
        integer     user_id FK
        text        refresh_token_hash
        timestamptz expires_at
        timestamptz revoked_at
    }
    roles {
        serial  id PK
        varchar code UK
        varchar name
    }
    user_roles {
        serial  id PK
        integer user_id FK
        integer role_id FK
    }
```

### 1.3 Estructura de las tablas

> Las 4 columnas de **auditoría** (`created_at`, `created_by`, `updated_at`, `updated_by`)
> aparecen al final de cada tabla. El diagrama ER de arriba las omite por legibilidad.

#### `users` — cuenta raíz (la persona)
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | Identificador de la cuenta |
| full_name | varchar(120) | | no | Campo **Nombre** del registro |
| email | citext | U | no | Campo **Correo**; único, sin distinción de mayúsculas |
| avatar_url | text | | sí | Avatar opcional |
| status | enum `user_status` | | no | `pending_verification` → `active` tras OTP |
| email_verified_at | timestamptz | | sí | Momento en que se verificó el correo |
| last_login_at | timestamptz | | sí | Se actualiza en cada login |
| created_at | timestamptz | | no | Fecha de creación |
| created_by | integer | FK→`users` | sí | Quién creó el registro |
| updated_at | timestamptz | | no | Fecha de última modificación |
| updated_by | integer | FK→`users` | sí | Quién modificó por última vez |

> `user_status`: `pending_verification` · `active` · `suspended` · `deleted`
> Futuro (módulo Perfiles): `last_active_profile_id → profiles(id)` para recordar el último
> perfil activo al iniciar sesión.

#### `auth_identities` — métodos de acceso (contraseña + SSO)
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| user_id | integer | FK→`users`, IX | no | Dueño de la identidad (borrado en cascada) |
| provider | enum `auth_provider` | U(user_id,provider) | no | `password` · `google` · `apple` |
| provider_uid | varchar(255) | U(provider,provider_uid) | sí | `sub`/ID del proveedor SSO; **null** en contraseña |
| password_hash | text | | sí | bcrypt/argon2; **solo** en `password` |
| email | citext | | sí | Correo que devuelve el proveedor |
| created_at | timestamptz | | no | Fecha de creación |
| created_by | integer | FK→`users` | sí | Quién creó el registro |
| updated_at | timestamptz | | no | Fecha de última modificación |
| updated_by | integer | FK→`users` | sí | Quién modificó por última vez |

> **Reglas:** máx. un método por proveedor por usuario (`U(user_id, provider)`); una identidad
> SSO no se comparte entre cuentas (`U(provider, provider_uid)`). Una fila `password` lleva
> `password_hash` y `provider_uid` nulo; una fila SSO lleva `provider_uid` y `password_hash` nulo.

#### `email_verification_codes` — códigos OTP (pantalla de verificación)
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| user_id | integer | FK→`users`, IX | no | A quién pertenece el código |
| purpose | enum `verification_purpose` | | no | `signup` (default), `login`, `email_change` |
| code_hash | text | | no | **Hash** del código de 6 dígitos (nunca en claro) |
| destination | citext | | no | Correo al que se envió |
| attempts | smallint | | no | Intentos fallidos (default 0) |
| max_attempts | smallint | | no | Tope de intentos (default 5) |
| expires_at | timestamptz | | no | **created_at + 15 min** (es el contador de la UI) |
| consumed_at | timestamptz | | sí | Al verificar o al invalidar por reenvío |
| created_at | timestamptz | | no | Fecha de creación |
| created_by | integer | FK→`users` | sí | Quién creó el registro |
| updated_at | timestamptz | | no | Fecha de última modificación |
| updated_by | integer | FK→`users` | sí | Quién modificó por última vez |

> **Un solo código vivo** por `user_id`+`purpose` (índice único parcial sobre
> `consumed_at IS NULL`): al **solicitar de nuevo**, el código anterior se marca consumido y se
> inserta uno nuevo (reinicia los 15 min).

#### `password_reset_tokens` — recuperación de contraseña
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| user_id | integer | FK→`users`, IX | no | |
| token_hash | text | U | no | Hash del token enviado por correo |
| expires_at | timestamptz | | no | Vigencia corta (p. ej. 1 h) |
| consumed_at | timestamptz | | sí | Al usarse |
| created_at | timestamptz | | no | Fecha de creación |
| created_by | integer | FK→`users` | sí | Quién creó el registro |
| updated_at | timestamptz | | no | Fecha de última modificación |
| updated_by | integer | FK→`users` | sí | Quién modificó por última vez |

#### `user_sessions` — sesiones / "seguir conectado"
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| user_id | integer | FK→`users`, IX | no | |
| refresh_token_hash | text | U | no | Hash del refresh token |
| user_agent | text | | sí | Dispositivo/navegador |
| ip_address | inet | | sí | IP de origen |
| last_used_at | timestamptz | | sí | Último uso |
| expires_at | timestamptz | | no | Caducidad (p. ej. 30 días) |
| revoked_at | timestamptz | | sí | Cierre de sesión / revocación |
| created_at | timestamptz | | no | Fecha de creación |
| created_by | integer | FK→`users` | sí | Quién creó el registro |
| updated_at | timestamptz | | no | Fecha de última modificación |
| updated_by | integer | FK→`users` | sí | Quién modificó por última vez |

#### `roles` — catálogo de roles de plataforma
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| code | varchar(32) | U | no | `admin` · `buyer` · `seller` · `service_provider` |
| name | varchar(60) | | no | Nombre legible |
| description | text | | sí | |
| created_at/by, updated_at/by | — | | | Auditoría |

> Catálogo sembrado con 4 roles.

#### `user_roles` — roles por usuario (N:M)
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| user_id | integer | FK→`users`, IX | no | ON DELETE CASCADE |
| role_id | integer | FK→`roles`, IX | no | |
| created_at/by, updated_at/by | — | | | Auditoría (`created_by` = quién asignó el rol) |

> `U(user_id, role_id)`: un rol no se repite por usuario. **Roles vs Perfiles:** el rol es la
> *capacidad/autorización* (incluye `admin`, sin perfil); el perfil es la *instancia* del
> marketplace. Al registrarse el usuario nace con el rol `buyer`; al crear un perfil
> vendedor/servicios se agrega `seller`/`service_provider`; `admin` se otorga manualmente.

### 1.4 Mapeo pantalla → columna

**Registro**
| Campo UI | Destino |
|---|---|
| Nombre | `users.full_name` |
| Correo | `users.email` |
| Contraseña | `auth_identities.password_hash` (provider = `password`) |
| Confirmar contraseña | no se persiste (validación de cliente) |
| Continuar con Apple | `auth_identities(provider='apple', provider_uid, email)` |
| Continuar con Google | `auth_identities(provider='google', provider_uid, email)` |
| Rol por defecto (al registrarse) | `user_roles` → rol `buyer` |

**Verificación OTP**
| Elemento UI | Destino |
|---|---|
| Código de 6 dígitos | `email_verification_codes.code_hash` |
| Correo destino | `email_verification_codes.destination` |
| Contador 15:00 | `email_verification_codes.expires_at` |
| Verificar OK | `users.email_verified_at`, `users.status='active'`, `consumed_at` |
| Intentos | `email_verification_codes.attempts` |
| Solicitar de nuevo | nueva fila (invalida la anterior) |

**Login**
| Elemento UI | Destino |
|---|---|
| Correo + contraseña | lee `users` por email; verifica hash en `auth_identities` |
| Entrada exitosa | `users.last_login_at` + nueva fila en `user_sessions` |
| Apple / Google | lee `auth_identities(provider, provider_uid)` |
| ¿Olvidaste tu contraseña? | `password_reset_tokens` |

### 1.5 Flujos (descriptivos)

**Registro + OTP**
1. Se crea la cuenta en `users` con `status = pending_verification`.
2. Se crea su identidad de contraseña en `auth_identities`.
3. Se genera un OTP, se guarda su hash en `email_verification_codes` (vence en 15 min) y se
   envía por correo.
4. El usuario ingresa el código: se valida contra el hash si no expiró y no superó intentos.
   Al acertar → se marca `consumed_at`, y la cuenta pasa a `active` con `email_verified_at`.
5. **Reenviar:** se consume el código anterior y se inserta uno nuevo (contador a 15:00).

**SSO (Apple/Google)**
- Se busca la identidad por `(provider, provider_uid)`. Si existe → login. Si no → se crea
  `users` (ya verificado, porque el proveedor validó el correo) + la identidad SSO.

**Login con contraseña**
- Se busca `users` por correo y se verifica el hash de la identidad `password`. Al acertar se
  actualiza `last_login_at` y se abre una sesión en `user_sessions`.

### 1.6 Política de sesión y tokens (access vs refresh)

**El access token NO se almacena en la base.** Es de vida corta (15–60 min) y stateless
(JWT firmado): el backend lo valida por **firma**, sin consultar la BD. Persistirlo añadiría
E/S por request y superficie de ataque sin beneficio. Por eso `user_sessions` guarda **solo el
hash del refresh token** — y así debe ser.

**¿Dónde vive cada token?**

| Token | Vigencia típica | Dónde se guarda (cliente) | Qué guarda el servidor |
|---|---|---|---|
| Access token | 15–60 min | memoria (o secure storage) | **nada** (se valida por firma) |
| Refresh token | 30–60 días (deslizante) + tope absoluto | secure storage del SO (Keychain/Keystore) | **solo el hash** en `user_sessions` |

**Ciclo de vida**
1. Login/registro → el servidor emite access + refresh; guarda el **hash** del refresh en
   `user_sessions` (con `expires_at`, `last_used_at`).
2. El access caduca → el cliente pide refresco con su refresh token → nuevo par de tokens
   (**refresco silencioso**, el usuario no ve login).
3. **Rotación:** en cada refresco se reemplaza el `refresh_token_hash` y se actualiza
   `last_used_at` (vigencia deslizante). Presentar un refresh viejo = posible robo → se
   marca `revoked_at` de la sesión.
4. **Cerrar sesión / revocar** (incluye "cerrar en todos los dispositivos", cambio de
   contraseña): se setea `revoked_at`.

**Revocación del access token:** como no se guarda, se "mata" dejándolo caducar (por eso es
corto). Si se necesitara revocación inmediata, se usaría una lista de bloqueo por `jti`
(id del token) — pero aun así **no** se almacena el token completo.

> Nota: para detección de reuso más robusta se puede agregar a futuro un `session_family_id`
> que agrupe los refresh tokens rotados de una misma sesión. No es necesario para el MVP.

### 1.7 Pendiente para próximos módulos
- **Perfiles** (`profiles`: comprador/vendedor/servicios con `user_id`) y luego
  `users.last_active_profile_id`.
- **Publicaciones, reacciones, comentarios, chat y follows** en iteraciones siguientes.


---

> **Mini Tiendas** — módulo de BD (vitrina del perfil vendedor). Vista navegable en
> `db-mini-tiendas.html`. Todas las tablas llevan auditoría (`created_at`, `created_by`,
> `updated_at`, `updated_by`).

## Módulo 2 — Mini Tiendas

Vitrina del **perfil vendedor**. Se relaciona con `profiles` mediante
`mini_stores.seller_profile_id → profiles.id` (la tabla `profiles` es del módulo **Perfiles**,
aún por detallar; aquí documentamos únicamente la relación).

### Relación con `profiles`
```
profiles (perfil vendedor)  1 ──── 0..1  mini_stores
mini_stores                 1 ──── *     store_sections
mini_stores                 1 ──── *     store_products
store_sections              1 ──── *     store_products   (section_id, opcional)
```

#### `mini_stores`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| seller_profile_id | integer | FK→`profiles`, U | no | Una tienda **viva** por perfil vendedor (índice único parcial `uq_mini_stores_seller_profile_live`, `WHERE deleted_at IS NULL`); otro negocio = otro perfil |
| name | varchar(80) | | no | |
| tagline | varchar(120) | | sí | Eslogan |
| description | text | | sí | |
| category | varchar(60) | | no | Giro |
| cover_url | text | | sí | Foto de portada (banner; "biografía") |
| logo_url | text | | sí | Foto de perfil (logo de la tienda) |
| accent_color | char(7) | | no | Hex, ej. `#EF6C00` |
| is_open | bool | | no | Abierto/cerrado (default true) |
| schedule | varchar(120) | | sí | Horario |
| zone | varchar(120) | | sí | Zona/cobertura |
| delivery_options | delivery_option[] | | no | Arreglo (pickup/delivery/shipping) |
| payment_methods | payment_method[] | | no | Arreglo (cash/transfer/card) |

> delivery/payments como arrays de enum (alternativa: tablas puente). + auditoría.

#### `store_sections`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| store_id | integer | FK→`mini_stores`, IX | no | ON DELETE CASCADE |
| name | varchar(60) | | no | Ej. "Del día", "Bebidas" |
| position | int | | no | Orden en la vitrina (reordenable) |

> + auditoría.

#### `store_products`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| store_id | integer | FK→`mini_stores`, IX | no | ON DELETE CASCADE |
| section_id | integer | FK→`store_sections` | sí | ON DELETE SET NULL |
| name | varchar(100) | | no | |
| description | text | | sí | |
| price | numeric(12,2) | | no | |
| offer_price | numeric(12,2) | | sí | CHECK < price |
| unit | varchar(24) | | no | pieza, kg, docena, manojo… |
| image_url | text | | sí | |
| stock | enum `stock_status` | | no | available / sold_out / made_to_order |
| is_featured | bool | | no | Destacado (default false) |
| status | enum `product_status` | | no | Borrador o Publicado; publicado aparece también en el Feed de publicaciones (default `draft`) |
| published_at | timestamptz | | sí | Momento en que se publicó |
| tags | text[] | | sí | Etiquetas (alternativa: tabla puente) |

> + auditoría.

---

### Enumerados (Mini Tiendas)
`stock_status` (available, sold_out, made_to_order) · `delivery_option` (pickup, delivery,
shipping) · `payment_method` (cash, transfer, card) · `product_status` (draft, published).

---

## Módulo 3 — Servicios

Página y solicitudes del **perfil servicios**. Diseñado para ser **genérico**: el formulario
de cada servicio se define como **datos** (`service_request_fields`), no como columnas, de
modo que un giro nuevo no requiere cambios de esquema.

### Relaciones
```
profiles (perfil servicios) 1 ──── 0..1  service_pages
service_pages               1 ──── *     service_offerings
service_offerings           1 ──── *     service_request_fields      (formulario configurable)
service_offerings           1 ──── *     service_requests
service_requests            1 ──── *     service_request_answers     (snapshot de respuestas)
service_request_answers     1 ──── *     service_request_files       (adjuntos)
service_requests            1 ──── *     service_request_events      (línea de tiempo)
```

#### `service_pages`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| provider_profile_id | integer | FK→`profiles`, U | no | Una página por perfil de servicios |
| name | varchar(80) | | no | |
| tagline | varchar(120) | | sí | |
| description | text | | sí | |
| category | varchar(60) | | no | Preset o texto libre ("Otro") |
| cover_url / logo_url | text | | sí | Portada y foto de perfil |
| accent_color | char(7) | | no | Hex |
| is_available | bool | | no | Disponible / no disponible (default true) |
| schedule | varchar(120) | | sí | |
| zone | varchar(120) | | sí | |
| modes | service_mode[] | | no | in_person / at_client / online |
| payment_methods | payment_method[] | | no | Reutiliza el enum de Mini Tiendas |

#### `service_offerings`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| page_id | integer | FK→`service_pages`, IX | no | ON DELETE CASCADE |
| name | varchar(100) | | no | |
| description | text | | sí | |
| flow | enum `service_flow` | | no | booking / quote / order |
| pricing | enum `pricing_model` | | no | fixed / from / per_unit / quote / free |
| price | numeric(12,2) | | sí | Nulo si `quote`; 0 si `free` |
| unit | varchar(24) | | sí | hora, página, m², visita… |
| duration_minutes | int | | sí | Útil en `booking` |
| image_url | text | | sí | |
| is_featured | bool | | no | default false |
| status | enum `product_status` | | no | draft / published (publicado → Feed) |
| position | int | | no | Orden en la página |
| published_at | timestamptz | | sí | |

#### `service_request_fields`  (el formulario configurable)
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| offering_id | integer | FK→`service_offerings`, IX | no | ON DELETE CASCADE |
| label | varchar(80) | | no | Pregunta que ve el cliente |
| type | enum `field_type` | | no | text, long_text, number, choice, multi_choice, toggle, date, time, address, file, photo |
| is_required | bool | | no | default false |
| hint | varchar(120) | | sí | Texto de ayuda |
| options | jsonb | | sí | `[{"label":"Color","extra":0.15}, …]` para choice / multi_choice |
| is_quantity | bool | | no | Campo numérico que multiplica el estimado (máx. 1 por servicio) |
| position | int | | no | Orden en el formulario |

#### `service_requests`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| offering_id | integer | FK→`service_offerings`, IX | no | ON DELETE RESTRICT (se conserva historial) |
| page_id | integer | FK→`service_pages`, IX | no | Desnormalizado para la bandeja del proveedor |
| client_profile_id | integer | FK→`profiles`, IX | no | Quien solicita |
| mode | enum `service_mode` | | sí | Modalidad elegida por el cliente |
| scheduled_at | timestamptz | | sí | Fecha/hora preferida (`booking`) |
| note | text | | sí | Notas libres |
| estimate | numeric(12,2) | | sí | Estimado calculado al enviar |
| quote | numeric(12,2) | | sí | Precio enviado por el proveedor |
| status | enum `request_status` | | no | pending, quoted, accepted, in_progress, ready, completed, rejected, cancelled |
| offering_name / unit | varchar | | no | **Snapshot** para no depender de ediciones posteriores |

#### `service_request_answers`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| request_id | integer | FK→`service_requests`, IX | no | ON DELETE CASCADE |
| field_id | integer | FK→`service_request_fields` | sí | ON DELETE SET NULL |
| label | varchar(80) | | no | **Snapshot** de la pregunta |
| type | enum `field_type` | | no | Snapshot |
| value | text | | sí | Respuesta serializada |

#### `service_request_files`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| answer_id | integer | FK→`service_request_answers`, IX | no | ON DELETE CASCADE |
| file_name | varchar(200) | | no | |
| storage_key | text | | no | Clave en almacenamiento de objetos (URL firmada al descargar) |
| size_bytes | bigint | | no | |
| mime_type | varchar(100) | | sí | |

#### `service_request_events`
| Columna | Tipo | Llave | Nulo | Descripción |
|---|---|---|---|---|
| id | serial | PK | no | |
| request_id | integer | FK→`service_requests`, IX | no | ON DELETE CASCADE |
| status | enum `request_status` | | no | Estado al que pasó |
| note | text | | sí | Motivo / comentario |
| at | timestamptz | | no | |

> Todas las tablas llevan auditoría (`created_at`, `created_by`, `updated_at`, `updated_by`).

### Enumerados (Servicios)
`service_flow` (booking, quote, order) · `service_mode` (in_person, at_client, online) ·
`pricing_model` (fixed, from, per_unit, quote, free) · `field_type` (text, long_text,
number, choice, multi_choice, toggle, date, time, address, file, photo) · `request_status`
(pending, quoted, accepted, in_progress, ready, completed, rejected, cancelled).
Reutiliza `payment_method` y `product_status` del Módulo 2.

> **Por qué `options` es `jsonb`:** las opciones con costo extra son pequeñas, siempre se
> leen junto al campo y no se consultan por separado; una tabla extra no aporta valor.

### 3.x Implementación real (microservicio `servicios`)

Lo anterior es el diseño derivado de los mocks. La implementación está en `backend/servicios`
(Drizzle, `src/database/schema.ts`; migraciones en `drizzle/`). Diferencias respecto al diseño:

| Tema | Diseño original | Implementación | Por qué |
|---|---|---|---|
| `service_pages.provider_profile_id` | único (una página por perfil) | **único** entre las páginas no borradas (índice parcial) | una página por perfil, como una tienda por perfil vendedor; identity permite N perfiles por tipo (nombre único por usuario), así que otro negocio = otro perfil |
| Dueño de la página | `provider_profile_id` | además `provider_user_id` | impedir que el mismo usuario solicite su propio servicio desde otro perfil |
| Cliente de la solicitud | `client_profile_id` | `client_user_id` + `client_profile_id` | "Mis solicitudes" es por usuario, sin importar el perfil activo |
| `client_name` | no existía | `varchar(120)` informativo | identity no propaga el nombre en las cabeceras del gateway |
| Borrado | cascada / restrict | **borrado lógico** (`deleted_at`) en páginas y servicios | el historial de solicitudes debe seguir legible |
| `service_request_files` | enlazada a `answer_id` | `answer_id` **y** `request_id`; `data bytea` + `sha256` | adjuntos como BLOB; `request_id` simplifica la autorización de la descarga |
| `service_request_events` | sin actor | `actor_profile_id` | auditar quién hizo cada cambio de estado |
| Snapshots en `service_requests` | `offering_name`, `unit` | además `page_name` y `flow` | la solicitud se muestra sin depender de ediciones posteriores |
| Auditoría | en todas las tablas | igual (`created_at/by`, `updated_at/by`) | — |

Las plantillas (Belleza, Plomería, Impresiones, Jardinería, Carwash, En blanco) viven **en código**
(`src/catalog/service-templates.ts`), no en la base: no necesitan migración.


---

## Módulo 4 — Módulo Comprador, Checkout y Envíos (`shipping-service`)

Documentación del diseño relacional para el microservicio de **compras, carritos, direcciones, pagos y envíos (`shipping-service`)**, derivado de las pantallas del módulo comprador.

### 4.1 Enumerados (shipping-service)

- `address_type`: `'home'`, `'work'`, `'other'`
- `cart_status`: `'active'`, `'checked_out'`, `'abandoned'`, `'expired'`
- `fulfillment_type`: `'pickup'`, `'delivery'`, `'shipping'`
- `order_status`: `'pending_payment'`, `'payment_submitted'`, `'payment_verified'`, `'confirmed'`, `'preparing'`, `'ready_for_pickup'`, `'out_for_delivery'`, `'shipped'`, `'delivered'`, `'cancelled'`, `'rejected'`, `'refunded'`
- `payment_method`: `'cash'`, `'transfer'`, `'card'`
- `payment_status`: `'pending'`, `'submitted'`, `'verified'`, `'rejected'`, `'refunded'`
- `audit_action`: `'insert'`, `'update'`, `'delete'`, `'status_change'`

### 4.2 Diagrama Entidad-Relación

```mermaid
erDiagram
    users ||--o{ buyer_addresses      : "direcciones de entrega"
    users ||--o{ carts                : "carritos activos"
    users ||--o{ orders               : "pedidos realizados"
    mini_stores ||--o{ carts          : "carrito por tienda"
    mini_stores ||--o{ orders         : "pedidos recibidos"
    buyer_addresses ||--o{ orders     : "dirección de entrega"
    carts ||--o{ cart_items           : "ítems de carrito"
    carts ||--o{ orders               : "origina pedido"
    orders ||--o{ order_items         : "ítems ordenados"
    orders ||--o{ order_payments      : "pagos y transacciones"
    orders ||--o{ order_status_history: "historial de estados"

    buyer_addresses {
        bigint id PK
        bigint user_id FK
        varchar label
        address_type address_type
        varchar contact_name
        varchar phone
        varchar country
        varchar state
        varchar city
        varchar zone
        varchar address_line1
        varchar address_line2
        text reference
        numeric latitude
        numeric longitude
        boolean is_default
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
        timestamptz deleted_at
    }

    carts {
        bigint id PK
        bigint user_id FK
        bigint store_id FK
        cart_status status
        char currency_code
        text notes
        timestamptz created_at
        timestamptz updated_at
        timestamptz deleted_at
    }

    cart_items {
        bigint id PK
        bigint cart_id FK
        bigint product_id FK
        int quantity
        numeric unit_price
        jsonb product_snapshot
        timestamptz created_at
        timestamptz updated_at
    }

    orders {
        bigint id PK
        bigint user_id FK
        bigint cart_id FK
        bigint store_id FK
        bigint address_id FK
        varchar order_number UK
        fulfillment_type fulfillment_type
        char currency_code
        numeric subtotal
        numeric delivery_fee
        numeric total
        payment_method payment_method
        order_status status
        text notes
        timestamptz created_at
        timestamptz updated_at
    }

    order_items {
        bigint id PK
        bigint order_id FK
        bigint product_id FK
        int quantity
        numeric unit_price
        numeric total_price
        jsonb product_snapshot
        timestamptz created_at
    }

    order_payments {
        bigint id PK
        bigint order_id FK
        payment_method payment_method
        numeric amount
        payment_status status
        varchar transaction_reference
        text payment_proof_url
        varchar gateway_name
        varchar gateway_transaction_id
        jsonb gateway_response
        timestamptz processed_at
        timestamptz created_at
    }

    order_status_history {
        bigint id PK
        bigint order_id FK
        order_status previous_status
        order_status new_status
        bigint changed_by
        text comment
        timestamptz created_at
    }

    audit_logs {
        bigint id PK
        varchar entity_name
        bigint entity_id
        audit_action action
        bigint actor_profile_id
        varchar request_id
        jsonb changes
        jsonb metadata
        timestamptz created_at
    }
```

### 4.3 Tablas e Índices

| Tabla | Propósito | Llaves Foráneas / Índices Clave |
|---|---|---|
| `buyer_addresses` | Libreta de direcciones del comprador con lat/lng y georreferencia | `user_id`, `(latitude, longitude)`, `is_default` |
| `carts` | Carrito independiente por tienda en estado activo | `user_id`, `store_id`, `status` |
| `cart_items` | Productos agregados con snapshot de catálogo al momento de compra | `cart_id` ON DELETE CASCADE, `product_id` |
| `orders` | Orden maestra de compra con cálculo de subtotal, delivery y total en GTQ | `order_number` (UK), `user_id`, `store_id`, `address_id`, `status` |
| `order_items` | Detalle inmutable de artículos comprados con precio histórico snapshot | `order_id` ON DELETE CASCADE, `product_id` |
| `order_payments` | Registro de transacción, comprobante de pago o pasarela | `order_id`, `status`, `gateway_transaction_id` |
| `order_status_history` | Trazabilidad temporal y timeline de estados del pedido | `order_id`, `created_at` |
| `audit_logs` | Auditoría de acciones críticas e inyecciones de headers | `(entity_name, entity_id)`, `actor_profile_id`, `created_at` |

### 4.4 Implementación real (`backend/shopping`)

El diseño de arriba es el de la rama original. Lo implementado (Drizzle, base `shopping`,
migración `drizzle/0000_init_shopping.sql`) difiere en:

| Tema | Diseño original | Implementación | Por qué |
|---|---|---|---|
| Identidad | `user_id` recibido | `user_id` = `x-user-id` del gateway; `buyer_profile_id` informativo | la identidad nunca sale del body |
| Carrito activo | sin unicidad | índice único parcial `(user_id, store_id) WHERE status = 'active'` | un carrito por tienda |
| Líneas del carrito | `product_snapshot` JSONB enviado por la app | columnas `name`, `unit_name`, `image_url`, `unit_price` llenadas desde ministores | la app no fija precios |
| Dirección predeterminada | índice no único | índice único parcial `(user_id) WHERE is_default AND deleted_at IS NULL` | a lo sumo una |
| Pedido → vendedor | solo `store_id` | además `seller_profile_id` (dueño de la tienda al comprar) | autorizar al vendedor sin consultar ministores |
| Dirección del pedido | FK a `buyer_addresses` | foto JSONB `delivery_address` | editar o borrar la dirección no altera el pedido |
| Número de pedido | aleatorio | `ISY-AAAAMMDD-` + id (único) | sin colisiones |
| Pagos | tabla `order_payments` | `payment_reference` en `orders`; estados en `order_events` | no hay pasarela todavía |
| Auditoría | tabla `audit_logs` | `order_events` (actor y rol) + columnas `*_by` | el historial del pedido ya es la auditoría |
| Estados | incluía `refunded` | sin `refunded` | no hay reembolsos todavía |
