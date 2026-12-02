import {
  createRemoteJWKSet,
  jwtVerify,
  importPKCS8,
  SignJWT,
} from "npm:jose@6";

import {
  HttpError,
  boundedFetch,
  verifyActiveFirebaseSession,
  readLimitedJson,
} from "../_shared/security.ts";


// ========================================
// 1. FIREBASE CONFIGURATION
// ========================================

const projectId =
  Deno.env.get("FIREBASE_PROJECT_ID") ?? "";

const database =
  `projects/${projectId}/databases/(default)`;

const documentRoot =
  `${database}/documents`;

const firestoreUrl =
  `https://firestore.googleapis.com/v1/${documentRoot}`;

const MIN_AMOUNT = 1;

const MAX_AMOUNT = 50000;

const DAILY_LIMIT = 50000;

const MAX_BODY_SIZE = 1024;

const MAX_RETRIES = 5;

const UUID_PATTERN =
  /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/;

const firebaseKeys = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/" +
      "securetoken@system.gserviceaccount.com",
  ),
);


// ========================================
// 2. API ERROR
// ========================================

class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}


// ========================================
// 3. FIRESTORE TYPES
// ========================================

type FirestoreValue = {
  stringValue?: string;
  integerValue?: string;
  doubleValue?: number;
  timestampValue?: string;
};

type FirestoreDocument = {
  fields: Record<string, FirestoreValue>;
  updateTime: string;
};

type TopUpStatus =
  | "completed"
  | "rejected";

type TopUpResult = {
  requestId: string;
  amount: number;
  currency: "PKR";
  status: TopUpStatus;
  message: string;
};


// ========================================
// 4. JSON RESPONSE
// ========================================

function json(
  data: unknown,
  status = 200,
): Response {
  return new Response(
    JSON.stringify(data),
    {
      status,

      headers: {
        "Content-Type": "application/json",

        "Cache-Control": "no-store",

        "X-Content-Type-Options": "nosniff",
      },
    },
  );
}


// ========================================
// 5. FIREBASE AUTHENTICATION
// ========================================

async function authenticate(
  req: Request,
): Promise<string> {

  const authorization =
    req.headers.get("Authorization") ?? "";

  if (!authorization.startsWith("Bearer ")) {
    throw new ApiError(
      401,
      "Authentication required.",
    );
  }

  const token =
    authorization.slice(7).trim();

  if (!token) {
    throw new ApiError(
      401,
      "Authentication required.",
    );
  }

  try {
    const { payload } = await jwtVerify(
      token,

      firebaseKeys,

      {
        issuer:
          `https://securetoken.google.com/${projectId}`,

        audience: projectId,

        algorithms: ["RS256"],

        requiredClaims: [
          "sub",
          "exp",
          "iat",
          "auth_time",
        ],
      },
    );

    const now =
      Math.floor(Date.now() / 1000);

    // Validate Firebase token claims.

    if (
      typeof payload.sub !== "string" ||

      !/^[A-Za-z0-9_-]{1,128}$/.test(
        payload.sub,
      ) ||

      typeof payload.iat !== "number" ||

      !Number.isSafeInteger(payload.iat) ||

      payload.iat <= 0 ||

      payload.iat > now ||

      typeof payload.auth_time !== "number" ||

      !Number.isSafeInteger(payload.auth_time) ||

      payload.auth_time <= 0 ||

      payload.auth_time > now
    ) {
      throw new Error(
        "Invalid Firebase claims.",
      );
    }

    // Verify active session, revoked tokens,
    // disabled accounts and rate limits.

    await verifyActiveFirebaseSession(
      token,

      payload.sub,

      payload.auth_time,

      "add-money",
    );

    return payload.sub;

  } catch (error) {

    if (error instanceof HttpError) {
      throw error;
    }

    throw new ApiError(
      401,
      "Invalid or expired session.",
    );
  }
}


