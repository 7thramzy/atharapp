# أثَر — إشعارات Firebase المجانية دون بطاقة بنكية

## البنية

- Firebase Authentication: حسابات بريد/كلمة مرور مخصصة للإدارة فقط؛ لا توجد هوية أو حساب للمستخدم العادي.
- Cloud Firestore: طابور حملات الإشعارات فقط؛ لا تُخزّن فيه تفضيلات المستخدمين أو رموز أجهزتهم.
- Firebase Cloud Messaging: نقل الإشعارات.
- GitHub Actions: عامل إرسال يعمل كل خمس دقائق، مع تشغيل يدوي عند الحاجة.
- Google Workload Identity Federation: مصادقة قصيرة العمر من GitHub إلى Google Cloud دون تنزيل مفتاح خدمة.

لا تستخدم هذه البنية Cloud Functions أو Cloud Run، ولا تتطلب ترقية Firebase إلى Blaze أو إضافة بطاقة. تخضع Firestore وFCM وحدود GitHub Actions للحصص المجانية.

## إعداد Google Cloud مرة واحدة

افتح Google Cloud Shell للمشروع qrcode-4be6b، ثم نفّذ الأوامر التالية. لا تنشئ Service Account JSON key ولا تنزّله:

```bash
gcloud config set project qrcode-4be6b
gcloud services enable iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com

PROJECT_NUMBER="$(gcloud projects describe qrcode-4be6b --format='value(projectNumber)')"
POOL_ID="github-athaar"
PROVIDER_ID="athaar-repo"
SA_NAME="athaar-notification-worker"
SA_EMAIL="${SA_NAME}@qrcode-4be6b.iam.gserviceaccount.com"

gcloud iam service-accounts create "$SA_NAME" --display-name="Athaar GitHub notification worker"

gcloud iam workload-identity-pools create "$POOL_ID" --location="global" --display-name="GitHub Actions Athaar"

gcloud iam workload-identity-pools providers create-oidc "$PROVIDER_ID" \
  --location="global" --workload-identity-pool="$POOL_ID" \
  --display-name="Athaar main branch" \
  --issuer-uri="https://token.actions.githubusercontent.com/" \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
  --attribute-condition="assertion.repository == '7thramzy/atharapp' && assertion.ref == 'refs/heads/main'"

gcloud projects add-iam-policy-binding qrcode-4be6b \
  --member="serviceAccount:$SA_EMAIL" --role="roles/datastore.user"
gcloud projects add-iam-policy-binding qrcode-4be6b \
  --member="serviceAccount:$SA_EMAIL" --role="roles/firebasecloudmessaging.admin"

gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$POOL_ID/attribute.repository/7thramzy/atharapp"

echo "GCP_WIF_PROVIDER=projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$POOL_ID/providers/$PROVIDER_ID"
echo "GCP_SERVICE_ACCOUNT=$SA_EMAIL"
```

إذا طلب Google تفعيل APIs إضافية، فعّلها من Cloud Shell كما هو موضح. تفعيل API لا يعني ترقية خطة Firebase.

## إعداد GitHub

من المستودع 7thramzy/atharapp:
Settings → Secrets and variables → Actions → New repository secret.

أضف سرّين (ليسا مفاتيح خاصة):
- GCP_WIF_PROVIDER: القيمة الكاملة التي طبعها الأمر الأول.
- GCP_SERVICE_ACCOUNT: عنوان حساب الخدمة الذي طُبع.

ملف Workflow يقبل هوية GitHub لهذا المستودع وفرع main فقط. لا توسّع شرط الثقة إلى جميع المستودعات أو الفروع.

## إعداد Firebase

1. اترك المشروع qrcode-4be6b على Spark.
2. فعّل Authentication: Email/Password لحسابات الإدارة فقط. لا تفعّل Anonymous.
3. استخدم قاعدة Firestore الحالية (default)، ولا تنشئ قاعدة ثانية.
4. انشر firestore.rules وfirestore.indexes.json من بيئة موثوقة عبر Firebase CLI بعد مراجعتها.
5. جهّز APNs في إعدادات Firebase قبل اختبار إشعارات iOS.
6. أنشئ حسابات الإدارة يدوياً. تُمنح الأدوار custom claims من بيئة موثوقة فقط باستخدام Admin SDK وApplication Default Credentials.

## طريقة العمل

- عند موافقة المستخدم على استقبال الإعلانات، يشترك التطبيق في موضوع FCM `athaar_admin_broadcasts` دون تسجيل دخول أو إنشاء UID.
- لوحة الإدارة تتحقق من custom claims لحساب إداري منفصل، ثم تضيف حملة بث إلى notificationCampaigns.
- لا يستطيع العميل تعديل حملة بعد إنشائها.
- عامل GitHub Actions يلتقط الحملات queued ويرسلها إلى FCM باستخدام صلاحيات Google IAM قصيرة العمر.
- يرسل العامل رسالة واحدة إلى موضوع FCM؛ لا يحتفظ التطبيق بقائمة مستلمين ولا يطابق رموزاً بأشخاص.
- حالة FCM accepted تعني أن FCM قبل طلب الإرسال فقط، ولا تثبت وصول الإشعار أو قراءته.
- الجدولة كل خمس دقائق تقريبية وقد تتأخر؛ استخدم تشغيل Workflow يدوياً للحملات العاجلة بعد تسجيلها.

