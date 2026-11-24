import { BadRequestException, Injectable, type PipeTransform } from '@nestjs/common';

/** Id entero positivo que cabe en un `integer` de Postgres (evita errores 22003 por desbordes). */
@Injectable()
export class PositiveIntPipe implements PipeTransform<string, number> {
  transform(value: string): number {
    if (!/^\d{1,10}$/.test(value)) throw new BadRequestException('El identificador debe ser un entero positivo.');
    const n = Number(value);
    if (n < 1 || n > 2_147_483_647) throw new BadRequestException('El identificador está fuera de rango.');
    return n;
  }
}
