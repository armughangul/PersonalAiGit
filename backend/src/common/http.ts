import {
  applyDecorators,
  ArgumentsHost,
  BadRequestException,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
} from '@nestjs/common';
import { RecordConflict } from '../synchronization/salary';
import { ApiBody, ApiResponse } from '@nestjs/swagger';
import { Request, Response } from 'express';
import { z } from 'zod';
export interface Identity {
  userId: string;
  sessionId: string;
}
export interface AuthRequest extends Request {
  identity: Identity;
}
export const ok = z.strictObject({ ok: z.literal(true) });
export const uuid = z.uuid().toLowerCase();
export const label = z
  .string()
  .trim()
  .min(1)
  .max(100)
  .refine((value) => !value.includes('\0'));
export function parse<T extends z.ZodType>(schema: T, body: unknown): z.output<T> {
  const result = schema.safeParse(body);
  if (!result.success)
    throw new BadRequestException('Invalid ' + (result.error.issues[0]?.path.join('.') || 'request'));
  return result.data;
}
export function jsonSchema(schema: z.ZodType) {
  const value = z.toJSONSchema(schema, { io: 'input', target: 'openapi-3.0', unrepresentable: 'any' });
  delete value.$schema;
  return value as Record<string, unknown>;
}
export function Contract(input: z.ZodType | null, output: z.ZodType = ok) {
  return applyDecorators(
    ...(input ? [ApiBody({ schema: jsonSchema(input) })] : []),
    ApiResponse({ status: 200, schema: jsonSchema(output) }),
  );
}
@Catch()
export class ApiErrors implements ExceptionFilter {
  catch(error: unknown, host: ArgumentsHost) {
    const res = host.switchToHttp().getResponse<Response>();
    if (res.headersSent) return;
    const statusCode = error instanceof HttpException ? error.getStatus() : 500;
    const code = HttpStatus[statusCode] ?? 'INTERNAL_SERVER_ERROR';
    const safeStatus = [400, 401, 409, 429, 503].includes(statusCode);
    const message =
      error instanceof HttpException && safeStatus && !/JSON|decode param/i.test(error.message)
        ? error.message
        : code;
    const requestId = res.getHeader('X-Request-Id');
    if (statusCode === 500) console.error(JSON.stringify({ requestId, code }));
    if (error instanceof RecordConflict) {
      res
        .status(statusCode)
        .json({
          message,
          code: error.existingRecordId ? 'DUPLICATE_SALARY' : code,
          statusCode,
          requestId,
          recordId: error.recordId,
          existingRecordId: error.existingRecordId,
        });
      return;
    }
    res.status(statusCode).json({ message, code, statusCode, requestId });
  }
}
