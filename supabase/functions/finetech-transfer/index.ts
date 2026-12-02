import { HttpError, boundedFetch, verifyActiveFirebaseSession, readLimitedJson } from "../_shared/security.ts";

import {
  createRemoteJWKSet,
  importPKCS8,
  jwtVerify,
  SignJWT,
} from "npm:jose@5.10.0";

// ========================================
// FINETECH DEMO BANKING BACKEND
// STEP 8 + STEP 9 + STEP 10 + STEP 9F.4
// Money Transfer, QR Payments, PIN Recovery
// ========================================

type FirebaseServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

type FirestoreValue = {
  stringValue?: string;
  integerValue?: string;
  doubleValue?: number;
  timestampValue?: string;
  mapValue?: {
    fields: Record<string, FirestoreValue>;
  };
};

type FirestoreDoc = {
  name: string;
  fields?: Record<string, FirestoreValue>;
  updateTime?: string;
};

type TransferBody = {
  action: "transfer" | "qrTransfer" | "accountTransfer";
  beneficiaryId: string;
  expectedRecipientCode: string;
  amount: number;
  requestId: string;
  pin: string;
};

// ========================================
// FIREBASE SERVICE ACCOUNT
// ========================================

function getServiceAccount(): FirebaseServiceAccount {
  const encoded = Deno.env.get(
    "FIREBASE_SERVICE_ACCOUNT_B64",
  );

  if (!encoded) {
    throw new Error("Firebase secret is missing.");
  }

  return JSON.parse(atob(encoded));
}

const serviceAccount = getServiceAccount();

const projectId = serviceAccount.project_id;

const database =
  `projects/${projectId}/databases/(default)`;

const apiBase =
  `https://firestore.googleapis.com/v1/${database}`;

const firebaseKeys = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/" +
    "jwk/securetoken@system.gserviceaccount.com",
  ),
);

// ========================================
// HTTP HELPERS
// ========================================



function json(
  data: unknown,
  status = 200,
): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers":
        "authorization, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

function fail(
  condition: boolean,
  status: number,
  message: string,
): void {
  if (condition) {
    throw new HttpError(status, message);
  }
}

// ========================================
// VERIFY FIREBASE AUTHENTICATION
// ========================================

async function verifyFirebaseUser(
  request: Request,
  requireRecentLogin = false,
): Promise<{
  uid: string;
  qrDisplayName: string;
  authTime: number;
  signInProvider: string;
  email: string;
}> {
  const header = request.headers.get("authorization");

  fail(
    !header?.startsWith("Bearer "),
    401,
    "Firebase login is required.",
  );

  const token = header!.slice(7);

  try {
    const { payload } = await jwtVerify(
      token,
      firebaseKeys,
      {
        issuer: `https://securetoken.google.com/${projectId}`,
        audience: projectId,
        algorithms: ["RS256"],
        requiredClaims: [
          "exp",
          "iat",
          "sub",
          "auth_time",
        ],
      },
    );

    if (
      typeof payload.sub !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(payload.sub) ||
      typeof payload.iat !== "number" ||
      !Number.isFinite(payload.iat) ||
      payload.iat > Math.floor(Date.now() / 1000) + 30 ||
      typeof payload.auth_time !== "number" ||
      !Number.isFinite(payload.auth_time) ||
      payload.auth_time >
        Math.floor(Date.now() / 1000) + 30
    ) {
      throw new Error("Invalid Firebase token claims.");
    }

    // Recent authentication for PIN management.

    if (
      requireRecentLogin &&
      Math.floor(Date.now() / 1000) -
        Number(payload.auth_time) > 300
    ) {
      throw new HttpError(
        401,
        "Please re-authenticate before managing your PIN.",
      );
    }

    await verifyActiveFirebaseSession(token, payload.sub, payload.auth_time, "transfer");

    // Demo display name, not KYC verified.

    const name =
      typeof payload.name === "string"
        ? payload.name
        : "";

    const emailLabel =
      typeof payload.email === "string"
        ? payload.email.split("@")[0]
        : "";

    const clean = (value: string) =>
      value
        .replace(
          /[\u0000-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]/g,
          "",
        )
        .trim()
        .slice(0, 60);

    const firebase = payload.firebase as {
      sign_in_provider?: unknown;
    } | undefined;

    return {
      uid: payload.sub,

      qrDisplayName:
        clean(name) ||
        clean(emailLabel) ||
        "FineTech User",

      authTime: payload.auth_time,

      signInProvider:
        typeof firebase?.sign_in_provider === "string"
          ? firebase.sign_in_provider
          : "",

      email:
        typeof payload.email === "string"
          ? payload.email
          : "",
    };
  } catch (error) {
    if (error instanceof HttpError) {
      throw error;
    }

    throw new HttpError(
      401,
      "Invalid or expired Firebase login.",
    );
  }
}

// ========================================
// GOOGLE SERVICE ACCOUNT OAUTH TOKEN
// ========================================

let cachedGoogleToken: string | null = null;
let googleTokenExpiresAt = 0;
let pendingGoogleToken: Promise<string> | null = null;

async function googleAccessToken(): Promise<string> {
  if (cachedGoogleToken && Date.now() < googleTokenExpiresAt) {
    return cachedGoogleToken;
  }

  if (pendingGoogleToken) return pendingGoogleToken;

  pendingGoogleToken = fetchGoogleAccessToken();

  try {
    return await pendingGoogleToken;
  } finally {
    pendingGoogleToken = null;
  }
}

async function fetchGoogleAccessToken(): Promise<string> {
  const privateKey = await importPKCS8(
    serviceAccount.private_key,
    "RS256",
  );

  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/datastore",
  })
    .setProtectedHeader({
      alg: "RS256",
      typ: "JWT",
    })
    .setIssuer(serviceAccount.client_email)
    .setSubject(serviceAccount.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt()
    .setExpirationTime("55m")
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
    },
  );

  if (!response.ok) {
    throw new Error("Google OAuth request failed.");
  }

  const data = await response.json();

  if (typeof data.access_token !== "string" || !data.access_token ||
      typeof data.expires_in !== "number" || !Number.isFinite(data.expires_in)) {
    throw new HttpError(503, "Google authorization unavailable.");
  }

  cachedGoogleToken = data.access_token;

  googleTokenExpiresAt =
    Date.now() + Math.max(0, data.expires_in - 60) * 1000;

  return data.access_token as string;
}

// ========================================
// FIRESTORE REST HELPERS
// ========================================

function docName(path: string): string {
  return `${database}/documents/${path}`;
}

function field(
  document: FirestoreDoc,
  key: string,
): string | number | undefined {
  const value = document.fields?.[key];

  if (!value) return undefined;

  if (value.stringValue !== undefined) {
    return value.stringValue;
  }

  if (value.integerValue !== undefined) {
    return Number(value.integerValue);
  }

  return value.doubleValue;
}

function textField(value: string): FirestoreValue {
  return { stringValue: value };
}

