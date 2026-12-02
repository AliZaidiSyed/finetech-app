import { HttpError, boundedFetch, verifyActiveFirebaseSession, readLimitedJson } from "../_shared/security.ts";

import {
  createRemoteJWKSet,
  jwtVerify,
} from "npm:jose@5.10.0";

import {
  createClient,
} from "npm:@supabase/supabase-js@2.49.4";

import {
  PDFDocument,
  StandardFonts,
  rgb,
} from "npm:pdf-lib@1.17.1";

// ========================================
// FINETECH STEP 11D
// SECURE TRANSACTION RECEIPTS
// ========================================

const FIREBASE_PROJECT_ID = "finetechapp-5eb35";

const RECEIPTS_BUCKET = "transaction_receipts";

const MAX_PDF_SIZE = 1024 * 1024;

const FIRESTORE_URL =
  `https://firestore.googleapis.com/v1/projects/` +
  `${FIREBASE_PROJECT_ID}/databases/(default)/documents`;

const firebaseKeys = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/" +
    "jwk/securetoken@system.gserviceaccount.com",
  ),
);

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

// ========================================
// SUPABASE ADMIN CLIENT
// ========================================

const supabaseUrl = Deno.env.get("SUPABASE_URL");

const serviceRoleKey = Deno.env.get(
  "SUPABASE_SERVICE_ROLE_KEY",
);

if (!supabaseUrl || !serviceRoleKey) {
  throw new Error(
    "Storage environment variables are missing.",
  );
}

const supabaseAdmin = createClient(
  supabaseUrl,
  serviceRoleKey,
  {
    global: { fetch: boundedFetch },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  },
);

// ========================================
// TYPES
// ========================================

type FirebaseIdentity = {
  uid: string;
  token: string;
};

type FirestoreValue = {
  stringValue?: string;
  integerValue?: string;
  doubleValue?: number;
  timestampValue?: string;
};

type FirestoreDocument = {
  fields?: Record<string, FirestoreValue>;
};

type TransactionRecord = {
  transferId: string;
  type: "credit" | "debit";
  paymentMode: "beneficiary" | "qr";
  amount: number;
  currency: "PKR";
  status: "completed";
  createdAt: Date;
};

// ========================================
// HTTP HELPERS
// ========================================



const responseHeaders = {
  "Access-Control-Allow-Origin": "*",

  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type",

  "Access-Control-Allow-Methods":
    "POST, OPTIONS",

  "Cache-Control": "private, no-store",

  "X-Content-Type-Options": "nosniff",
};

function json(
  data: unknown,
  status = 200,
): Response {
  return new Response(
    JSON.stringify(data),
    {
      status,

      headers: {
        ...responseHeaders,
        "Content-Type": "application/json",
      },
    },
  );
}

// ========================================
// VERIFY FIREBASE ID TOKEN
// ========================================

