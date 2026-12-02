export class HttpError extends Error {
  constructor(
    public statusCode: number,
    message: string,
  ) {
    super(message);
  }
}


// ========================================
// 1. ALLOWED SECURITY SCOPES
// ========================================

type Scope =
  | "transfer"
  | "receipts"
  | "profile_photo"
  | "add-money";


// ========================================
// 2. ENVIRONMENT VARIABLES
// ========================================

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);

  if (!value) {
    throw new HttpError(
      503,
      "Security service unavailable.",
    );
  }

  return value;
}


// ========================================
// 3. SECURE NETWORK REQUESTS
// ========================================

// Prevent unexpected redirects
// and unlimited network waits.

export function boundedFetch(
  input: RequestInfo | URL,
  init?: RequestInit,
): Promise<Response> {

  return fetch(input, {
    ...init,

    redirect: "error",

    signal:
      init?.signal ??
      AbortSignal.timeout(15000),
  });
}


// ========================================
// 4. PERSISTENT SERVER-SIDE RATE LIMITING
// ========================================

async function takeApiSlot(
  uid: string,
  scope: Scope,
): Promise<void> {

  const url = requiredEnv(
    "SUPABASE_URL",
  );

  const key = requiredEnv(
    "SUPABASE_SERVICE_ROLE_KEY",
  );

  let response: Response;

  try {

    response = await boundedFetch(
      `${url}/rest/v1/rpc/finetech_take_api_slot`,

      {
        method: "POST",

        headers: {
          apikey: key,

          Authorization: `Bearer ${key}`,

          "Content-Type": "application/json",
        },

        body: JSON.stringify({
          p_uid: uid,

          p_scope: scope,
        }),
      },
    );

    if (!response.ok) {
      throw new Error(
        "Rate limiter failed.",
      );
    }

    const allowed =
      await response.json();

    if (allowed === true) {
      return;
    }

    if (allowed === false) {
      throw new HttpError(
        429,

        "Too many requests. Please wait and try again.",
      );
    }

    throw new Error(
      "Invalid rate limit response.",
    );

  } catch (error) {

    if (error instanceof HttpError) {
      throw error;
    }

    throw new HttpError(
      503,

      "Security service temporarily unavailable.",
    );
  }
}


// ========================================
// 5. ACTIVE FIREBASE SESSION VERIFICATION
// ========================================

// Call only AFTER verifying JWT signature,
// issuer, audience and expiry.

export async function verifyActiveFirebaseSession(
  token: string,

  uid: string,

  authTime: number,

  scope: Scope,
): Promise<void> {

  // Validate Firebase user ID
  // and authentication timestamp.

  if (
    !/^[A-Za-z0-9_-]{1,128}$/.test(uid) ||

    !Number.isSafeInteger(authTime) ||

    authTime <= 0 ||

    authTime >
      Math.floor(Date.now() / 1000) + 30
  ) {
    throw new HttpError(
      401,

      "Invalid Firebase session.",
    );
  }


  // Apply persistent server-side rate limiting.

  await takeApiSlot(
    uid,
    scope,
  );


  const apiKey = requiredEnv(
    "FIREBASE_WEB_API_KEY",
  );

  try {

    const response = await boundedFetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${encodeURIComponent(apiKey)}`,

      {
        method: "POST",

        headers: {
          "Content-Type": "application/json",
        },

        body: JSON.stringify({
          idToken: token,
        }),

        signal: AbortSignal.timeout(10000),
      },
    );


    // Validate Firebase response.

    if (!response.ok) {

      if (
        [400, 401, 403].includes(
          response.status,
        )
      ) {
        throw new HttpError(
          401,

          "Unable to verify session. Please login again.",
        );
      }

      throw new Error(
        "Account lookup unavailable.",
      );
    }


    const data =
      await response.json();

    const user =
      data.users?.[0];

    const validSince = Number(
      user?.validSince ?? 0,
    );


    // Reject invalid, disabled
    // or revoked Firebase sessions.

    if (
      !user ||

      user.localId !== uid ||

      user.disabled === true ||

      !Number.isSafeInteger(validSince) ||

      validSince < 0 ||

      authTime < validSince
    ) {
      throw new HttpError(
        401,

        "Your session is no longer valid. Please login again.",
      );
    }

  } catch (error) {

    if (error instanceof HttpError) {
      throw error;
    }

    throw new HttpError(
      503,

      "Account verification temporarily unavailable.",
    );
  }
}


// ========================================
// 6. REQUEST BODY SIZE VALIDATION
// ========================================

// Enforce request size while reading
// the request body.

export async function readLimitedBytes(
  request: Request,

  maxBytes: number,
): Promise<Uint8Array<ArrayBuffer>> {

  const length =
    request.headers.get("content-length");


  // Reject oversized request bodies.

  if (
    length !== null &&

    (
      !/^\d+$/.test(length) ||

      Number(length) > maxBytes
    )
  ) {
    throw new HttpError(
      413,

      "Request body is too large.",
    );
  }


  // Ensure request body exists.

  if (!request.body) {
    throw new HttpError(
      400,

      "Request body is required.",
    );
  }


  const reader =
    request.body.getReader();

  const bytes =
    new Uint8Array(maxBytes);

  let offset = 0;

  let timer:
    ReturnType<typeof setTimeout> |
    undefined;


  // Prevent slow request body attacks.

  const deadline = new Promise<never>(
    (_, reject) => {

      timer = setTimeout(
        () => reject(
          new HttpError(
            408,

            "Request body timed out.",
          ),
        ),

        15000,
      );
    },
  );


  try {

    while (true) {

      const { done, value } =
        await Promise.race([
          reader.read(),

          deadline,
        ]);

      if (done) {
        break;
      }


      // Reject requests exceeding
      // the allowed byte limit.

      if (
        offset + value.length > maxBytes
      ) {
        throw new HttpError(
          413,

          "Request body is too large.",
        );
      }


      bytes.set(
        value,

        offset,
      );

      offset += value.length;
    }


    return bytes.slice(
      0,

      offset,
    );

  } catch (error) {

    void reader.cancel().catch(
      () => {},
    );

    if (error instanceof HttpError) {
      throw error;
    }

    throw new HttpError(
      400,

      "Unable to read request body.",
    );

  } finally {

    if (timer !== undefined) {
      clearTimeout(timer);
    }

    reader.releaseLock();
  }
}


// ========================================
// 7. SECURE JSON REQUEST VALIDATION
// ========================================

// Validate and parse bounded JSON requests.

export async function readLimitedJson(
  request: Request,

  maxBytes: number,
) {

  const type = request.headers
    .get("content-type")
    ?.split(";")[0]
    .trim()
    .toLowerCase();


  // Accept JSON content only.

  if (type !== "application/json") {
    throw new HttpError(
      415,

      "JSON request required.",
    );
  }


  // Read request with size restriction.

  const bytes = await readLimitedBytes(
    request,

    maxBytes,
  );


  try {

    const body = JSON.parse(
      new TextDecoder(
        "utf-8",

        {
          fatal: true,
        },
      ).decode(bytes),
    );


    // Ensure JSON body is a valid object.

    if (
      !body ||

      typeof body !== "object" ||

      Array.isArray(body)
    ) {
      throw new Error(
        "Invalid object.",
      );
    }

    return body;

  } catch (_) {

    throw new HttpError(
      400,

      "Invalid request body.",
    );
  }
}