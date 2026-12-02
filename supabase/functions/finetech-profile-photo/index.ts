import { HttpError, boundedFetch, verifyActiveFirebaseSession, readLimitedBytes } from "../_shared/security.ts";

import {
  createRemoteJWKSet,
  importPKCS8,
  jwtVerify,
  SignJWT,
} from "npm:jose@5.10.0";

import {
  createClient,
} from "npm:@supabase/supabase-js@2.49.4";

import * as jpeg from "npm:jpeg-js@0.4.4";

// ========================================
// FINETECH STEP 14C: PROFILE PHOTO BACKEND
// ========================================

const PROJECT_ID = "finetechapp-5eb35";

const BUCKET = "profile_images";

const MAX_BYTES = 1024 * 1024;

const MAX_DIMENSION = 512;

const DATABASE =
  `projects/${PROJECT_ID}/databases/(default)`;

const FIRESTORE_URL =
  `https://firestore.googleapis.com/v1/${DATABASE}`;

const firebaseKeys = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/" +
    "jwk/securetoken@system.gserviceaccount.com",
  ),
);

// ========================================
// SERVER ENVIRONMENT
// ========================================

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);

  if (!value) {
    throw new Error(`Missing server configuration: ${name}`);
  }

  return value;
}

const serviceAccount = JSON.parse(
  atob(requiredEnv("FIREBASE_SERVICE_ACCOUNT_B64")),
) as {
  project_id: string;
  client_email: string;
  private_key: string;
};

if (serviceAccount.project_id !== PROJECT_ID) {
  throw new Error("Incorrect Firebase project configuration.");
}

const supabaseAdmin = createClient(
  requiredEnv("SUPABASE_URL"),
  requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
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
// TYPES AND HTTP HELPERS
// ========================================



type ProfileDocument = {
  name: string;
  updateTime: string;
  fields: {
    ownerUid?: { stringValue?: string };
    photoPath?: { stringValue?: string };
  };
};

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "private, no-store",
  "X-Content-Type-Options": "nosniff",
};

function json(
  data: unknown,
  status = 200,
): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...headers,
      "Content-Type": "application/json",
    },
  });
}

// ========================================
// VERIFY FIREBASE USER
// ========================================

async function verifyFirebaseUser(
  request: Request,
): Promise<string> {
  const authorization =
    request.headers.get("authorization");

  if (!authorization?.startsWith("Bearer ")) {
    throw new HttpError(401, "Firebase login is required.");
  }

  const token = authorization.slice(7).trim();

  try {
    const { payload } = await jwtVerify(
      token,
      firebaseKeys,
      {
        issuer:
          `https://securetoken.google.com/${PROJECT_ID}`,
        audience: PROJECT_ID,
        algorithms: ["RS256"],
        requiredClaims: [
          "sub",
          "exp",
          "iat",
          "auth_time",
        ],
      },
    );

    const now = Math.floor(Date.now() / 1000);

    if (
      typeof payload.sub !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(payload.sub) ||
      typeof payload.auth_time !== "number" ||
      !Number.isFinite(payload.auth_time) ||
      payload.auth_time > now + 30 ||
      typeof payload.iat !== "number" ||
      payload.iat > now + 30
    ) {
      throw new Error("Invalid token claims.");
    }

    await verifyActiveFirebaseSession(token, payload.sub, payload.auth_time, "profile_photo");

    return payload.sub;

  } catch (error) {
    if (error instanceof HttpError) throw error;

    throw new HttpError(401, "Invalid or expired Firebase login.");
  }
}

// ========================================
// GOOGLE SERVICE ACCOUNT ACCESS TOKEN
// ========================================

let cachedAccessToken: string | null = null;

let tokenExpiresAt = 0;

async function googleAccessToken(): Promise<string> {
  if (
    cachedAccessToken &&
    Date.now() < tokenExpiresAt
  ) {
    return cachedAccessToken;
  }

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

      signal: AbortSignal.timeout(15000),
    },
  );

  if (!response.ok) {
    throw new HttpError(
      503,
      "Profile service is temporarily unavailable.",
    );
  }

  const data = await response.json();

  if (
    typeof data.access_token !== "string" ||
    typeof data.expires_in !== "number"
  ) {
    throw new HttpError(503, "Invalid server authorization.");
  }

  cachedAccessToken = data.access_token;

  tokenExpiresAt =
    Date.now() +
    Math.max(0, data.expires_in - 60) * 1000;

  return data.access_token;
}