function intField(value: number): FirestoreValue {
  return { integerValue: String(value) };
}

// ========================================
// READ FIRESTORE DOCUMENT
// ========================================

async function readDoc(
  token: string,
  path: string,
  transaction?: string,
): Promise<FirestoreDoc | null> {
  const suffix = transaction
    ? `?transaction=${encodeURIComponent(transaction)}`
    : "";

  const response = await boundedFetch(
    `${apiBase}/documents/${path}${suffix}`,
    {
      headers: {
        Authorization: `Bearer ${token}`,
      },
    },
  );

  if (response.status === 404) {
    return null;
  }

  if (!response.ok) {
    throw new Error(
      `Firestore read failed (${response.status}).`,
    );
  }

  return await response.json();
}

// ========================================
// BEGIN FIRESTORE TRANSACTION
// ========================================

async function beginTransaction(
  token: string,
): Promise<string> {
  const response = await boundedFetch(
    `${apiBase}/documents:beginTransaction`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({}),
    },
  );

  if (!response.ok) {
    throw new Error(
      "Could not start Firestore transaction.",
    );
  }

  const data = await response.json();

  return data.transaction as string;
}

// ========================================
// ROLLBACK FIRESTORE TRANSACTION
// ========================================

async function rollbackTransaction(
  token: string,
  transaction: string,
): Promise<void> {
  try {
    await boundedFetch(
      `${apiBase}/documents:rollback`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ transaction }),
      },
    );
  } catch (_) {
    // Best-effort cleanup.
    // Do not hide the original error.
  }
}

// ========================================
// COMMIT FIRESTORE TRANSACTION
// ========================================

async function commit(
  token: string,
  writes: unknown[],
  transaction?: string,
): Promise<number> {
  const response = await boundedFetch(
    `${apiBase}/documents:commit`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        writes,
        ...(transaction ? { transaction } : {}),
      }),
    },
  );

  if (response.status === 409) {
    return 409;
  }

  if (!response.ok) {
    const error = await response.json()
      .catch(() => null);

    if (
      error?.error?.status === "ABORTED" ||
      error?.error?.status === "FAILED_PRECONDITION"
    ) {
      return 409;
    }

    throw new Error(
      `Firestore commit failed (${response.status}).`,
    );
  }

  return 200;
}

// ========================================
// CREATE FIRESTORE DOCUMENT
// ========================================

function createWrite(
  path: string,
  fields: Record<string, FirestoreValue>,
) {
  return {
    update: {
      name: docName(path),
      fields,
    },
    currentDocument: {
      exists: false,
    },
  };
}

// ========================================
// UPDATE ACCOUNT BALANCE
// ========================================

function updateBalanceWrite(
  path: string,
  amount: number,
) {
  return {
    update: {
      name: docName(path),
      fields: {
        balance: intField(amount),
      },
    },
    updateMask: {
      fieldPaths: ["balance"],
    },
    currentDocument: {
      exists: true,
    },
  };
}

// ========================================
// STEP 9: TRANSACTION PIN CONFIGURATION
// ========================================

const PIN_MAX_ATTEMPTS = 5;

const PIN_LOCK_DURATION = 15 * 60 * 1000;

const PIN_ITERATIONS = 600000;

const encoder = new TextEncoder();

function pinPath(uid: string): string {
  return `transactionPins/${uid}`;
}

// ========================================
// VALIDATE TRANSACTION PIN
// ========================================

function validatePin(pin: unknown): string {
  if (
    typeof pin !== "string" ||
    !/^[0-9]{6}$/.test(pin)
  ) {
    throw new HttpError(
      400,
      "Enter a valid 6-digit transaction PIN.",
    );
  }

  return pin;
}

// ========================================
// REJECT WEAK TRANSACTION PINS
// ========================================

function validateNewPin(value: unknown): string {
  const pin = validatePin(value);

  const weakPins = [
    "123456",
    "654321",
    "112233",
    "121212",
    "123123",
  ];

  fail(
    /^(\d)\1{5}$/.test(pin) ||
      weakPins.includes(pin),
    400,
    "Please choose a stronger PIN.",
  );

  return pin;
}

// ========================================
// BASE64 HELPERS
// ========================================

function toBase64(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes));
}

// ========================================
// STEP 9F.4: DENO TYPESCRIPT COMPATIBILITY
// FIXED ALL FIVE BUFFER SOURCE ERRORS
// ========================================

function fromBase64(
  value: string,
): Uint8Array<ArrayBuffer> {
  const decoded = atob(value);

  const bytes = new Uint8Array(
    new ArrayBuffer(decoded.length),
  );

  for (let i = 0; i < decoded.length; i++) {
    bytes[i] = decoded.charCodeAt(i);
  }

  return bytes;
}

// ========================================
// GENERATE PIN SALT
// ========================================

function generatePinSalt(): string {
  return toBase64(
    crypto.getRandomValues(
      new Uint8Array(16),
    ),
  );
}

// ========================================
// PBKDF2 PIN HASHING
// ========================================

async function derivePin(
  pin: string,
  salt: string,
): Promise<ArrayBuffer> {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(pin),
    "PBKDF2",
    false,
    ["deriveBits"],
  );

  return await crypto.subtle.deriveBits(
    {
      name: "PBKDF2",
      hash: "SHA-256",
      salt: fromBase64(salt),
      iterations: PIN_ITERATIONS,
    },
    key,
    256,
  );
}

// ========================================
// LOAD SECRET PIN PEPPER
// ========================================

async function getPinPepperKey() {
  const pepper = Deno.env.get(
    "TRANSACTION_PIN_PEPPER",
  );

  if (!pepper) {
    throw new Error("PIN pepper is missing.");
  }

  const bytes = fromBase64(pepper);

  if (bytes.length !== 32) {
    throw new Error("Invalid PIN pepper.");
  }

  return await crypto.subtle.importKey(
    "raw",
    bytes,
    {
      name: "HMAC",
      hash: "SHA-256",
    },
    false,
    ["sign", "verify"],
  );
}

// ========================================
// GENERATE PROTECTED PIN HASH
// ========================================

async function hashPin(
  pin: string,
  salt: string,
): Promise<string> {
  const derived = await derivePin(pin, salt);

  const pepperKey = await getPinPepperKey();

  const result = await crypto.subtle.sign(
    "HMAC",
    pepperKey,
    derived,
  );

  return toBase64(new Uint8Array(result));
}

// ========================================
// COMPARE TRANSACTION PIN
// ========================================

async function comparePin(
  pin: string,
  salt: string,
  storedHash: string,
): Promise<boolean> {
  const derived = await derivePin(pin, salt);

  const pepperKey = await getPinPepperKey();

  return await crypto.subtle.verify(
    "HMAC",
    pepperKey,
    fromBase64(storedHash),
    derived,
  );
}

// ========================================
// PIN DATABASE OPERATIONS
// ========================================

