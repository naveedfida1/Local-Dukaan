const admin = require('firebase-admin');
const { env, isPlaceholder } = require('./env');

const hasServiceAccountCredentials =
  !isPlaceholder(env.FIREBASE_PROJECT_ID) &&
  !isPlaceholder(env.FIREBASE_CLIENT_EMAIL) &&
  !isPlaceholder(env.FIREBASE_PRIVATE_KEY);

const initFirebase = () => {
  if (admin.apps.length > 0) {
    return admin.app();
  }

  const options = {};

  if (hasServiceAccountCredentials) {
    options.credential = admin.credential.cert({
      projectId: env.FIREBASE_PROJECT_ID,
      clientEmail: env.FIREBASE_CLIENT_EMAIL,
      privateKey: env.FIREBASE_PRIVATE_KEY,
    });
    options.projectId = env.FIREBASE_PROJECT_ID;
  } else {
    options.projectId = !isPlaceholder(env.FIREBASE_PROJECT_ID)
      ? env.FIREBASE_PROJECT_ID
      : 'localdukan-dev';
  }

  if (!isPlaceholder(env.FIREBASE_STORAGE_BUCKET)) {
    options.storageBucket = env.FIREBASE_STORAGE_BUCKET;
  } else if (options.projectId) {
    options.storageBucket = `${options.projectId}.appspot.com`;
  }

  return admin.initializeApp(options);
};

const app = initFirebase();
const db = admin.firestore(app);

try {
  db.settings({ ignoreUndefinedProperties: true });
} catch (_err) {
  // Ignore if Firestore settings were already frozen on hot reload
}

const auth = admin.auth(app);
const storage = admin.storage(app);
const bucket = storage.bucket();

const { FieldValue, Timestamp, GeoPoint } = admin.firestore;

module.exports = {
  admin,
  app,
  db,
  auth,
  storage,
  bucket,
  FieldValue,
  Timestamp,
  GeoPoint,
  isFirebaseConfigured: hasServiceAccountCredentials || Boolean(env.FIRESTORE_EMULATOR_HOST),
};
