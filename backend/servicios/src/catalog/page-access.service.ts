import { ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, eq, isNull } from 'drizzle-orm';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import { type ServicePage, servicePages } from '../database/schema.js';

/**
 * Acceso a páginas con la regla de propiedad en un solo lugar.
 *
 * "Dueño" = el perfil ACTIVO (x-profile-id) coincide con el perfil de la página. Es el mismo
 * criterio que usa ministores con las tiendas: se actúa "en calidad de" un perfil, así que
 * para administrar hay que tener activo el perfil de servicios dueño de la página.
 */
@Injectable()
export class PageAccess {
  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  /** Página no borrada, o 404. */
  async findActive(pageId: number): Promise<ServicePage> {
    const [page] = await this.db
      .select()
      .from(servicePages)
      .where(and(eq(servicePages.id, pageId), isNull(servicePages.deletedAt)))
      .limit(1);
    if (!page) throw new NotFoundException('La página de servicios no existe.');
    return page;
  }

  /** Página del actor (perfil activo), o 404 / 403. */
  async assertOwner(actor: Actor, pageId: number): Promise<ServicePage> {
    const page = await this.findActive(pageId);
    if (page.providerProfileId !== actor.profileId) {
      throw new ForbiddenException('Solo el perfil dueño de la página puede administrarla.');
    }
    return page;
  }
}