function pinRecordWrite(
  uid: string,
  pinHash: string,
  salt: string,
  failedAttempts: number,
  lockedUntil: number,
  existing?: FirestoreDoc,
) {
  if (existing && !existing.updateTime) {
    throw new Error("Invalid PIN record.");
  }

  return {
    update: {
      name: docName(pinPath(uid)),
      fields: {
        ownerUid: textField(uid),
        pinHash: textField(pinHash),
        salt: textField(salt),
        failedAttempts: intField(failedAttempts),
        lockedUntil: intField(lockedUntil),
        updatedAt: {
          timestampValue: new Date().toISOString(),
        },
      },
    },

    currentDocument: existing
      ? { updateTime: existing.updateTime }
      : { exists: false },
  };
}

// ========================================
// GET TRANSACTION PIN STATUS
// ========================================

async function getPinStatus(
  uid: string,
  token: string,
) {
  const record = await readDoc(
    token,
    pinPath(uid),
  );

  if (record) {
    fail(
      field(record, "ownerUid") !== uid,
      403,
      "Invalid PIN owner.",
    );
  }

  const lockedUntil = record
    ? Number(field(record, "lockedUntil") ?? 0)
    : 0;

  return {
    hasPin: record !== null,
    isLocked: lockedUntil > Date.now(),
    lockedUntil,
  };
}

// ========================================
// CREATE TRANSACTION PIN
// ========================================

async function createTransactionPin(
  uid: string,
  token: string,
  body: {
    pin: unknown;
    confirmPin: unknown;
  },
) {
  const pin = validateNewPin(body.pin);

  fail(
    pin !== body.confirmPin,
    400,
    "PINs do not match.",
  );

  const existing = await readDoc(
    token,
    pinPath(uid),
  );

  fail(
    existing !== null,
    409,
    "Transaction PIN already exists.",
  );

  const salt = generatePinSalt();

  const pinHash = await hashPin(pin, salt);

  const result = await commit(token, [
    pinRecordWrite(
      uid,
      pinHash,
      salt,
      0,
      0,
    ),
  ]);

  fail(
    result !== 200,
    409,
    "PIN already created. Check PIN status.",
  );

  return {
    success: true,
    message: "Transaction PIN created successfully.",
  };
}

// ========================================
// VERIFY TRANSACTION PIN
// ========================================

async function checkTransactionPin(
  uid: string,
  value: unknown,
  record: FirestoreDoc | null,
) {
  if (!record) {
    throw new HttpError(
      403,
      "Create your transaction PIN first.",
    );
  }

  const pin = validatePin(value);

  fail(
    field(record, "ownerUid") !== uid,
    403,
    "Invalid PIN owner.",
  );

  const now = Date.now();

  const lockedUntil = Number(
    field(record, "lockedUntil") ?? 0,
  );

  fail(
    lockedUntil > now,
    429,
    "Too many attempts. Try again later.",
  );

  const salt = String(
    field(record, "salt"),
  );

  const storedHash = String(
    field(record, "pinHash"),
  );

  const valid = await comparePin(
    pin,
    salt,
    storedHash,
  );

  if (valid) {
    return {
      valid: true,
      locked: false,
      write: pinRecordWrite(
        uid,
        storedHash,
        salt,
        0,
        0,
        record,
      ),
    };
  }

  // Reset failed attempts after lock expiry.

  const previousAttempts = lockedUntil > 0
    ? 0
    : Number(
        field(record, "failedAttempts") ?? 0,
      );

  const attempts = previousAttempts + 1;

  const locked = attempts >= PIN_MAX_ATTEMPTS;

  return {
    valid: false,
    locked,
    write: pinRecordWrite(
      uid,
      storedHash,
      salt,
      attempts,
      locked ? now + PIN_LOCK_DURATION : 0,
      record,
    ),
  };
}

// ========================================
// WRONG PIN ERROR
// ========================================

function throwWrongPin(locked: boolean): never {
  if (locked) {
    throw new HttpError(
      429,
      "PIN locked for 15 minutes.",
    );
  }

  throw new HttpError(
    403,
    "Incorrect transaction PIN.",
  );
}

// ========================================
// CHANGE TRANSACTION PIN
// ========================================

async function changeTransactionPin(
  uid: string,
  token: string,
  body: {
    oldPin: unknown;
    newPin: unknown;
    confirmPin: unknown;
  },
) {
  const newPin = validateNewPin(body.newPin);

  fail(
    newPin !== body.confirmPin,
    400,
    "New PINs do not match.",
  );

  fail(
    newPin === body.oldPin,
    400,
    "Choose a different PIN.",
  );

  for (let attempt = 0; attempt < 3; attempt++) {
    const record = await readDoc(
      token,
      pinPath(uid),
    );

    const check = await checkTransactionPin(
      uid,
      body.oldPin,
      record,
    );

    if (!check.valid) {
      const result = await commit(
        token,
        [check.write],
      );

      if (result === 409) continue;

      throwWrongPin(check.locked);
    }

    const salt = generatePinSalt();

    const pinHash = await hashPin(
      newPin,
      salt,
    );

    const result = await commit(token, [
      pinRecordWrite(
        uid,
        pinHash,
        salt,
        0,
        0,
        record!,
      ),
    ]);

    if (result === 409) continue;

    return {
      success: true,
      message: "Transaction PIN changed successfully.",
    };
  }

  throw new HttpError(
    409,
    "PIN record is busy. Try again.",
  );
}

// ========================================
// STEP 9F: FORGOT TRANSACTION PIN
// EMAIL OTP + RECENT AUTHENTICATION
// ========================================

const RECOVERY_TTL = 10 * 60 * 1000;

const RECOVERY_RESEND_DELAY = 60 * 1000;

const RECOVERY_WINDOW = 60 * 60 * 1000;

const RECOVERY_MAX_SENDS = 3;

const RECOVERY_MAX_ATTEMPTS = 5;

type VerifiedRecoveryUser = {
  uid: string;
  email: string;
  authTime: number;
};

function recoveryPath(uid: string): string {
  return `pinRecoveryRequests/${uid}`;
}

// ========================================
// LOAD RECOVERY SECRETS
// ========================================

function recoverySecret(name: string): string {
  const value = Deno.env.get(name);

  if (!value) {
    throw new Error(
      `Missing recovery configuration: ${name}`,
    );
  }

  return value;
}

// ========================================
// VERIFY CURRENT FIREBASE ACCOUNT
// ========================================