## الأمان والقيود

- قواعد Firestore تقيّد قراءة وإنشاء الحملات بحسابات تحمل أدوار الإدارة؛ لا توجد مجموعات رموز أجهزة أو ملفات مستخدمين.
- لا توجد مفاتيح Admin SDK أو FCM داخل Flutter أو GitHub.
- صلاحيات حساب العامل محصورة في Firestore وFCM.
- لا ترسل بيانات شخصية أو حساسة داخل نصوص الإشعارات.
- تخضع الخدمة لحصص Spark وFCM وGitHub Actions. لا يوجد ضمان إرسال فوري أو غير محدود.
- اختبر Android وiOS على أجهزة فعلية. إشعارات iOS لن تعمل قبل إعداد APNs.


## إعداد لوحة إدارة الويب (من دون Web Push)

لوحة الويب مخصصة للإدارة فقط. حملات الإشعارات التي تنشئها تُكتب في مجموعة `notificationCampaigns` نفسها، ثم يعالجها GitHub Actions ويرسلها إلى أجهزة Android وiOS عبر Firebase Cloud Messaging. لا يحتاج هذا المسار إلى VAPID أو Browser Service Worker.

1. سجّل تطبيق Web في مشروع Firebase الحالي `qrcode-4be6b` وانسخ قيم SDK Config العامة.
2. فعّل Email/Password من Authentication → Sign-in method.
3. أضف نطاق الموقع المنشور و`localhost` إلى Authentication → Settings → Authorized domains عند الحاجة.
4. في GitHub افتح Settings → Secrets and variables → Actions → Variables، وأضف متغيرات المستودع التالية من إعدادات تطبيق Firebase Web:

| GitHub Variable | Firebase Web Config |
| --- | --- |
| `ATHAAR_FIREBASE_API_KEY` | `apiKey` |
| `ATHAAR_FIREBASE_APP_ID` | `appId` |
| `ATHAAR_FIREBASE_MESSAGING_SENDER_ID` | `messagingSenderId` |
| `ATHAAR_FIREBASE_PROJECT_ID` | `projectId` |
| `ATHAAR_FIREBASE_AUTH_DOMAIN` | `authDomain` |
| `ATHAAR_FIREBASE_STORAGE_BUCKET` | `storageBucket` (اختياري) |
| `ATHAAR_FIREBASE_MEASUREMENT_ID` | `measurementId` (اختياري) |

هذه قيم إعداد عميل Firebase العامة، وليست Service Account credentials. لا تضف أي JSON خاص أو private key إلى متغيرات البناء.

5. بعد إضافة المتغيرات، أعد تشغيل Flutter CI. سينتج artifact باسم `athaar-web-build`.
6. أنشئ حساب المدير في Firebase Authentication، ثم امنحه custom claim إداريًا من بيئة موثوقة باستخدام Admin SDK. لا يمكن للمستخدم منح نفسه الصلاحية من الواجهة.
7. انشر قواعد Firestore والفهارس من ملفات المستودع بعد مراجعتها، ثم اختبر تسجيل الدخول وإنشاء حملة وظهورها في السجل.

يتطلب بناء Drift على الويب ملفي `sqlite3.wasm` و`drift_worker.js` المطابقين لإصدار Drift المثبت في `pubspec.lock`. يجلبهما CI من إصدار Drift المثبت بدل حفظ ملفات ثنائية كبيرة في المستودع.

لا يتم تفعيل Browser Push في هذه المرحلة؛ المتصفح هنا لوحة إدارة، وليس جهاز استقبال لحملات FCM.


## Firebase Hosting deployment for the web admin

Firebase Hosting is the selected host for the browser admin console because it keeps hosting, Authentication and Firestore within the existing Firebase project. The Flutter Web build is deployed only when a maintainer manually runs the Flutter CI workflow on `main`.

Before the first deployment:

1. Register the Firebase Web app and add the public Web SDK values as GitHub Actions repository variables:
   `ATHAAR_FIREBASE_API_KEY`, `ATHAAR_FIREBASE_APP_ID`,
   `ATHAAR_FIREBASE_MESSAGING_SENDER_ID`, `ATHAAR_FIREBASE_PROJECT_ID`,
   `ATHAAR_FIREBASE_AUTH_DOMAIN`. Optional values:
   `ATHAAR_FIREBASE_STORAGE_BUCKET` and `ATHAAR_FIREBASE_MEASUREMENT_ID`.
2. Add `roles/firebasehosting.admin` to the existing WIF-bound deployment service account. Keep the existing narrowly scoped Firestore/FCM permissions needed by the notification worker.
3. Ensure the WIF provider permits the repository's `main` branch, and set repository secrets `GCP_WIF_PROVIDER` and `GCP_SERVICE_ACCOUNT`.
4. Enable Firebase Hosting for project `qrcode-4be6b` if the Console prompts for initial setup.
5. In GitHub Actions, run **Flutter CI** using the `main` branch. The deploy job is manual-only and will stop if required Web config variables are missing.

The site is a management console, not a Web Push client. It creates Firestore campaigns; the existing GitHub Actions dispatcher sends FCM notifications to opted-in Android/iOS devices. No VAPID key or browser push service worker is part of this deployment.