// ========================================
// 6. GOOGLE ACCESS TOKEN CACHE
// ========================================

let cachedToken = "";

let tokenExpiry = 0;


// ========================================
// 7. GOOGLE SERVICE ACCOUNT AUTHENTICATION
// ========================================

async function getAccessToken(): Promise<string> {

  if (
    cachedToken &&
    Date.now() < tokenExpiry
  ) {
    return cachedToken;
  }

  const encoded =
    Deno.env.get("FIREBASE_SERVICE_ACCOUNT_B64");

  if (!encoded) {
    throw new Error(
      "Firebase service account is missing.",
    );
  }

  // Decode backend-only service account.

  const decoded = new TextDecoder().decode(
    Uint8Array.from(
      atob(encoded),

      (character) => character.charCodeAt(0),
    ),
  );

  const account = JSON.parse(decoded);

  if (
    account.project_id !== projectId ||

    typeof account.client_email !== "string" ||

    !account.client_email ||

    typeof account.private_key !== "string" ||

    !account.private_key
  ) {
    throw new Error(
      "Invalid Firebase service account.",
    );
  }

  const privateKey = await importPKCS8(
    account.private_key,

    "RS256",
  );

  const assertion = await new SignJWT({
    scope:
      "https://www.googleapis.com/auth/datastore",
  })
    .setProtectedHeader({
      alg: "RS256",
      typ: "JWT",
    })

    .setIssuer(account.client_email)

    .setAudience(
      "https://oauth2.googleapis.com/token",
    )

    .setIssuedAt()

    .setExpirationTime("1h")

    .sign(privateKey);

  const response = await boundedFetch(
    "https://oauth2.googleapis.com/token",

    {
      method: "POST",

      headers: {
        "Content-Type":
          "application/x-www-form-urlencoded",
      },

      body: new URLSearchParams({
        grant_type:
          "urn:ietf:params:oauth:grant-type:jwt-bearer",

        assertion,
      }),

      signal: AbortSignal.timeout(15000),
    },
  );

  if (!response.ok) {
    console.error(
      "Google authentication failed:",
      response.status,
    );

    throw new Error(
      "Google authentication failed.",
    );
  }

  const data = await response.json();

  const expiresIn = Number(
    data.expires_in,
  );

  if (
    typeof data.access_token !== "string" ||

    !data.access_token ||

    !Number.isFinite(expiresIn) ||

    expiresIn <= 0
  ) {
    throw new Error(
      "Invalid Google access token.",
    );
  }

  cachedToken = data.access_token;

  tokenExpiry =
    Date.now() +
    Math.max(
      0,
      expiresIn - 60,
    ) * 1000;

  return cachedToken;
}


// ========================================
// 8. READ FIRESTORE DOCUMENT
// ========================================

async function getDocument(
  path: string,

  token: string,
): Promise<FirestoreDocument | null> {

  const response = await boundedFetch(
    `${firestoreUrl}/${path}`,

    {
      method: "GET",

      headers: {
        Authorization: `Bearer ${token}`,
      },

      signal: AbortSignal.timeout(10000),
    },
  );

  if (response.status === 404) {
    return null;
  }

  if (!response.ok) {
    console.error(
      "Firestore read failed:",

      response.status,
    );

    throw new Error(
      "Unable to read account information.",
    );
  }

  const document =
    await response.json() as FirestoreDocument;

  if (
    !document.fields ||

    typeof document.updateTime !== "string" ||

    !document.updateTime
  ) {
    throw new Error(
      "Invalid Firestore document.",
    );
  }

  return document;
}


// ========================================
// 9. FIRESTORE VALUE HELPERS
// ========================================

function integer(value: number) {
  return {
    integerValue: String(value),
  };
}

function text(value: string) {
  return {
    stringValue: value,
  };
}

function readNumber(
  field?: FirestoreValue,
): number {
  return Number(
    field?.integerValue ??
    field?.doubleValue ??
    NaN,
  );
}


