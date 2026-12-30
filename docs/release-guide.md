# دليل النشر – دوّرها

كل الخطوات اللي بتلزم لتطلع نسخة على Google Play أو على الويب. اللي عليه 🖐️ لازم تعمله إنت من حساباتك.

---

## 1. قبل أول رفع على Google Play

هالأشياء ما بتتغيّر بعدين، أو بتاخد وقت:

- 🖐️ **اسم الحزمة** (`com.majlisgame.majlis`): بعد أول رفع ما بيتغيّر أبداً. لو بدك غيره، هلق وقته (بيتغيّر بـ `android/app/build.gradle.kts` وبـ Firebase سوا).
- 🖐️ **حساب مطوّر جديد.** حساب 2021 سكّرته Google بـ28 أغسطس 2025 لأنه ما كان مستعمل. الجديد:
  1. **إيميل جوجل ثاني**، ما كان عليه حساب مطوّر من قبل. حسب ردود [منتدى Google Play](https://support.google.com/googleplay/android-developer/thread/398219088/unable-to-re-register-play-console-account-after-closure-due-to-inactivity?hl=en)، الإيميل اللي تسكّر عليه حساب ما بينفتح عليه حساب ثاني، وفي ناس دفعت وما انعمل إلها شي.
  2. افتح <https://play.google.com/console/signup> واختار حساب **شخصي** (Personal). بدّه 25 دولار ببطاقة مش مسبقة الدفع، وهوية بنفس الاسم ([الشرح](https://support.google.com/googleplay/android-developer/answer/6112435)). اسمك القانوني وبلدك وإيميل المطوّر بيبيّنوا للناس بصفحة اللعبة ([الشرح](https://support.google.com/googleplay/android-developer/answer/13628312)).
  3. **وثّق جوال أندرويد حقيقي** (10 أو أحدث، ومش محاكي) من تطبيق Play Console، وبحسابك ([الشرح](https://support.google.com/googleplay/android-developer/answer/14316361)).
  4. **الاختبار المغلق:** 12 مختبر على الأقل، 14 يوم ورا بعض، قبل ما يقدر ينشر للكل ([الشروط](https://support.google.com/googleplay/android-developer/answer/14151465)). اجمع 15 أو أكثر، لأنه اللي بيطلع قبل الـ14 يوم ما بينحسب.
- 🖐️ **«تاجر» أو لا** (Trader status): كل حسابات المطوّرين لازم تجاوب عليه بـPlay Console قبل **1 فبراير 2027**، وين ما كان التطبيق نازل. اللي ما بيجاوب ممكن يوقفوا تحديثاته أو يشيلوا تطبيقه. و«تاجر» بحساب شخصي بيبيّن رقمه وعنوانه للناس، فاقرأ [الشرح](https://support.google.com/googleplay/android-developer/answer/17594752) قبل ما تختار.
- **أرقام الإعلانات**: الموجودة أرقام تجربة من Google وما بتدفع. بتنستبدل بثلاث أماكن:
  - `lib/ads/ads.dart`، الكلاس `AdIds`
  - `android/app/src/main/AndroidManifest.xml`، السطر `com.google.android.gms.ads.APPLICATION_ID`
  - `ios/Runner/Info.plist`، السطر `GADApplicationIdentifier`

## 2. مفتاح الرفع

- المفتاح وكلمة سره بمجلد `Documents\Dawwirha-Upload-Key` على جهازك، ونسخة من كلمة السر بـ `android/key.properties`. الاثنين برّا Git.
- 🖐️ انسخ المجلد على فلاشة أو درايف خاص فيك.
- بس ملف المتجر (AAB) بينختم فيه. نسخ التجربة (APK) بتضل على مفتاح التجربة، فكل نسخة بتنزل فوق اللي قبلها والتقدّم المحفوظ بيضل.

## 3. نسخة جديدة للمتجر

1. **تغيّر شي بمجلد `assets/content/` من آخر إصدار محتوى؟** نزّله إصدار جديد من لوحة المحتوى أول (القسم 9 بـ`docs/content-guide.md`). الجوال بيلعب الإصدار اللي رقمه بـRemote Config، حتى لو اللي جوّا التطبيق أجدد منه. وارفع نسخة الويب (القسم 4) قبل ما تستورد الملفات إذا فيها إشي جديد بالكود.
2. ارفع الرقم بـ `pubspec.yaml`: مثلاً `1.0.0+1` بتصير `1.0.1+2`. الرقم بعد `+` لازم يزيد بكل رفعة.
3. افحص:
   ```
   flutter analyze lib test
   flutter test
   ```
4. ابني:
   ```
   flutter build appbundle --release
   ```
   الملف بيطلع بـ `build/app/outputs/bundle/release/app-release.aab`. بنفس الوقت بينبعت ملف صغير لـ Crashlytics عشان تقارير الأعطال تكون مقروءة.
5. 🖐️ Play Console ← **Test and release** ← المسار اللي بدك ياه ← **Create new release** ← ارفع الملف.
6. أجوبة «أمان البيانات» وتصنيف المحتوى جاهزة بـ `docs/store_listing.md`.

**للتجربة على جوال موصول بالكيبل:**

```
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 4. الويب ولوحة المحتوى وقواعد Firestore

القواعد الجديدة واللعبة الجديدة لازم يطلعوا **سوا**. إذا القواعد تغيّرت، نسخة قديمة معها (أو العكس) ممكن ما تقدر تفتح غرف أونلاين أو تنزّل إصدار محتوى.

1. افحص القواعد على المحاكي (بدها Java، الموجودة مع Android Studio بتكفي):
   ```
   firebase emulators:exec --only firestore --project demo-dawwirha "node --test tool/rules_test.mjs"
   ```
2. امسح البناء القديم، ابني اللعبة، وبعدها لوحة المحتوى، ونزّل:
   ```
   flutter clean
   flutter build web --release --wasm
   flutter build web --release --wasm -t lib/admin/main.dart --base-href /admin/ -o build/web/admin
   firebase deploy --only firestore:rules,hosting --project dawwirha-game
   ```
   - هاي الأوامر من **PowerShell**. من Git Bash سطر اللوحة بيفشل، لأنه بيغيّر `/admin/` لمسار على جهازك.
   - السطر الأول مهم، وصار معنا: بدونه Flutter بيضل على قائمة المكتبات القديمة، فأي مكتبة جديدة ما بتشتغل بالويب وبدون ما يحكيلك. وكمان الملفات الزايدة من المرة اللي قبل بتضل بمجلد `build/web`، وكل شي فيه بيطلع للناس.
3. افتح غرفة من جهازين وجرّب جولة، وافتح <https://dawwirha-game.firebaseapp.com/admin/> وتأكد إنها بتدخّلك.

إذا نسيت سطر اللوحة، اللعبة بتشتغل عادي بس لوحة المحتوى بتختفي عن الرابط لحد الرفعة الجاية. والإصدارات اللي نزلت ما بيصيرلها شي: هي بـFirestore مش بالرابط.

**رجعة لنسخة قبل إذا صار شي:** Firebase Console ← Hosting ← النسخة اللي قبل ← **Rollback**. القواعد خلّيها متل ما هي: قواعد المرحلة الثالثة زادت جزء المحتوى بس، وما غيّرت شي بالغرف، فنسخة الويب اللي قبلها بتشتغل معها.

إذا نزّلت بعدين قواعد بتغيّر شي كان موجود، رجّع القواعد كمان، من الكوميت اللي كانت نازلة منه: `git checkout <الكوميت> -- firestore.rules`، وبعدها `firebase deploy --only firestore:rules --project dawwirha-game`.

## 5. المفاتيح ولوحة المحتوى: أول مرة 🖐️

مرة وحدة بس، وببلاش (خطة Spark بتكفي). اعملهم بعد رفعة القسم 4.

**أ. المفاتيح:** ✅ انعملت بـ28 ديسمبر 2026. كيف تستعملها: `docs/remote-guide.md`.

**ب. الدخول بجوجل:** ✅ انفتح بـ28 ديسمبر 2026، وإيميل الدعم هو إيميل المشروع العام، لأنه بيبيّن لأي حدا بيدخل من الصفحة. لتغييره أو لتطفي الدخول: Firebase Console ← **Security** ← **Authentication** ← **Sign-in method** ← **Google**. وانتبه: لا تطفّي **Anonymous** اللي بنفس القائمة، الغرف ما بتشتغل بدونه.

**ج. حسابك صاحب اللوحة:**
1. افتح <https://dawwirha-game.firebaseapp.com/admin/> وادخل بحساب جوجل. رح تقولك «مش مسموح إله»، وتحتها رمز طويل. اكبس «انسخ الرمز».
2. Firebase Console ← **Databases & Storage** ← **Firestore** ← **Add collection** (أو **Start collection**)، واسمها `admins`.
3. بـ**Document ID** الصق الرمز. وزيد خانة وحدة: `who` (string) وقيمتها `owner`. لا تكتب إيميلك ولا اسمك. وبعدين **Save**.
4. حدّث الصفحة، ورح تدخل.

بدك حدا يساعدك؟ نفس الخطوات برمزه هو. وعشان توقفه: امحي وثيقته من `admins`، وبيوقف حالاً.

**ليش هيك؟** ما في كلمة سر جوّا التطبيق ولا الصفحة. القواعد على السيرفر هي اللي بتقرر: بس اللي رمزه بـ`admins` بيقدر ينزّل إصدار، وحتى هو ما بيقدر يغيّر أو يمحي إصدار نزل. وما حدا بيقدر يضيف حاله لـ`admins` إلا من الـConsole.

## 6. تقارير الأعطال (Crashlytics)

- شغّالة بنسخة الجوال بس، ومن أول تشغيل، إلا بالدول اللي بتطلب موافقة (أوروبا): هناك طافية لحد ما اللاعب يشغّلها من «الإعدادات والخصوصية».
- 🖐️ لوحة Crashlytics بـ Firebase Console بتبيّن بعد ما يوصل أول تقرير.
- نسخة التجربة اللي بتشتغل من `flutter run` ما بتبعت شي.

## 7. الإحصائيات (Google Analytics)

🖐️ بدها تشغيل مرة وحدة: Firebase Console ← ⚙️ **Project settings** ← **Integrations** ← **Google Analytics** ← **Enable**. قبلها اللعبة بتشتغل عادي، بس ما بيوصل شي.

اللعبة بتبعت هالأحداث، بدون أي اسم أو نص أو كود غرفة (في اختبار بيتأكد):

| الحدث | متى | شو معه |
|---|---|---|
| `party_start` | بدت سهرة | `players`, `mode`, `length`, `pack`, `rounds` |
| `round_start` | بدت فقرة (فقرات «تحدّى سلّوم» اسمها بيبلش بـ `solo_`) | `round`, `number` |
| `party_finish` | خلصت السهرة | `players`, `rounds`, `minutes` |
| `party_quit` | طلعوا بالنص | `round`, `number`, `rounds`, `at`, `minutes` |
| `solo_start` | بدا «تحدّى سلّوم» | `form` (أي سلّوم)، `pack`, `rounds` |
| `solo_finish` | خلص «تحدّى سلّوم» | `form`, `rounds`, `won`, `minutes` |
| `solo_quit` | طلع من «تحدّى سلّوم» بالنص | `round`, `number`, `at`, `minutes` |
| `daily_done` | خلص لغز اليوم | `won`, `clues`, `streak` |
| `case_done` | خلصت قضية | `case`, `solved`, `stars`, `detectives` |
| `harbouq_level_done` | خلصت محطة أو تحدي بعالم حربوق | `game`, `level` (اسم المحطة الثابت: `majlis_1`…، أو `endless` للتحدي المفتوح)، `stars`, `solved` (كم لغز بالتحدي المفتوح)، `kind` |
| `room_open`, `room_start`, `room_finish` | غرفة أونلاين (بس من جوال المضيف) | `players`, `rounds` |
| `share` | ضغط «شارك» | `content_type` |
| `content_release` | الجوال صار يلعب إصدار محتوى ثاني | `number` (رقم الإصدار) |

🖐️ عشان تشوف اللي بالعمود الأخير بالتقارير، لازم تعرّفه مرة وحدة: Google Analytics ← **Admin** ← **Data display** ← **Custom definitions** ← **Create custom dimension**، والـ Scope يكون **Event**، والاسم بالضبط متل الجدول. ابدأ بهدول: `round`, `at`, `pack`, `length`, `game`, `kind`. الأرقام بتبيّن بعد 24 إلى 48 ساعة.

**أول سؤالين بيجاوبوا كثير:** من كل 10 سهرات بدت، كم وحدة خلصت (`party_finish` على `party_start`)؟ وبأي فقرة الناس بتطلع (`party_quit` حسب `round`)؟
