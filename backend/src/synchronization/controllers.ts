import {
  Body,
  Controller,
  Get,
  Post,
  Patch,
  Delete,
  Req,
  Query,
  HttpCode,
  Param,
  Type,
  applyDecorators,
} from '@nestjs/common';
import { ApiQuery, ApiTags } from '@nestjs/swagger';
import { z } from 'zod';
import { Authenticated } from '../auth/auth.controller';
import { AuthRequest, Contract, parse, uuid } from '../common/http';
import { Records } from './records';
import {
  mutation,
  batch,
  batchAck,
  ack,
  create,
  update,
  remove,
  page,
  pull,
  listing,
  item,
  Kind,
  kinds,
  domains,
} from './contracts';

const queryDocs = (list = false) =>
  applyDecorators(
    ...['cursor', 'limit', ...(list ? ['q', 'currency', 'from', 'to'] : [])].map((name) =>
      ApiQuery({ name, required: false, type: name === 'limit' ? Number : String }),
    ),
  );
@Controller('sync')
@Authenticated()
export class SyncController {
  constructor(private records: Records) {}
  @Post('push')
  @HttpCode(200)
  @Contract(mutation, ack)
  push(@Req() req: AuthRequest, @Body() body: unknown) {
    return this.records.push(req.identity.userId, parse(mutation, body));
  }
  @Post('batch')
  @HttpCode(200)
  @Contract(batch, batchAck)
  batch(@Req() req: AuthRequest, @Body() body: unknown) {
    return this.records.batch(req.identity.userId, parse(batch, body).mutations);
  }
  @Get('pull')
  @Contract(null, page)
  @queryDocs()
  pull(@Req() req: AuthRequest, @Query() query: unknown) {
    return this.records.page(req.identity.userId, parse(pull, query));
  }
  @Get('status')
  @Contract(null, z.object({ cursor: z.string() }))
  status(@Req() req: AuthRequest) {
    return this.records.status(req.identity.userId);
  }
}

function resource(kind: Kind, path: string): Type<unknown> {
  @Controller(path)
  @ApiTags(path)
  @Authenticated()
  class ResourceController {
    constructor(private records: Records) {}
    @Get()
    @Contract(null, page)
    @queryDocs(true)
    list(@Req() req: AuthRequest, @Query() query: unknown) {
      return this.records.page(req.identity.userId, parse(listing, query), kind);
    }
    @Get(':id')
    @Contract(null, item)
    one(@Req() req: AuthRequest, @Param('id') id: string) {
      return this.records.find(req.identity.userId, kind, parse(uuid, id));
    }
    @Post()
    @HttpCode(200)
    @Contract(create.extend({ data: domains[kind] }), ack)
    create(@Req() req: AuthRequest, @Body() body: unknown) {
      return this.records.push(req.identity.userId, {
        kind,
        deleted: false,
        baseVersion: 0,
        ...parse(create, body),
      });
    }
    @Patch(':id')
    @Contract(update.extend({ data: domains[kind] }), ack)
    update(@Req() req: AuthRequest, @Param('id') id: string, @Body() body: unknown) {
      return this.records.push(req.identity.userId, {
        kind,
        deleted: false,
        recordId: parse(uuid, id),
        ...parse(update, body),
      });
    }
    @Delete(':id')
    @Contract(remove, ack)
    delete(@Req() req: AuthRequest, @Param('id') id: string, @Body() body: unknown) {
      return this.records.push(req.identity.userId, {
        kind,
        deleted: true,
        recordId: parse(uuid, id),
        data: {},
        ...parse(remove, body),
      });
    }
  }
  Object.defineProperty(ResourceController, 'name', { value: path.replace(/[-/]/g, '_') + 'Controller' });
  return ResourceController;
}
export const resourceControllers = [
  ...kinds.map((kind) => resource(kind, kind)),
  resource('ai-memories', 'ai/memory'),
];