// ========================================
// 10. ATOMIC FIRESTORE COMMIT
// ========================================

async function commit(
  writes: unknown[],

  token: string,
): Promise<boolean> {

  const response = await boundedFetch(
    `${firestoreUrl}:commit`,

    {
      method: "POST",

      headers: {
        Authorization: `Bearer ${token}`,

        "Content-Type": "application/json",
      },

      body: JSON.stringify({
        writes,
      }),

      signal: AbortSignal.timeout(15000),
    },
  );

  if (response.ok) {
    return true;
  }

  const data = await response.json().catch(
    () => null,
  );

  const status = data?.error?.status;

  // Retry concurrent updates safely.

  if (
    status === "ABORTED" ||

    status === "FAILED_PRECONDITION" ||

    status === "ALREADY_EXISTS"
  ) {
    return false;
  }

  console.error(
    "Firestore commit failed:",

    response.status,

    status,
  );

  throw new Error(
    "Unable to update account.",
  );
}


// ========================================
// 11. RETURN EXISTING TOP-UP RESULT
// ========================================

function existingResult(
  document: FirestoreDocument,

  uid: string,

  amount: number,

  requestId: string,
): TopUpResult {

  const fields = document.fields;

  // Verify stored top-up ownership and data.

  if (
    fields.ownerUid?.stringValue !== uid ||

    fields.requestId?.stringValue !== requestId ||

    fields.currency?.stringValue !== "PKR" ||

    fields.fundsType?.stringValue !== "virtual"
  ) {
    throw new Error(
      "Invalid top-up record.",
    );
  }

  // Same request ID cannot be reused
  // with a different amount.

  if (
    readNumber(fields.amount) !== amount
  ) {
    throw new ApiError(
      409,
      "Top-up reference already exists.",
    );
  }

  const status =
    fields.status?.stringValue;

  if (
    status !== "completed" &&
    status !== "rejected"
  ) {
    throw new Error(
      "Invalid top-up record.",
    );
  }

  // Never credit the same request twice.

  return {
    requestId,

    amount,

    currency: "PKR",

    status,

    message:
      status === "completed"
        ? "Money added successfully."
        : "Daily top-up limit reached.",
  };
}


// ========================================
// 12. PREPARE TOP-UP RECORD
// ========================================

function createTopUpWrite(
  uid: string,

  requestId: string,

  amount: number,

  status: TopUpStatus,
) {

  const topupPath =
    `users/${uid}/topups/${requestId}`;

  return {
    update: {
      name:
        `${documentRoot}/${topupPath}`,

      fields: {
        requestId: text(requestId),

        ownerUid: text(uid),

        amount: integer(amount),

        currency: text("PKR"),

        status: text(status),

        fundsType: text("virtual"),
      },
    },

    currentDocument: {
      exists: false,
    },

    updateTransforms: [
      {
        fieldPath: "createdAt",

        setToServerValue: "REQUEST_TIME",
      },
    ],
  };
}


// ========================================
// 13. PREPARE TRANSACTION HISTORY
// ========================================

function createHistoryWrite(
  uid: string,

  requestId: string,

  amount: number,
) {

  // Deterministic ID prevents duplicate history.

  const transactionId =
    `topup_${requestId}`;

  const transactionPath =
    `users/${uid}/transactions/${transactionId}`;

  return {
    update: {
      name:
        `${documentRoot}/${transactionPath}`,

      fields: {
        transferId: text(transactionId),

        type: text("credit"),

        paymentMode: text("topup"),

        amount: integer(amount),

        currency: text("PKR"),

        counterpartyUid: text(uid),

        status: text("completed"),

        fundsType: text("virtual"),
      },
    },

    currentDocument: {
      exists: false,
    },

    updateTransforms: [
      {
        fieldPath: "createdAt",

        setToServerValue: "REQUEST_TIME",
      },
    ],
  };
}