async function getRecoveryUser(
  request: Request,
  identity: {
    uid: string;
    authTime: number;
    signInProvider: string;
    email: string;
  },
): Promise<VerifiedRecoveryUser> {
  fail(
    identity.signInProvider !== "password",
    403,
    "Sign in with your account password first.",
  );

  const apiKey = recoverySecret(
    "FIREBASE_WEB_API_KEY",
  );

  const response = await boundedFetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        idToken: request.headers
          .get("authorization")!.slice(7),
      }),
      signal: AbortSignal.timeout(10000),
    },
  );

  if (!response.ok) {
    if (
      response.status === 400 ||
      response.status === 401 ||
      response.status === 403
    ) {
      throw new HttpError(
        401,
        "Unable to verify your account. Sign in again.",
      );
    }

    throw new HttpError(
      503,
      "Account verification is temporarily unavailable.",
    );
  }

  const data = await response.json();

  const user = data.users?.[0];

  fail(
    !user ||
      user.localId !== identity.uid ||
      user.disabled === true,
    401,
    "Your account session is no longer valid.",
  );

  const validSince = Number(
    user.validSince ?? 0,
  );

  fail(
    !Number.isFinite(validSince) ||
      identity.authTime < validSince,
    401,
    "Your account session has expired. Sign in again.",
  );

  fail(
    typeof user.email !== "string" ||
      !user.email ||
      user.email !== identity.email,
    401,
    "Your email has changed. Sign in again.",
  );

  fail(
    user.emailVerified !== true,
    403,
    "Verify your registered email before resetting your PIN.",
  );

  fail(
    !Array.isArray(user.providerUserInfo) ||
      !user.providerUserInfo.some(
        (p: { providerId?: string }) =>
          p.providerId === "password",
      ),
    403,
    "Email/password authentication is required.",
  );

  return {
    uid: identity.uid,
    email: user.email,
    authTime: identity.authTime,
  };
}

// ========================================
// GENERATE SECURE 8-DIGIT OTP
// ========================================

function makeRecoveryOtp(): string {
  const range = 100000000;

  const limit =
    Math.floor(0x100000000 / range) * range;

  let n: number;

  do {
    n = crypto.getRandomValues(
      new Uint32Array(1),
    )[0];
  } while (n >= limit);

  return String(n % range).padStart(8, "0");
}

// ========================================
// RECOVERY HMAC KEY
// ========================================

async function recoveryHmacKey(): Promise<CryptoKey> {
  const bytes = fromBase64(
    recoverySecret("PIN_RECOVERY_PEPPER"),
  );

  if (bytes.length !== 32) {
    throw new Error("Invalid recovery pepper.");
  }

  return await crypto.subtle.importKey(
    "raw",
    bytes,
    {
      name: "HMAC",
      hash: "SHA-256",
    },
    false,
    ["sign", "verify"],
  );
}

// ========================================
// PIN VERSION FINGERPRINT
// ========================================

async function recoveryPinVersion(
  pinHash: string,
): Promise<string> {
  return toBase64(
    new Uint8Array(
      await crypto.subtle.digest(
        "SHA-256",
        encoder.encode(pinHash),
      ),
    ),
  );
}

// ========================================
// RECOVERY OTP MESSAGE
// ========================================

function recoveryOtpMessage(
  uid: string,
  email: string,
  challengeId: string,
  otp: string,
) {
  return encoder.encode(
    JSON.stringify([
      "finetech-pin-reset-v1",
      uid,
      email,
      challengeId,
      otp,
    ]),
  );
}

// ========================================
// HASH RECOVERY OTP
// ========================================

async function hashRecoveryOtp(
  uid: string,
  email: string,
  challengeId: string,
  otp: string,
): Promise<string> {
  const key = await recoveryHmacKey();

  return toBase64(
    new Uint8Array(
      await crypto.subtle.sign(
        "HMAC",
        key,
        recoveryOtpMessage(
          uid,
          email,
          challengeId,
          otp,
        ),
      ),
    ),
  );
}

// ========================================
// VERIFY RECOVERY OTP
// ========================================

async function verifyRecoveryOtp(
  uid: string,
  email: string,
  challengeId: string,
  otp: string,
  hash: string,
): Promise<boolean> {
  const key = await recoveryHmacKey();

  return await crypto.subtle.verify(
    "HMAC",
    key,
    fromBase64(hash),
    recoveryOtpMessage(
      uid,
      email,
      challengeId,
      otp,
    ),
  );
}

// ========================================
// RECOVERY DATABASE WRITE
// ========================================

function recoveryWrite(
  uid: string,
  fields: Record<string, FirestoreValue>,
  existing: FirestoreDoc | null,
) {
  if (existing && !existing.updateTime) {
    throw new Error("Invalid recovery record.");
  }

  return {
    update: {
      name: docName(recoveryPath(uid)),
      fields,
    },

    currentDocument: existing
      ? { updateTime: existing.updateTime }
      : { exists: false },
  };
}

// ========================================
// SEND OTP THROUGH BREVO EMAIL API
// ========================================

async function sendRecoveryOtp(
  email: string,
  otp: string,
): Promise<void> {
  const apiKey = recoverySecret(
    "BREVO_API_KEY",
  );

  const sender = recoverySecret(
    "PIN_RECOVERY_SENDER_EMAIL",
  );

  try {
    const response = await boundedFetch(
      "https://api.brevo.com/v3/smtp/email",
      {
        method: "POST",

        headers: {
          "api-key": apiKey,
          "Content-Type": "application/json",
          Accept: "application/json",
        },

        body: JSON.stringify({
          sender: {
            name: "FineTech Demo",
            email: sender,
          },

          to: [{ email }],

          subject:
            "FineTech Demo - Transaction PIN reset code",

          textContent:
            `Your FineTech Demo PIN reset code is ${otp}. It expires in 10 minutes. Never share this code or your PIN. If you did not request a reset, ignore this email.`,
        }),

        signal: AbortSignal.timeout(15000),
      },
    );

    if (!response.ok) {
      throw new Error(
        "Email provider rejected request.",
      );
    }
  } catch (_) {
    // Email delivery may have an uncertain outcome.
    // Never automatically resend.

    throw new HttpError(
      503,
      "Could not confirm email delivery. Wait one minute before requesting another code.",
    );
  }
}

// ========================================
// REQUEST TRANSACTION PIN RESET
// ========================================

