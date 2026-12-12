// Uniform error shape for every Edge Function (AI_GUIDE: "Lỗi trả về cùng một dạng").
// The app shows `message_vi` to the user as-is.

export type ErrorCode =
  | 'UNAUTHORIZED'
  | 'FORBIDDEN'
  | 'BAD_REQUEST'
  | 'NOT_FOUND'
  | 'CONFLICT'
  | 'RATE_LIMITED'
  | 'AI_BAD_OUTPUT'
  | 'INTERNAL';

const STATUS: Record<ErrorCode, number> = {
  UNAUTHORIZED: 401,
  FORBIDDEN: 403,
  BAD_REQUEST: 400,
  NOT_FOUND: 404,
  CONFLICT: 409,
  RATE_LIMITED: 429,
  AI_BAD_OUTPUT: 502,
  INTERNAL: 500,
};

const DEFAULT_MESSAGE_VI: Record<ErrorCode, string> = {
  UNAUTHORIZED: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
  FORBIDDEN: 'Bạn không có quyền thực hiện thao tác này.',
  BAD_REQUEST: 'Yêu cầu không hợp lệ.',
  NOT_FOUND: 'Không tìm thấy dữ liệu.',
  CONFLICT: 'Dữ liệu đã thay đổi, vui lòng thử lại.',
  RATE_LIMITED: 'Hộ của bạn đã dùng hết lượt AI hôm nay.',
  AI_BAD_OUTPUT: 'AI chưa đọc được nội dung, vui lòng thử lại.',
  INTERNAL: 'Đã có lỗi xảy ra, vui lòng thử lại sau.',
};

export interface ErrorBody {
  error: { code: ErrorCode; message_vi: string };
}

export class HttpError extends Error {
  constructor(readonly code: ErrorCode, readonly messageVi = DEFAULT_MESSAGE_VI[code]) {
    super(`${code}: ${messageVi}`);
  }

  get status(): number {
    return STATUS[this.code];
  }
}

export function errorResponse(code: ErrorCode, messageVi?: string): Response {
  const body: ErrorBody = { error: { code, message_vi: messageVi ?? DEFAULT_MESSAGE_VI[code] } };
  return Response.json(body, { status: STATUS[code] });
}

/** Converts any thrown value into the uniform error response; never leaks internals. */
export function toErrorResponse(err: unknown): Response {
  if (err instanceof HttpError) return errorResponse(err.code, err.messageVi);
  console.error(err);
  return errorResponse('INTERNAL');
}