// ========================================
// VALIDATE EXISTING STORAGE PATH
// ========================================

function validPhotoPath(
  uid: string,
  path: string,
): boolean {
  if (path === "") return true;

  const segments = path.split("/");

  return (
    segments.length === 2 &&
    segments[0] === uid &&
    /^[A-Za-z0-9_-]{1,100}\.(jpg|jpeg|png|webp)$/
      .test(segments[1])
  );
}

// ========================================
// READ AUTHENTICATED USER'S PROFILE
// ========================================

async function readProfile(
  uid: string,
  accessToken: string,
): Promise<ProfileDocument> {

  const response = await boundedFetch(
    `${FIRESTORE_URL}/documents/userProfiles/` +
    encodeURIComponent(uid),
    {
      headers: {
        Authorization: `Bearer ${accessToken}`,
      },

      signal: AbortSignal.timeout(15000),
    },
  );

  if (response.status === 404) {
    throw new HttpError(
      404,
      "Profile not found. Please open your profile first.",
    );
  }

  if (!response.ok) {
    throw new HttpError(
      503,
      "Unable to retrieve your profile.",
    );
  }

  const profile =
    await response.json() as ProfileDocument;

  const oldPath =
    profile.fields?.photoPath?.stringValue;

  if (
    profile.name !==
      `${DATABASE}/documents/userProfiles/${uid}` ||
    profile.fields?.ownerUid?.stringValue !== uid ||
    typeof profile.updateTime !== "string" ||
    !Number.isFinite(Date.parse(profile.updateTime)) ||
    typeof oldPath !== "string" ||
    !validPhotoPath(uid, oldPath)
  ) {
    throw new HttpError(422, "Invalid profile data.");
  }

  return profile;
}

// ========================================
// READ REQUEST BODY WITH SIZE LIMIT
// ========================================

async function readLimitedImage(
  request: Request,
): Promise<Uint8Array> {

  const contentType =
    request.headers.get("content-type")
      ?.split(";")[0]
      .trim()
      .toLowerCase();

  if (contentType !== "image/jpeg") {
    throw new HttpError(
      415,
      "Only JPEG images are supported.",
    );
  }

  const bytes = await readLimitedBytes(request, MAX_BYTES);

  if (bytes.length < 4) {
    throw new HttpError(400, "Invalid image.");
  }

  return bytes;
}

// ========================================
// VALIDATE AND RE-ENCODE JPEG
// ========================================

function sanitizeImage(
  bytes: Uint8Array,
): Uint8Array {
  try {
    const decoded = jpeg.decode(bytes, {
      useTArray: true,
      formatAsRGBA: true,
      tolerantDecoding: false,

      // Limit decoder resource usage.
      maxResolutionInMP: 1,
      maxMemoryUsageInMB: 32,
    });

    if (
      decoded.width <= 0 ||
      decoded.height <= 0 ||
      decoded.width > MAX_DIMENSION ||
      decoded.height > MAX_DIMENSION
    ) {
      throw new Error("Invalid image dimensions.");
    }

    // Re-encode pixels without copying EXIF metadata.
    const encoded = jpeg.encode(
      {
        data: decoded.data,
        width: decoded.width,
        height: decoded.height,
      },
      82,
    ).data;

    if (
      encoded.length === 0 ||
      encoded.length > MAX_BYTES
    ) {
      throw new Error("Invalid output image size.");
    }

    return new Uint8Array(encoded);

  } catch (_) {
    throw new HttpError(
      422,
      "Invalid image. Please select another photo.",
    );
  }
}

// ========================================
// UPDATE FIRESTORE PHOTO PATH
// ========================================

async function commitPhotoPath(
  profile: ProfileDocument,
  accessToken: string,
  photoPath: string,
): Promise<Response> {

  return await boundedFetch(
    `${FIRESTORE_URL}/documents:commit`,
    {
      method: "POST",

      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },

      body: JSON.stringify({
        writes: [
          {
            update: {
              name: profile.name,

              fields: {
                photoPath: {
                  stringValue: photoPath,
                },
              },
            },

            // Preserve every unrelated profile field.
            updateMask: {
              fieldPaths: ["photoPath"],
            },

            // Firestore server timestamp.
            updateTransforms: [
              {
                fieldPath: "updatedAt",
                setToServerValue: "REQUEST_TIME",
              },
            ],

            // Reject concurrent profile modifications.
            currentDocument: {
              updateTime: profile.updateTime,
            },
          },
        ],
      }),

      signal: AbortSignal.timeout(15000),
    },
  );
}