// ========================================
// 14. ADD VIRTUAL MONEY
// ========================================

async function addMoney(
  uid: string,

  amount: number,

  requestId: string,
): Promise<TopUpResult> {

  const token =
    await getAccessToken();

  const accountPath =
    `accounts/${uid}`;

  const topupPath =
    `users/${uid}/topups/${requestId}`;

  for (
    let attempt = 0;
    attempt < MAX_RETRIES;
    attempt++
  ) {

    // ====================================
    // CHECK DUPLICATE REQUEST
    // ====================================

    const previous = await getDocument(
      topupPath,

      token,
    );

    if (previous) {
      return existingResult(
        previous,

        uid,

        amount,

        requestId,
      );
    }


    // ====================================
    // DAILY LIMIT (UTC DATE)
    // ====================================

    const day =
      new Date().toISOString().slice(0, 10);

    const dailyPath =
      `users/${uid}/topupLimits/${day}`;

    const [account, daily] = await Promise.all([
      getDocument(
        accountPath,
        token,
      ),

      getDocument(
        dailyPath,
        token,
      ),
    ]);

    if (!account) {
      throw new ApiError(
        404,
        "Account not found.",
      );
    }

    const fields =
      account.fields;


    // ====================================
    // VERIFY ACCOUNT OWNERSHIP
    // ====================================

    if (
      fields.ownerUid?.stringValue !== uid ||

      fields.currency?.stringValue !== "PKR"
    ) {
      throw new ApiError(
        403,
        "Invalid account information.",
      );
    }


    // ====================================
    // VALIDATE CURRENT BALANCE
    // ====================================

    const balance = readNumber(
      fields.balance,
    );

    const balanceInPaisa =
      Math.round(balance * 100);

    if (
      !Number.isFinite(balance) ||

      balance < 0 ||

      !Number.isSafeInteger(
        balanceInPaisa,
      ) ||

      Math.abs(
        balance * 100 - balanceInPaisa,
      ) > 0.00001
    ) {
      throw new Error(
        "Invalid account balance.",
      );
    }


    // ====================================
    // VALIDATE DAILY TOP-UP AMOUNT
    // ====================================

    const dailyAmount = daily
      ? readNumber(daily.fields.amount)
      : 0;

    if (
      !Number.isSafeInteger(dailyAmount) ||

      dailyAmount < 0 ||

      dailyAmount > DAILY_LIMIT
    ) {
      throw new Error(
        "Invalid daily top-up record.",
      );
    }

    const rejected =
      dailyAmount + amount > DAILY_LIMIT;

    const status: TopUpStatus =
      rejected
        ? "rejected"
        : "completed";

    const recordWrite =
      createTopUpWrite(
        uid,

        requestId,

        amount,

        status,
      );


    // ====================================
    // REJECT DAILY LIMIT VIOLATION
    // ====================================

    if (rejected) {

      // Only save the rejected request.
      // No balance credit or transaction history.

      const saved = await commit(
        [recordWrite],

        token,
      );

      if (!saved) {
        continue;
      }

      return {
        requestId,

        amount,

        currency: "PKR",

        status,

        message:
          "Daily top-up limit reached.",
      };
    }


    // ====================================
    // CALCULATE NEW BALANCE
    // ====================================

    const newBalanceInPaisa =
      balanceInPaisa + amount * 100;

    if (
      !Number.isSafeInteger(
        newBalanceInPaisa,
      )
    ) {
      throw new Error(
        "Balance limit exceeded.",
      );
    }

    const newBalance =
      newBalanceInPaisa / 100;


    // ====================================
    // PREPARE TRANSACTION HISTORY
    // ====================================

    const historyWrite =
      createHistoryWrite(
        uid,

        requestId,

        amount,
      );


    // ====================================
    // ATOMIC UPDATE
    // ====================================

    const writes = [

      // Update account balance.

      {
        update: {
          name:
            `${documentRoot}/${accountPath}`,

          fields: {
            balance:
              Number.isInteger(newBalance)
                ? integer(newBalance)
                : {
                    doubleValue: newBalance,
                  },
          },
        },

        updateMask: {
          fieldPaths: [
            "balance",
          ],
        },

        currentDocument: {
          updateTime: account.updateTime,
        },
      },


      // Update daily top-up limit.

      {
        update: {
          name:
            `${documentRoot}/${dailyPath}`,

          fields: {
            amount: integer(
              dailyAmount + amount,
            ),

            date: text(day),
          },
        },

        currentDocument: daily
          ? {
              updateTime: daily.updateTime,
            }
          : {
              exists: false,
            },
      },


      // Save completed top-up record.

      recordWrite,


      // Save completed transaction history.

      historyWrite,
    ];

    // All four writes succeed or fail together.

    const committed = await commit(
      writes,

      token,
    );

    if (!committed) {
      continue;
    }


    // ====================================
    // SUCCESS RESPONSE
    // ====================================

    return {
      requestId,

      amount,

      currency: "PKR",

      status: "completed",

      message:
        "Money added successfully.",
    };
  }

  throw new ApiError(
    503,

    "Unable to confirm top-up. Please retry.",
  );
}


