# أثَر — إشعارات Firebase المجانية دون بطاقة بنكية

## البنية

- Firebase Authentication: هوية مجهولة بعد موافقة المستخدم، وحسابات بريد/كلمة مرور للإدارة.
- Cloud Firestore: تفضيلات المستخدمين، رموز الأجهزة، وطابور حملات الإشعارات.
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
2. فعّل Authentication: Anonymous وEmail/Password.
3. استخدم قاعدة Firestore الحالية (default)، ولا تنشئ قاعدة ثانية.
4. انشر firestore.rules وfirestore.indexes.json من بيئة موثوقة عبر Firebase CLI بعد مراجعتها.
5. جهّز APNs في إعدادات Firebase قبل اختبار إشعارات iOS.
6. أنشئ حسابات الإدارة يدوياً. تُمنح الأدوار custom claims من بيئة موثوقة فقط باستخدام Admin SDK وApplication Default Credentials.

## طريقة العمل

- بعد موافقة المستخدم، يسجّل التطبيق دخولاً مجهولاً ويخزن تفضيله ورمز FCM في Firestore تحت UID الخاص به.
- لوحة الإدارة تتحقق من custom claims، ثم تضيف حملة إلى notificationCampaigns.
- لا يستطيع العميل تعديل حملة بعد إنشائها.
- عامل GitHub Actions يلتقط الحملات queued ويرسلها إلى FCM باستخدام صلاحيات Google IAM قصيرة العمر.
- يرسل العامل دفعات حتى 500 جهاز، ويوقف الحملة إذا تجاوز الجمهور 10,000 جهاز، ويحذف الرموز التي يثبت FCM أنها غير صالحة.
- حالة FCM accepted تعني أن FCM قبل طلب الإرسال فقط، ولا تثبت وصول الإشعار أو قراءته.
- الجدولة كل خمس دقائق تقريبية وقد تتأخر؛ استخدم تشغيل Workflow يدوياً للحملات العاجلة بعد تسجيلها.

## الأمان والقيود

- قواعد Firestore تمنع قراءة رموز الأجهزة من العملاء، وتقيّد إنشاء الحملات بحسابات تحمل أدوار الإدارة.
- لا توجد مفاتيح Admin SDK أو FCM داخل Flutter أو GitHub.
- صلاحيات حساب العامل محصورة في Firestore وFCM.
- لا ترسل بيانات شخصية أو حساسة داخل نصوص الإشعارات.
- تخضع الخدمة لحصص Spark وFCM وGitHub Actions. لا يوجد ضمان إرسال فوري أو غير محدود.
- اختبر Android وiOS على أجهزة فعلية. إشعارات iOS لن تعمل قبل إعداد APNs.