async function requestPinReset(
  user: VerifiedRecoveryUser,
  token: string,
) {
  // Verify configuration before reserving a challenge.

  recoverySecret("BREVO_API_KEY");

  recoverySecret("PIN_RECOVERY_SENDER_EMAIL");

  await recoveryHmacKey();

  const { uid, email, authTime } = user;

  for (let retry = 0; retry < 3; retry++) {
    const pin = await readDoc(
      token,
      pinPath(uid),
    );

    fail(
      !pin,
      404,
      "Create a transaction PIN first.",
    );

    fail(
      field(pin!, "ownerUid") !== uid,
      403,
      "Invalid PIN owner.",
    );

    const originalPinHash = field(
      pin!,
      "pinHash",
    );

    if (
      typeof originalPinHash !== "string" ||
      !originalPinHash
    ) {
      throw new Error("Invalid PIN record.");
    }

    const existing = await readDoc(
      token,
      recoveryPath(uid),
    );

    if (existing) {
      fail(
        field(existing, "ownerUid") !== uid,
        403,
        "Invalid recovery owner.",
      );
    }

    const now = Date.now();

    const lastSentAt = existing
      ? Number(
          field(existing, "lastSentAt") ?? 0,
        )
      : 0;

    let windowStart = existing
      ? Number(
          field(existing, "windowStart") ?? 0,
        )
      : 0;

    let sendCount = existing
      ? Number(
          field(existing, "sendCount") ?? 0,
        )
      : 0;

    // One-minute resend cooldown.

    fail(
      now - lastSentAt < RECOVERY_RESEND_DELAY,
      429,
      "Wait one minute before requesting another code.",
    );

    // Reset hourly request window.

    if (
      now - windowStart >= RECOVERY_WINDOW ||
      windowStart === 0
    ) {
      windowStart = now;
      sendCount = 0;
    }

    fail(
      sendCount >= RECOVERY_MAX_SENDS,
      429,
      "Too many reset requests. Try again later.",
    );

    const challengeId = crypto.randomUUID();

    const otp = makeRecoveryOtp();

    const otpHash = await hashRecoveryOtp(
      uid,
      email,
      challengeId,
      otp,
    );

    const expiresAt = now + RECOVERY_TTL;

    const fields: Record<string, FirestoreValue> = {
      ownerUid: textField(uid),

      challengeId: textField(challengeId),

      email: textField(email),

      otpHash: textField(otpHash),

      pinVersion: textField(
        await recoveryPinVersion(originalPinHash),
      ),

      authTime: intField(authTime),

      expiresAt: intField(expiresAt),

      failedAttempts: intField(0),

      status: textField("pending"),

      lastSentAt: intField(now),

      windowStart: intField(windowStart),

      sendCount: intField(sendCount + 1),
    };

    const result = await commit(token, [
      recoveryWrite(
        uid,
        fields,
        existing,
      ),
    ]);

    if (result === 409) continue;

    // Send OTP after creating recovery record.

    await sendRecoveryOtp(email, otp);

    return {
      success: true,
      challengeId,
      expiresAt,
      resendAfter: now + RECOVERY_RESEND_DELAY,
    };
  }

  throw new HttpError(
    409,
    "Recovery is busy. Try again.",
  );
}

// ========================================
// RESET TRANSACTION PIN
// ========================================

async function resetTransactionPin(
  user: VerifiedRecoveryUser,
  token: string,
  body: {
    challengeId: unknown;
    otp: unknown;
    newPin: unknown;
    confirmPin: unknown;
  },
) {
  const { uid, email, authTime } = user;

  // Validate recovery challenge ID.

  if (
    typeof body.challengeId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(body.challengeId)
  ) {
    throw new HttpError(
      400,
      "Invalid recovery request.",
    );
  }

  // Validate 8-digit OTP.

  if (
    typeof body.otp !== "string" ||
    !/^[0-9]{8}$/.test(body.otp)
  ) {
    throw new HttpError(
      400,
      "Enter the 8-digit email verification code.",
    );
  }

  const newPin = validateNewPin(body.newPin);

  fail(
    newPin !== body.confirmPin,
    400,
    "New PINs do not match.",
  );

  for (let retry = 0; retry < 3; retry++) {
    const recovery = await readDoc(
      token,
      recoveryPath(uid),
    );

    if (!recovery) {
      throw new HttpError(
        404,
        "Request a new recovery code first.",
      );
    }

    // Validate recovery ownership.

    fail(
      field(recovery, "ownerUid") !== uid ||
        field(recovery, "email") !== email ||
        field(recovery, "challengeId") !==
          body.challengeId,
      403,
      "Invalid or replaced recovery request.",
    );

    // Prevent OTP reuse.

    if (field(recovery, "status") === "used") {
      throw new HttpError(
        409,
        "This recovery code was already used. Check your PIN or request a new code.",
      );
    }

    fail(
      field(recovery, "status") !== "pending",
      429,
      "Recovery code is locked. Request a new code later.",
    );

    // Validate OTP expiry.

    fail(
      Number(field(recovery, "expiresAt")) <= Date.now(),
      400,
      "Recovery code expired. Request a new code.",
    );

    // Require recent authentication.

    fail(
      authTime < Number(field(recovery, "authTime")),
      401,
      "Re-authenticate before resetting your PIN.",
    );

    const attempts = Number(
      field(recovery, "failedAttempts") ?? 0,
    );

    fail(
      attempts >= RECOVERY_MAX_ATTEMPTS,
      429,
      "Too many incorrect recovery codes.",
    );

    const hash = field(
      recovery,
      "otpHash",
    );

    if (
      typeof hash !== "string" ||
      !hash ||
      !recovery.fields
    ) {
      throw new Error("Invalid OTP record.");
    }

    const valid = await verifyRecoveryOtp(
      uid,
      email,
      body.challengeId,
      body.otp,
      hash,
    );

    // ========================================
    // INCORRECT OTP
    // ========================================

    if (!valid) {
      const nextAttempts = attempts + 1;

      const locked =
        nextAttempts >= RECOVERY_MAX_ATTEMPTS;

      const result = await commit(token, [
        recoveryWrite(
          uid,
          {
            ...recovery.fields,

            failedAttempts:
              intField(nextAttempts),

            status: textField(
              locked ? "locked" : "pending",
            ),

            ...(locked
              ? {
                  otpHash: textField(""),
                  pinVersion: textField(""),
                }
              : {}),
          },
          recovery,
        ),
      ]);

      if (result === 409) continue;

      throw new HttpError(
        locked ? 429 : 403,

        locked
          ? "Too many incorrect recovery codes. Request a new code later."
          : "Incorrect email verification code.",
      );
    }

    // ========================================
    // CORRECT OTP: LOAD CURRENT PIN
    // ========================================

    const pin = await readDoc(
      token,
      pinPath(uid),
    );

    fail(
      !pin ||
        field(pin!, "ownerUid") !== uid,
      403,
      "Invalid PIN record.",
    );

    const oldHash = field(
      pin!,
      "pinHash",
    );

    const oldSalt = field(
      pin!,
      "salt",
    );

    if (
      typeof oldHash !== "string" ||
      typeof oldSalt !== "string"
    ) {
      throw new Error("Invalid PIN record.");
    }

    // Invalidate challenge if PIN changed elsewhere.

    fail(
      await recoveryPinVersion(oldHash) !==
        field(recovery, "pinVersion"),
      409,
      "Your PIN has changed. Request a new recovery code.",
    );

    // Prevent reuse of previous PIN.

    fail(
      await comparePin(newPin, oldSalt, oldHash),
      400,
      "Choose a different PIN from your previous PIN.",
    );

    // Generate fresh salt and protected PIN hash.

    const salt = generatePinSalt();

    const pinHash = await hashPin(
      newPin,
      salt,
    );

    fail(
      Number(field(recovery, "expiresAt")) <= Date.now(),
      400,
      "Recovery code expired. Request a new code.",
    );

    // ========================================
    // ATOMIC PIN RESET + OTP CONSUMPTION
    // ========================================

    const result = await commit(token, [
      // Replace old PIN and clear failed attempts.

      pinRecordWrite(
        uid,
        pinHash,
        salt,
        0,
        0,
        pin!,
      ),

      // Consume OTP in the same atomic commit.

      recoveryWrite(
        uid,
        {
          ...recovery.fields,

          status: textField("used"),

          otpHash: textField(""),

          pinVersion: textField(""),

          consumedAt: intField(Date.now()),
        },
        recovery,
      ),
    ]);

    if (result === 409) continue;

    return {
      success: true,
      message: "Transaction PIN reset successfully.",
    };
  }

  throw new HttpError(
    409,
    "Recovery is busy. Check PIN settings before retrying.",
  );
}

