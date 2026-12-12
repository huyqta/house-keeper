import { assertEquals } from '@std/assert';
import { errorResponse, HttpError, toErrorResponse } from './errors.ts';

Deno.test('errorResponse uses uniform shape and HTTP status', async () => {
  const res = errorResponse('UNAUTHORIZED');
  assertEquals(res.status, 401);
  const body = await res.json();
  assertEquals(body.error.code, 'UNAUTHORIZED');
  assertEquals(typeof body.error.message_vi, 'string');
});

Deno.test('toErrorResponse maps HttpError and hides unknown errors', async () => {
  const forbidden = toErrorResponse(new HttpError('FORBIDDEN', 'Không được'));
  assertEquals(forbidden.status, 403);
  assertEquals((await forbidden.json()).error.message_vi, 'Không được');

  const original = console.error;
  console.error = () => {};
  try {
    const internal = toErrorResponse(new Error('db password leaked?'));
    assertEquals(internal.status, 500);
    const body = await internal.json();
    assertEquals(body.error.code, 'INTERNAL');
    assertEquals(JSON.stringify(body).includes('password'), false);
  } finally {
    console.error = original;
  }
});