// ========================================
// 15. MAIN EDGE FUNCTION
// ========================================

Deno.serve(async (req: Request) => {

  try {

    // Accept POST requests only.

    if (req.method !== "POST") {
      throw new ApiError(
        405,

        "Method not allowed.",
      );
    }


    // ====================================
    // BACKEND FEATURE CONTROL
    // ====================================

    if (
      !projectId ||

      Deno.env.get(
        "VIRTUAL_TOPUP_ENABLED",
      ) !== "true"
    ) {
      throw new ApiError(
        503,

        "Add Money is currently unavailable.",
      );
    }


    // ====================================
    // AUTHENTICATE USER
    // ====================================

    const uid =
      await authenticate(req);


    // ====================================
    // VALIDATE REQUEST BODY
    // ====================================

    const body = await readLimitedJson(
      req,

      MAX_BODY_SIZE,
    ) as Record<string, unknown>;

    // Accept exactly three fields.

    if (
      !body ||

      typeof body !== "object" ||

      Array.isArray(body) ||

      Object.keys(body).length !== 3 ||

      body.action !== "addMoney" ||

      !Object.hasOwn(body, "amount") ||

      !Object.hasOwn(body, "requestId")
    ) {
      throw new ApiError(
        400,

        "Invalid request.",
      );
    }

    const amount =
      body.amount;

    const requestId =
      body.requestId;


    // ====================================
    // VALIDATE AMOUNT
    // ====================================

    if (
      typeof amount !== "number" ||

      !Number.isSafeInteger(amount) ||

      amount < MIN_AMOUNT ||

      amount > MAX_AMOUNT
    ) {
      throw new ApiError(
        400,

        "Enter PKR 1 to 50,000.",
      );
    }


    // ====================================
    // VALIDATE REQUEST ID
    // ====================================

    if (
      typeof requestId !== "string" ||

      !UUID_PATTERN.test(requestId)
    ) {
      throw new ApiError(
        400,

        "Invalid top-up reference.",
      );
    }


    // ====================================
    // EXECUTE SECURE TOP-UP
    // ====================================

    const result = await addMoney(
      uid,

      amount,

      requestId,
    );

    return json(result);

  } catch (error) {

    // Shared security errors.

    if (error instanceof HttpError) {
      return json(
        {
          error: error.message,
        },

        error.statusCode,
      );
    }

    // Add Money business logic errors.

    if (error instanceof ApiError) {
      return json(
        {
          error: error.message,
        },

        error.status,
      );
    }

    // Do not expose sensitive backend information.

    console.error(
      "Add Money request failed.",
    );

    return json(
      {
        error:
          "Unable to confirm top-up. Please retry.",
      },

      503,
    );
  }
});