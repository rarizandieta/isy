import { Controller, Get } from '@nestjs/common';
import { Public } from './common/gateway-auth.guard.js';

@Controller()
export class HealthController {
  @Public()
  @Get('health')
  getHealth() {
    return { status: 'ok', service: 'servicios' };
  }
}
