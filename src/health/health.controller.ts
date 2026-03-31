import { Controller, Get } from '@nestjs/common';

@Controller('healthcheck')
export class HealthController {

  @Get()
  healthCheck() {
    return {
      status: 'ok',
      uptime: process.uptime(),
      timestamp: new Date().toISOString()
    };
  }

}