// ========================================
// STEP 8: FINETECH TRANSFER CODE
// ========================================

async function makeTransferCode(
  uid: string,
): Promise<string> {
  const bytes = new TextEncoder().encode(uid);

  const digest = await crypto.subtle.digest(
    "SHA-256",
    bytes,
  );

  const hex = [...new Uint8Array(digest)]
    .map(
      (byte) =>
        byte.toString(16).padStart(2, "0"),
    )
    .join("")
    .toUpperCase();

  return `FT${hex.substring(0, 22)}`;
}

// ========================================
// REGISTER TRANSFER CODE & QR DISPLAY NAME
// ========================================

async function myCode(
  uid: string,
  token: string,
  qrDisplayName?: string,
) {
  const account = await readDoc(
    token,
    `accounts/${uid}`,
  );

  fail(
    !account,
    404,
    "Open Dashboard to create account.",
  );

  fail(
    field(account!, "ownerUid") !== uid,
    403,
    "Invalid account owner.",
  );

  const code = await makeTransferCode(uid);

  const codePath = `transferCodes/${code}`;

  const existing = await readDoc(
    token,
    codePath,
  );

  if (existing) {
    fail(
      field(existing, "ownerUid") !== uid,
      409,
      "Transfer code conflict.",
    );
  } else {
    const result = await commit(token, [
      createWrite(codePath, {
        ownerUid: textField(uid),
      }),
    ]);

    if (result === 409) {
      const winner = await readDoc(
        token,
        codePath,
      );

      fail(
        !winner ||
          field(winner, "ownerUid") !== uid,
        409,
        "Transfer code conflict.",
      );
    }
  }

  // ========================================
  // STEP 10: REGISTER QR DISPLAY NAME
  // ========================================

  if (qrDisplayName !== undefined) {
    let registered = false;

    for (let attempt = 0; attempt < 3; attempt++) {
      const record = await readDoc(
        token,
        codePath,
      );

      fail(
        !record ||
          field(record!, "ownerUid") !== uid,
        409,
        "Transfer code conflict.",
      );

      const existingName = field(
        record!,
        "qrDisplayName",
      );

      if (
        typeof existingName === "string" &&
        existingName.trim()
      ) {
        registered = true;
        break;
      }

      if (!record?.updateTime) {
        throw new Error(
          "Invalid transfer code record.",
        );
      }

      const result = await commit(token, [
        {
          update: {
            name: docName(codePath),

            fields: {
              qrDisplayName:
                textField(qrDisplayName),
            },
          },

          updateMask: {
            fieldPaths: ["qrDisplayName"],
          },

          currentDocument: {
            updateTime: record.updateTime,
          },
        },
      ]);

      if (result === 200) {
        registered = true;
        break;
      }
    }

    fail(
      !registered,
      409,
      "Unable to register QR. Please refresh.",
    );
  }

  return {
    transferCode: code,
    currency: "PKR",
  };
}

// ========================================
// STEP 10C: VERIFY QR RECIPIENT
// ========================================

function validateQrMapping(
  uid: string,
  mapping: FirestoreDoc | null,
) {
  if (!mapping) {
    throw new HttpError(
      404,
      "Recipient code not registered.",
    );
  }

  const receiverUid = field(
    mapping,
    "ownerUid",
  );

  if (
    typeof receiverUid !== "string" ||
    !receiverUid ||
    receiverUid === uid
  ) {
    throw new HttpError(
      400,
      "You cannot pay your own QR or an invalid recipient.",
    );
  }

  const name = field(
    mapping,
    "qrDisplayName",
  );

  if (
    typeof name !== "string" ||
    !name.trim()
  ) {
    throw new HttpError(
      404,
      "Ask the recipient to reopen Receive Money and refresh their QR.",
    );
  }

  return {
    receiverUid,
    name,
  };
}

// ========================================
// RESOLVE QR PAYMENT RECIPIENT
// ========================================

async function resolveQrRecipient(
  uid: string,
  token: string,
  code: unknown,
) {
  if (
    typeof code !== "string" ||
    code.length !== 24 ||
    !/^FT[A-F0-9]{22}$/.test(code)
  ) {
    throw new HttpError(
      400,
      "Invalid FineTech payment code.",
    );
  }

  const mapping = await readDoc(
    token,
    `transferCodes/${code}`,
  );

  const { receiverUid, name } =
    validateQrMapping(uid, mapping);

  const account = await readDoc(
    token,
    `accounts/${receiverUid}`,
  );

  if (
    !account ||
    field(account, "ownerUid") !== receiverUid ||
    field(account, "currency") !== "PKR"
  ) {
    throw new HttpError(
      404,
      "Recipient account unavailable.",
    );
  }

  return {
    transferCode: code,
    recipientName: name,
    currency: "PKR",
  };
}

// ========================================
// CHECK PREVIOUS TRANSFER STATUS
// ========================================

async function transferStatus(
  uid: string,
  token: string,
  requestId: string,
) {
  const record = await readDoc(
    token,
    `accounts/${uid}/transferRequests/${requestId}`,
  );

  if (!record) {
    return {
      status: "not_found",
    };
  }

  return requestResult(record);
}

// ========================================
// RETURN TRANSFER REQUEST RESULT
// ========================================

function requestResult(record: FirestoreDoc) {
  if (field(record, "status") === "cancelled") {
    return {
      status: "cancelled",
    };
  }

  return {
    status: "completed",
    transferId: field(record, "transferId"),
    amount: field(record, "amount"),
    recipientName: field(record, "recipientName"),
    currency: "PKR",
  };
}

// ========================================
// CANCEL PENDING TRANSFER
// ========================================

async function cancelTransfer(
  uid: string,
  token: string,
  requestId: string,
) {
  const path =
    `accounts/${uid}/transferRequests/${requestId}`;

  for (let attempt = 0; attempt < 5; attempt++) {
    const tx = await beginTransaction(token);

    let committed = false;

    try {
      const existing = await readDoc(
        token,
        path,
        tx,
      );

      // Never cancel an already completed transfer.

      if (existing) {
        return requestResult(existing);
      }

      const result = await commit(
        token,
        [
          createWrite(path, {
            status: textField("cancelled"),

            createdAt: {
              timestampValue:
                new Date().toISOString(),
            },
          }),
        ],
        tx,
      );

      if (result === 200) {
        committed = true;

        return {
          status: "cancelled",
        };
      }
    } finally {
      if (!committed) {
        await rollbackTransaction(
          token,
          tx,
        );
      }
    }
  }

  throw new HttpError(
    409,
    "Request is busy. Check transfer status.",
  );
}

