import { InjectQueue } from '@nestjs/bullmq';
import { Controller, Get } from '@nestjs/common';
import {
  HealthCheck,
  HealthCheckService,
  HealthIndicatorService,
  PrismaHealthIndicator,
} from '@nestjs/terminus';
import { Queue } from 'bullmq';
import { PrismaService } from '../database/prisma.service.js';

@Controller('health')
export class HealthController {
  constructor(
    private readonly health: HealthCheckService,
    private readonly indicators: HealthIndicatorService,
    private readonly db: PrismaHealthIndicator,
    private readonly prisma: PrismaService,
    @InjectQueue('default') private readonly queue: Queue,
  ) {}

  /** Процесс жив. Базу и Redis здесь не проверяем: перезапуск их не починит. */
  @Get('live')
  @HealthCheck()
  live() {
    return this.health.check([]);
  }

  /** Приложение готово принимать запросы: база и Redis отвечают. */
  @Get('ready')
  @HealthCheck()
  ready() {
    return this.health.check([
      () => this.db.pingCheck('database', this.prisma).withTimeout('1s'),
      () =>
        this.indicators
          .check('redis')
          .attempt(() => this.queue.getWaitingCount())
          .withTimeout('1s'),
    ]);
  }
}
