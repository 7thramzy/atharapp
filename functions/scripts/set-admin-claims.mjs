import { applicationDefault, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const [uid, role = "admin"] = process.argv.slice(2);
if (!uid || !["admin", "notification_manager"].includes(role)) {
  console.error("Usage: node scripts/set-admin-claims.mjs <FIREBASE_AUTH_UID> <admin|notification_manager>");
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
const auth = getAuth();
const user = await auth.getUser(uid);
const existing = user.customClaims ?? {};
const roles = new Set(Array.isArray(existing.roles) ? existing.roles : []);
roles.add(role);
await auth.setCustomUserClaims(uid, { ...existing, roles: [...roles] });
console.log(`Granted role ${role} to Firebase Auth user ${uid}. Ask the user to sign out and sign in again to refresh claims.`);