// ========================================
// STEP 8 + 9 + 10
// SECURE NORMAL & QR MONEY TRANSFER
// ========================================

async function transferMoney(
  uid: string,
  token: string,
  body: TransferBody,
) {
  const isQr = body.action === "qrTransfer";
  const isDirect = isQr || body.action === "accountTransfer";

  const paymentMode =
    isQr ? "qr" : "beneficiary";

  // ========================================
  // VALIDATE BENEFICIARY ID
  // ========================================

  fail(
    typeof body.beneficiaryId !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/
        .test(body.beneficiaryId),
    400,
    "Invalid beneficiary.",
  );

  // Validate transfer code.

  fail(
    typeof body.expectedRecipientCode !== "string" ||
      body.expectedRecipientCode.length !== 24 ||
      !/^FT[A-F0-9]{22}$/
        .test(body.expectedRecipientCode),
    400,
    "Invalid transfer code.",
  );

  // Validate idempotency request ID.

  fail(
    typeof body.requestId !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
        .test(body.requestId),
    400,
    "Invalid request ID.",
  );

  // Validate transfer amount.

  fail(
    !Number.isSafeInteger(body.amount) ||
      body.amount < 1 ||
      body.amount > 50000,
    400,
    "Amount must be PKR 1 to 50,000.",
  );

  fail(
    isDirect &&
      body.beneficiaryId !==
        body.expectedRecipientCode,
    400,
    "Invalid direct recipient.",
  );

  const requestPath =
    `accounts/${uid}/transferRequests/${body.requestId}`;

  const beneficiaryPath =
    `users/${uid}/beneficiaries/${body.beneficiaryId}`;

  const senderPath =
    `accounts/${uid}`;

  const codePath =
    `transferCodes/${body.expectedRecipientCode}`;

  // Retry concurrent Firestore conflicts.

  for (let attempt = 0; attempt < 5; attempt++) {
    const tx = await beginTransaction(token);

    let committed = false;

    try {
      // ========================================
      // DUPLICATE TRANSFER PROTECTION
      // ========================================

      const previous = await readDoc(
        token,
        requestPath,
        tx,
      );

      if (previous) {
        if (field(previous, "status") === "cancelled") {
          return {
            status: "cancelled",
          };
        }

        fail(
          (field(previous, "paymentMode") ??
            "beneficiary") !== paymentMode ||

          field(previous, "beneficiaryId") !==
            body.beneficiaryId ||

          field(previous, "amount") !==
            body.amount ||

          field(previous, "recipientCode") !==
            body.expectedRecipientCode,

          409,
          "Request ID already used with different details.",
        );

        return {
          status: "completed",
          transferId: field(previous, "transferId"),
          amount: body.amount,
          currency: "PKR",
          recipientName: field(previous, "recipientName"),
        };
      }

      // ========================================
      // VERIFY TRANSACTION PIN
      // ========================================

      const pinRecord = await readDoc(
        token,
        pinPath(uid),
        tx,
      );

      const pinCheck = await checkTransactionPin(
        uid,
        body.pin,
        pinRecord,
      );

      // Store failed PIN attempts without moving money.

      if (!pinCheck.valid) {
        const pinResult = await commit(
          token,
          [pinCheck.write],
          tx,
        );

        if (pinResult === 409) continue;

        committed = true;

        throwWrongPin(pinCheck.locked);
      }

      // ========================================
      // NORMAL BENEFICIARY TRANSFER
      // ========================================

      let beneficiaryName = "FineTech User";

      if (!isDirect) {
        const beneficiary = await readDoc(
          token,
          beneficiaryPath,
          tx,
        );

        fail(
          !beneficiary,
          404,
          "Beneficiary not found.",
        );

        fail(
          field(beneficiary!, "ownerUid") !== uid,
          403,
          "Invalid beneficiary owner.",
        );

        fail(
          String(
            field(beneficiary!, "bankName") ?? "",
          )
            .trim()
            .toLowerCase() !== "finetech demo",
          400,
          "Only FineTech Demo payees are supported.",
        );

        fail(
          field(beneficiary!, "accountNumber") !==
            body.expectedRecipientCode,
          409,
          "Beneficiary changed. Review transfer again.",
        );

        beneficiaryName = String(
          field(beneficiary!, "name") ??
            "FineTech User",
        );
      }

      // ========================================
      // FIND RECIPIENT
      // ========================================

      const mapping = await readDoc(
        token,
        codePath,
        tx,
      );

      fail(
        !mapping,
        404,
        "Recipient code not registered.",
      );

      const receiverUid = field(
        mapping!,
        "ownerUid",
      );

      if (
        typeof receiverUid !== "string" ||
        !receiverUid ||
        receiverUid === uid
      ) {
        throw new HttpError(
          400,
          "Invalid recipient.",
        );
      }

      // Recheck QR recipient inside transaction.

      if (isDirect) {
        beneficiaryName =
          validateQrMapping(uid, mapping).name;
      }

      const receiverPath =
        `accounts/${receiverUid}`;

      // ========================================
      // READ SENDER AND RECEIVER ACCOUNTS
      // ========================================

      const sender = await readDoc(
        token,
        senderPath,
        tx,
      );

      const receiver = await readDoc(
        token,
        receiverPath,
        tx,
      );

      fail(
        !sender || !receiver,
        404,
        "Sender or recipient account not found.",
      );

      fail(
        field(sender!, "ownerUid") !== uid ||
          field(receiver!, "ownerUid") !== receiverUid,
        403,
        "Account ownership mismatch.",
      );

      fail(
        field(sender!, "currency") !== "PKR" ||
          field(receiver!, "currency") !== "PKR",
        400,
        "Unsupported currency.",
      );

      // ========================================
      // VALIDATE ACCOUNT BALANCES
      // ========================================

      const senderBalance = field(
        sender!,
        "balance",
      );

      const receiverBalance = field(
        receiver!,
        "balance",
      );

      if (
        typeof senderBalance !== "number" ||
        typeof receiverBalance !== "number"
      ) {
        throw new HttpError(
          400,
          "Invalid account balances.",
        );
      }

      fail(
        typeof senderBalance !== "number" ||
          typeof receiverBalance !== "number" ||
          !Number.isSafeInteger(senderBalance) ||
          !Number.isSafeInteger(receiverBalance) ||
          senderBalance < 0 ||
          receiverBalance < 0,
        400,
        "Invalid account balances.",
      );

      fail(
        senderBalance < body.amount,
        400,
        "Insufficient demo balance.",
      );

      const nextSender =
        senderBalance - body.amount;

      const nextReceiver =
        receiverBalance + body.amount;

      fail(
        !Number.isSafeInteger(nextReceiver) ||
          nextReceiver > 1000000000,
        400,
        "Recipient balance limit exceeded.",
      );

      const transferId = crypto.randomUUID();

      const recipientName = beneficiaryName;

      const now = new Date().toISOString();

      // ========================================
      // ATOMIC DEBIT + CREDIT + TRANSACTION
      // ========================================

      const writes = [
        // Reset failed PIN attempts.

        pinCheck.write,

        // Debit sender.

        updateBalanceWrite(
          senderPath,
          nextSender,
        ),

        // Credit receiver.

        updateBalanceWrite(
          receiverPath,
          nextReceiver,
        ),

        // ========================================
        // SENDER TRANSACTION HISTORY
        // ========================================

        createWrite(
          `users/${uid}/transactions/${transferId}`,
          {
            transferId: textField(transferId),

            type: textField("debit"),

            paymentMode: textField(paymentMode),

            amount: intField(body.amount),

            currency: textField("PKR"),

            counterpartyUid: textField(receiverUid),

            status: textField("completed"),

            createdAt: {
              timestampValue: now,
            },
          },
        ),

        // ========================================
        // RECEIVER TRANSACTION HISTORY
        // ========================================

        createWrite(
          `users/${receiverUid}/transactions/${transferId}`,
          {
            transferId: textField(transferId),

            type: textField("credit"),

            paymentMode: textField(paymentMode),

            amount: intField(body.amount),

            currency: textField("PKR"),

            counterpartyUid: textField(uid),

            status: textField("completed"),

            createdAt: {
              timestampValue: now,
            },
          },
        ),

        // ========================================
        // MAIN TRANSFER AUDIT RECORD
        // ========================================

        createWrite(
          `transfers/${transferId}`,
          {
            senderUid: textField(uid),

            receiverUid: textField(receiverUid),

            beneficiaryId:
              textField(body.beneficiaryId),

            paymentMode: textField(paymentMode),

            amount: intField(body.amount),

            currency: textField("PKR"),

            status: textField("completed"),

            requestId: textField(body.requestId),

            createdAt: {
              timestampValue: now,
            },
          },
        ),

        // ========================================
        // DUPLICATE REQUEST PROTECTION
        // ========================================

        createWrite(
          requestPath,
          {
            status: textField("completed"),

            beneficiaryId:
              textField(body.beneficiaryId),

            paymentMode: textField(paymentMode),

            recipientCode:
              textField(body.expectedRecipientCode),

            recipientName:
              textField(recipientName),

            transferId:
              textField(transferId),

            amount:
              intField(body.amount),

            createdAt: {
              timestampValue: now,
            },
          },
        ),
      ];

      // ========================================
      // COMMIT MONEY TRANSFER
      // ========================================

      const result = await commit(
        token,
        writes,
        tx,
      );

      if (result === 200) {
        committed = true;

        return {
          status: "completed",
          transferId,
          amount: body.amount,
          currency: "PKR",
          recipientName,
        };
      }
    } finally {
      if (!committed) {
        await rollbackTransaction(
          token,
          tx,
        );
      }
    }
  }

  throw new HttpError(
    409,
    "Account is busy. Check status before retrying.",
  );
}

