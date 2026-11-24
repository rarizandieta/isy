import { createParamDecorator, type ExecutionContext } from '@nestjs/common';
import type { Request } from 'express';

/** Tipos de perfil que emite identity (claim `profileType` del JWT). */
export const PROFILE_TYPES = ['buyer', 'seller', 'service_provider'] as const;
export type ProfileType = (typeof PROFILE_TYPES)[number];

/**
 * Quién actúa y "en calidad de qué". Lo construye el guard a partir de las
 * cabeceras que inyecta el gateway tras validar el JWT; este servicio nunca lee el
 * token.
 */
export interface Actor {
  /** x-user-id: la cuenta (claim `sub`). */
  userId: number;
  /** x-profile-id: el perfil ACTIVO del usuario. */
  profileId: number;
  /** x-profile-type: tipo del perfil activo. */
  profileType: ProfileType;
  /** x-correlation-id: para trazar la petición entre servicios. */
  correlationId?: string;
}

/** Request de Express con el actor ya resuelto por el guard. */
export interface ActorRequest extends Request {
  actor: Actor;
}

/** Inyecta el actor autenticado en un parámetro del controller. */
export const CurrentActor = createParamDecorator((_data: unknown, ctx: ExecutionContext): Actor => {
  return ctx.switchToHttp().getRequest<ActorRequest>().actor;
});