// ========================================
// REMOVE OLD STORAGE OBJECT
// ========================================

async function cleanupPhoto(
  uid: string,
  path: string,
): Promise<boolean> {
  if (!path) return true;

  if (!validPhotoPath(uid, path)) {
    return false;
  }

  try {
    const { error } =
      await supabaseAdmin.storage
        .from(BUCKET)
        .remove([path]);

    if (error) {
      console.error("Profile photo cleanup failed.");
      return false;
    }

    return true;

  } catch (_) {
    console.error("Profile photo cleanup failed.");
    return false;
  }
}

// ========================================
// MAIN EDGE FUNCTION
// ========================================

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers,
    });
  }

  if (request.method !== "POST") {
    return json({
      error: "Method not allowed.",
    }, 405);
  }

  try {
    // UID is obtained exclusively from Firebase JWT.
    const uid = await verifyFirebaseUser(request);

    const action =
      new URL(request.url).searchParams.get("action");

    if (action !== "upload" && action !== "remove") {
      throw new HttpError(400, "Invalid photo action.");
    }

    // Access Firestore using the server credential.
    const accessToken = await googleAccessToken();

    const profile = await readProfile(
      uid,
      accessToken,
    );

    const oldPath =
      profile.fields.photoPath!.stringValue!;

    let newPath = "";

    // ========================================
    // UPLOAD NEW PROFILE IMAGE
    // ========================================

    if (action === "upload") {

      // Basic cooldown to reduce repeated uploads.
      const elapsed =
        Date.now() - Date.parse(profile.updateTime);

      if (elapsed < 10000) {
        throw new HttpError(
          429,
          "Please wait a few seconds before uploading again.",
        );
      }

      const input = await readLimitedImage(request);

      const cleanImage = sanitizeImage(input);

      // Server-generated unique path.
      newPath = `${uid}/${crypto.randomUUID()}.jpg`;

      const file = new Blob(
        [new Uint8Array(cleanImage)],
        {
          type: "image/jpeg",
        },
      );

      const { error } =
        await supabaseAdmin.storage
          .from(BUCKET)
          .upload(newPath, file, {
            contentType: "image/jpeg",
            cacheControl: "60",
            upsert: false,
          });

      if (error) {
        console.error("Profile photo upload failed.");

        throw new HttpError(
          503,
          "Unable to upload profile photo.",
        );
      }
    }

    // Nothing to remove.
    if (action === "remove" && oldPath === "") {
      return json({
        success: true,
        photoPath: "",
        cleanupPending: false,
      });
    }

    // ========================================
    // COMMIT THE NEW PHOTO PATH
    // ========================================

    const commitResponse = await commitPhotoPath(
      profile,
      accessToken,
      newPath,
    );

    if (!commitResponse.ok) {

      // These are definite rejected writes.
      // Their new, unique file can be cleaned up.
      if (
        commitResponse.status === 400 ||
        commitResponse.status === 403 ||
        commitResponse.status === 409 ||
        commitResponse.status === 412
      ) {
        if (newPath) {
          await cleanupPhoto(uid, newPath);
        }

        throw new HttpError(
          409,
          "Profile changed. Please refresh and try again.",
        );
      }

      // Do not delete files after an uncertain commit.
      // The server may have already applied the update.
      throw new HttpError(
        503,
        "Unable to confirm photo update. Please refresh.",
      );
    }

    // ========================================
    // DELETE PREVIOUS PHOTO AFTER COMMIT
    // ========================================

    let cleanupPending = false;

    if (oldPath && oldPath !== newPath) {
      cleanupPending = !(await cleanupPhoto(
        uid,
        oldPath,
      ));
    }

    return json({
      success: true,
      photoPath: newPath,
      cleanupPending,
    });

  } catch (error) {

    if (error instanceof HttpError) {
      return json({
        error: error.message,
      }, error.statusCode);
    }

    // Never log Firebase tokens or image contents.
    console.error("FineTech profile photo request failed.");

    return json({
      error:
        "Unable to confirm profile photo changes. Please refresh.",
    }, 500);
  }
});