// ========================================
// SUPABASE EDGE FUNCTION HTTP HANDLER
// ========================================

Deno.serve(async (request) => {
  // CORS preflight.

  if (request.method === "OPTIONS") {
    return json({}, 200);
  }

  // Accept POST requests only.

  if (request.method !== "POST") {
    return json(
      {
        error: "Method not allowed.",
      },
      405,
    );
  }

  try {
    const body = await readLimitedJson(request, 8192);

    // Require recent login for sensitive PIN operations.

    const requireRecentLogin =
      body.action === "createPin" ||
      body.action === "changePin" ||
      body.action === "requestPinReset" ||
      body.action === "resetPin";

    const identity = await verifyFirebaseUser(
      request,
      requireRecentLogin,
    );

    const { uid, qrDisplayName } = identity;

    const token = await googleAccessToken();

    // ========================================
    // STEP 9F: FORGOT PIN RECOVERY ACTIONS
    // ========================================

    if (
      body.action === "requestPinReset" ||
      body.action === "resetPin"
    ) {
      const user = await getRecoveryUser(
        request,
        identity,
      );

      return json(
        body.action === "requestPinReset"
          ? await requestPinReset(
              user,
              token,
            )
          : await resetTransactionPin(
              user,
              token,
              body,
            ),
      );
    }

    // ========================================
    // STEP 9: GET PIN STATUS
    // ========================================

    if (body.action === "pinStatus") {
      return json(
        await getPinStatus(
          uid,
          token,
        ),
      );
    }

    // ========================================
    // STEP 9: CREATE PIN
    // ========================================

    if (body.action === "createPin") {
      return json(
        await createTransactionPin(
          uid,
          token,
          body,
        ),
      );
    }

    // ========================================
    // STEP 9: CHANGE PIN
    // ========================================

    if (body.action === "changePin") {
      return json(
        await changeTransactionPin(
          uid,
          token,
          body,
        ),
      );
    }

    // ========================================
    // STEP 8 + STEP 10: GENERATE TRANSFER CODE
    // ========================================

    if (body.action === "myCode") {
      return json(
        await myCode(
          uid,
          token,
          body.publishQrName === true
            ? qrDisplayName
            : undefined,
        ),
      );
    }

    // ========================================
    // STEP 10: VERIFY QR RECIPIENT
    // ========================================

    if (body.action === "resolveQrRecipient") {
      return json(
        await resolveQrRecipient(
          uid,
          token,
          body.transferCode,
        ),
      );
    }

    // ========================================
    // CHECK STATUS OR CANCEL PENDING TRANSFER
    // ========================================

    if (
      body.action === "status" ||
      body.action === "cancelTransfer"
    ) {
      fail(
        typeof body.requestId !== "string" ||
          !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
            .test(body.requestId),
        400,
        "Invalid request ID.",
      );

      return json(
        body.action === "cancelTransfer"
          ? await cancelTransfer(
              uid,
              token,
              body.requestId,
            )
          : await transferStatus(
              uid,
              token,
              body.requestId,
            ),
      );
    }

    // ========================================
    // NORMAL & QR MONEY TRANSFER
    // ========================================

    if (
      body.action === "transfer" ||
      body.action === "qrTransfer" ||
      body.action === "accountTransfer"
    ) {
      return json(
        await transferMoney(
          uid,
          token,
          body as TransferBody,
        ),
      );
    }

    // Unknown action.

    return json(
      {
        error: "Unknown action.",
      },
      400,
    );
  } catch (error) {
    // Return controlled backend errors.

    if (error instanceof HttpError) {
      return json(
        {
          error: error.message,
        },
        error.statusCode,
      );
    }

    // Never print PINs, OTPs or credentials.

    console.error(
      "FineTech backend request failed",
    );

    return json(
      {
        error: "Secure transfer request failed.",
      },
      500,
    );
  }
});