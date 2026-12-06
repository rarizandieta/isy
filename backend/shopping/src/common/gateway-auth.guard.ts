import {
  type CanActivate,
  type ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { type ActorRequest, PROFILE_TYPES, type ProfileType } from './actor.js';

const IS_PUBLIC = 'shopping:isPublic';
const REQUIRED_PROFILE_TYPE = 'shopping:requiredProfileType';

/** Marca una ruta como pública (no exige identidad). Debe coincidir con una ruta pública del gateway. */
export const Public = () => SetMetadata(IS_PUBLIC, true);

/** Exige que el perfil ACTIVO sea de este tipo (p. ej. comprar = buyer; atender pedidos = seller). */
export const RequireProfileType = (type: ProfileType) => SetMetadata(REQUIRED_PROFILE_TYPE, type);

/** Lee un id numérico estricto de una cabecera. Rechaza listas ("1, 2"), ceros y no numéricos. */
function headerId(value: string | string[] | undefined): number | null {
  const raw = Array.isArray(value) ? value[0] : value;
  if (typeof raw !== 'string' || !/^\d{1,10}$/.test(raw.trim())) return null;
  const n = Number(raw.trim());
  return n > 0 ? n : null;
}

/**
 * Guard GLOBAL de autorización por contexto del gateway.
 *
 * Contrato con el API Gateway (ver backend/gateway/src/proxy/create-service-proxies.ts):
 *  - El gateway valida el JWT (firma + blocklist) y, solo en rutas PROTEGIDAS, inyecta
 *    x-user-id, x-profile-id y x-profile-type. Antes descarta las que mande el cliente
 *    (anti-spoofing) y quita Authorization: este servicio no recibe ni lee el token.
 *  - Por eso aquí NO se valida firma: si faltan las cabeceras, la petición no pasó por
 *    el gateway (o fue a una ruta pública) y se rechaza con 401.
 *  - Este servicio no debe publicarse al host: quien lo alcance directo podría falsear
 *    las cabeceras. En desarrollo se prueba SIEMPRE a través del gateway (:3000).
 */
@Injectable()
export class GatewayAuthGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const targets = [context.getHandler(), context.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(IS_PUBLIC, targets)) return true;

    const req = context.switchToHttp().getRequest<ActorRequest>();
    const userId = headerId(req.headers['x-user-id']);
    const profileId = headerId(req.headers['x-profile-id']);
    const typeRaw = req.headers['x-profile-type'];
    const profileType = (Array.isArray(typeRaw) ? typeRaw[0] : typeRaw) as ProfileType | undefined;

    if (!userId || !profileId || !profileType || !PROFILE_TYPES.includes(profileType)) {
      throw new UnauthorizedException(
        'Falta el contexto de identidad (x-user-id / x-profile-id / x-profile-type). ' +
          'Las peticiones deben entrar por el API Gateway con un access token válido.',
      );
    }

    const correlation = req.headers['x-correlation-id'];
    req.actor = {
      userId,
      profileId,
      profileType,
      correlationId: Array.isArray(correlation) ? correlation[0] : correlation,
    };

    const required = this.reflector.getAllAndOverride<ProfileType | undefined>(REQUIRED_PROFILE_TYPE, targets);
    if (required && profileType !== required) {
      throw new ForbiddenException(
        `Esta acción requiere el perfil activo de tipo "${required}". Cambia de perfil e inténtalo de nuevo.`,
      );
    }
    return true;
  }
}