async function verifyFirebaseUser(
  request: Request,
): Promise<FirebaseIdentity> {
  const authorization =
    request.headers.get("authorization");

  if (!authorization?.startsWith("Bearer ")) {
    throw new HttpError(
      401,
      "Firebase login is required.",
    );
  }

  const token = authorization.slice(7).trim();

  if (!token) {
    throw new HttpError(
      401,
      "Firebase login is required.",
    );
  }

  try {
    const { payload } = await jwtVerify(
      token,
      firebaseKeys,
      {
        issuer:
          `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,

        audience: FIREBASE_PROJECT_ID,

        algorithms: ["RS256"],

        requiredClaims: [
          "sub",
          "iat",
          "exp",
          "auth_time",
        ],
      },
    );

    const now = Math.floor(Date.now() / 1000);

    if (
      typeof payload.sub !== "string" ||

      !/^[A-Za-z0-9_-]{1,128}$/.test(payload.sub) ||

      typeof payload.iat !== "number" ||

      payload.iat > now + 30 ||

      typeof payload.auth_time !== "number" ||

      !Number.isFinite(payload.auth_time) ||

      payload.auth_time > now + 30
    ) {
      throw new Error("Invalid Firebase claims.");
    }

    await verifyActiveFirebaseSession(token, payload.sub, payload.auth_time, "receipts");

    return {
      uid: payload.sub,
      token,
    };

  } catch (error) {
    if (error instanceof HttpError) throw error;

    throw new HttpError(401, "Invalid or expired Firebase login.");
  }
}

// ========================================
// READ USER'S OWN FIRESTORE TRANSACTION
// ========================================

async function readTransaction(
  identity: FirebaseIdentity,
  transactionId: string,
): Promise<TransactionRecord> {

  // UID comes from verified Firebase token.
  // It is never accepted from the request body.

  const path =
    `users/${encodeURIComponent(identity.uid)}` +
    `/transactions/${encodeURIComponent(transactionId)}`;

  const response = await boundedFetch(
    `${FIRESTORE_URL}/${path}`,
    {
      method: "GET",

      headers: {
        Authorization: `Bearer ${identity.token}`,
      },

      signal: AbortSignal.timeout(15000),
    },
  );

  // Firestore applies the existing user
  // ownership security rules.

  if (response.status === 401) {
    throw new HttpError(
      401,
      "Please login again.",
    );
  }

  if (response.status === 403) {
    throw new HttpError(
      403,
      "You cannot access this transaction.",
    );
  }

  if (response.status === 404) {
    throw new HttpError(
      404,
      "Transaction not found.",
    );
  }

  if (!response.ok) {
    throw new HttpError(
      503,
      "Unable to read transaction history.",
    );
  }

  const document =
    await response.json() as FirestoreDocument;

  const fields = document.fields ?? {};

  const transferId =
    fields.transferId?.stringValue;

  const type =
    fields.type?.stringValue;

  // Backward compatibility with old transfers.
  const paymentMode =
    fields.paymentMode?.stringValue ?? "beneficiary";

  const amount = Number(
    fields.amount?.integerValue ??
    fields.amount?.doubleValue,
  );

  const currency =
    fields.currency?.stringValue;

  const status =
    fields.status?.stringValue;

  const rawDate =
    fields.createdAt?.timestampValue;

  const createdAt = new Date(rawDate ?? "");

  // ========================================
  // VALIDATE TRANSACTION DATA
  // ========================================

  if (
    transferId !== transactionId ||

    (type !== "credit" && type !== "debit") ||

    (paymentMode !== "beneficiary" &&
      paymentMode !== "qr") ||

    !Number.isSafeInteger(amount) ||

    amount <= 0 ||

    currency !== "PKR" ||

    !Number.isFinite(createdAt.getTime())
  ) {
    throw new HttpError(
      422,
      "Invalid transaction data.",
    );
  }

  // Only completed transactions can have receipts.
  if (status !== "completed") {
    throw new HttpError(
      409,
      "Receipt is available only for completed transactions.",
    );
  }

  return {
    transferId,
    type,
    paymentMode,
    amount,
    currency: "PKR",
    status: "completed",
    createdAt,
  };
}

// ========================================
// GENERATE PDF ON TRUSTED SERVER
// ========================================

async function generateReceipt(
  transaction: TransactionRecord,
): Promise<Uint8Array> {

  const pdf = await PDFDocument.create();

  pdf.setTitle("Paymate Transaction Receipt");
  pdf.setAuthor("Paymate");
  pdf.setSubject("Virtual Funds Transaction Receipt");

  // A4 page.
  const page = pdf.addPage([
    595.28,
    841.89,
  ]);

  const regular = await pdf.embedFont(
    StandardFonts.Helvetica,
  );

  const bold = await pdf.embedFont(
    StandardFonts.HelveticaBold,
  );

  const navy = rgb(0.05, 0.06, 0.19);

  const purple = rgb(0.40, 0.21, 0.85);

  const green = rgb(0.03, 0.50, 0.36);

  const muted = rgb(0.39, 0.45, 0.55);

  const light = rgb(0.94, 0.96, 0.98);

  const white = rgb(1, 1, 1);

  const divider = rgb(0.87, 0.89, 0.92);

  const pageWidth = page.getWidth();

  const margin = 36;

  const contentWidth =
    pageWidth - margin * 2;

  const isCredit =
    transaction.type === "credit";

  const isQr =
    transaction.paymentMode === "qr";

  const title = isQr
    ? isCredit
      ? "QR Payment Received"
      : "QR Payment Sent"
    : isCredit
      ? "Money Received"
      : "Money Sent";

  const paymentMethod = isQr
    ? "QR Payment"
    : "Bank Transfer";

  const formattedAmount = new Intl.NumberFormat(
    "en-US",
  ).format(transaction.amount);

  const signedAmount =
    `${isCredit ? "+" : "-"} PKR ${formattedAmount}`;

  const formattedDate = new Intl.DateTimeFormat(
    "en-GB",
    {
      day: "2-digit",
      month: "short",
      year: "numeric",
      hour: "2-digit",
      minute: "2-digit",
      second: "2-digit",
      hourCycle: "h23",
      timeZone: "UTC",
    },
  ).format(transaction.createdAt);

  // ========================================
  // CENTERED TEXT HELPER
  // ========================================

  function centerText(
    text: string,
    y: number,
    size: number,
    color: ReturnType<typeof rgb>,
    useBold = false,
  ) {
    const font = useBold ? bold : regular;

    const width =
      font.widthOfTextAtSize(text, size);

    page.drawText(text, {
      x: (pageWidth - width) / 2,
      y,
      size,
      font,
      color,
    });
  }

  // ========================================
  // HEADER
  // ========================================

  page.drawRectangle({
    x: margin,
    y: 688,
    width: contentWidth,
    height: 118,
    color: navy,
  });

  page.drawText("Paymate", {
    x: 56,
    y: 762,
    size: 30,
    font: bold,
    color: white,
  });

  page.drawText("VIRTUAL FUNDS APPLICATION", {
    x: 56,
    y: 742,
    size: 10,
    font: regular,
    color: white,
  });

  page.drawText("Transaction Receipt", {
    x: 56,
    y: 709,
    size: 19,
    font: bold,
    color: white,
  });

  // ========================================
  // AMOUNT AND STATUS
  // ========================================

  page.drawRectangle({
    x: margin,
    y: 535,
    width: contentWidth,
    height: 130,
    color: light,
  });

  centerText(
    title,
    630,
    13,
    muted,
  );

  centerText(
    signedAmount,
    590,
    30,
    isCredit ? green : navy,
    true,
  );

  centerText(
    "COMPLETED",
    554,
    12,
    green,
    true,
  );

  // ========================================
  // TRANSACTION INFORMATION
  // ========================================

  page.drawText(
    "Transaction Information",
    {
      x: margin,
      y: 505,
      size: 17,
      font: bold,
      color: navy,
    },
  );

  page.drawLine({
    start: {
      x: margin,
      y: 492,
    },

    end: {
      x: pageWidth - margin,
      y: 492,
    },

    thickness: 1.5,
    color: purple,
  });

  const rows: [string, string][] = [
    [
      "Transaction Reference",
      transaction.transferId,
    ],
    [
      "Transaction Type",
      isCredit
        ? "Credit (Received)"
        : "Debit (Sent)",
    ],
    [
      "Payment Method",
      paymentMethod,
    ],
    [
      "Amount",
      `PKR ${formattedAmount}`,
    ],
    [
      "Currency",
      transaction.currency,
    ],
    [
      "Date & Time (UTC)",
      `${formattedDate} UTC`,
    ],
    [
      "Status",
      "Completed",
    ],
  ];

  let y = 468;

  for (const [label, value] of rows) {

    page.drawText(label, {
      x: margin,
      y,
      size: 10,
      font: regular,
      color: muted,
    });

    const valueWidth =
      bold.widthOfTextAtSize(value, 10);

    page.drawText(value, {
      x: pageWidth - margin - valueWidth,
      y,
      size: 10,
      font: bold,
      color: navy,
    });

    page.drawLine({
      start: {
        x: margin,
        y: y - 12,
      },

      end: {
        x: pageWidth - margin,
        y: y - 12,
      },

      thickness: 0.5,
      color: divider,
    });

    y -= 35;
  }

  // ========================================
  // DEMO DISCLAIMER
  // ========================================

  page.drawRectangle({
    x: margin,
    y: 105,
    width: contentWidth,
    height: 95,
    color: light,
  });

  page.drawText(
    "VIRTUAL FUNDS RECEIPT - NOT A BANK DOCUMENT",
    {
      x: margin + 14,
      y: 175,
      size: 11,
      font: bold,
      color: purple,
    },
  );

  page.drawText(
    "Generated from a completed Paymate virtual transaction.",
    {
      x: margin + 14,
      y: 153,
      size: 10,
      font: regular,
      color: muted,
    },
  );

  page.drawText(
    "This receipt does not represent a real bank payment",
    {
      x: margin + 14,
      y: 137,
      size: 10,
      font: regular,
      color: muted,
    },
  );

  page.drawText(
    "and is not proof of real funds.",
    {
      x: margin + 14,
      y: 121,
      size: 10,
      font: regular,
      color: muted,
    },
  );

  centerText(
    "Paymate | Virtual Funds Application",
    66,
    10,
    muted,
  );

  return await pdf.save();
}

// ========================================
// SAVE PDF TO PRIVATE STORAGE
// ========================================

async function saveReceipt(
  uid: string,
  transaction: TransactionRecord,
): Promise<ArrayBuffer> {

  // Different users have separate folders.
  // The transfer ID alone is not sufficient
  // because sender and receiver share it.

  const filePath =
    `${uid}/v1/${transaction.transferId}.pdf`;

  // Always generate from authoritative Firestore data.
  const bytes = await generateReceipt(transaction);

  if (
    bytes.length === 0 ||
    bytes.length > MAX_PDF_SIZE
  ) {
    throw new HttpError(
      500,
      "Unable to generate receipt.",
    );
  }

  // Copy into an ArrayBuffer-backed Uint8Array
  // for Deno / TypeScript compatibility.
  const pdfFile = new Blob(
    [new Uint8Array(bytes)],
    {
      type: "application/pdf",
    },
  );

  const bucket = supabaseAdmin.storage.from(
    RECEIPTS_BUCKET,
  );

  // Save or replace the same user's receipt.
  // Repeated requests do not create duplicate objects.

  const { error: uploadError } = await bucket.upload(
    filePath,
    pdfFile,
    {
      contentType: "application/pdf",

      cacheControl: "0",

      upsert: true,
    },
  );

  if (uploadError) {
    console.error("Receipt storage upload failed.");

    throw new HttpError(
      503,
      "Unable to save receipt.",
    );
  }

  // Return the exact PDF that was successfully stored.
  return await pdfFile.arrayBuffer();
}

// ========================================
// MAIN EDGE FUNCTION
// ========================================

Deno.serve(async (request: Request) => {

  if (request.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: responseHeaders,
    });
  }

  if (request.method !== "POST") {
    return json(
      {
        error: "Method not allowed.",
      },
      405,
    );
  }

  try {

    // Verify authentication first.
    const identity =
      await verifyFirebaseUser(request);

    const body = await readLimitedJson(request, 1024);

    // Accept only transactionId from Flutter.
    if (
      !body ||

      typeof body !== "object" ||

      Array.isArray(body) ||

      Object.keys(body).length !== 1 ||

      typeof body.transactionId !== "string" ||

      !UUID_PATTERN.test(body.transactionId)
    ) {
      throw new HttpError(
        400,
        "Invalid transaction reference.",
      );
    }

    // Read verified transaction from Firestore.
    const transaction = await readTransaction(
      identity,
      body.transactionId,
    );

    // Generate and store private receipt.
    const pdfBytes = await saveReceipt(
      identity.uid,
      transaction,
    );

    return new Response(
      pdfBytes,
      {
        status: 200,

        headers: {
          ...responseHeaders,

          "Content-Type": "application/pdf",

          "Content-Disposition":
            `attachment; filename="Paymate_Receipt_${transaction.transferId}.pdf"`,
        },
      },
    );

  } catch (error) {

    if (error instanceof HttpError) {
      return json(
        {
          error: error.message,
        },
        error.statusCode,
      );
    }

    // Do not log tokens or private transaction data.
    console.error(
      "Paymate receipt request failed.",
    );

    return json(
      {
        error: "Unable to prepare secure receipt.",
      },
      500,
    );
  }
});