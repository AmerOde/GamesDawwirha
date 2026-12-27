# دليل النشر – دوّرها

كل الخطوات اللي بتلزم لتطلع نسخة على Google Play أو على الويب. اللي عليه 🖐️ لازم تعمله إنت من حساباتك.

---

## 1. قبل أول رفع على Google Play

هالأشياء ما بتتغيّر بعدين، أو بتاخد وقت:

- 🖐️ **اسم الحزمة** (`com.majlisgame.majlis`): بعد أول رفع ما بيتغيّر أبداً. لو بدك غيره، هلق وقته (بيتغيّر بـ `android/app/build.gradle.kts` وبـ Firebase سوا).
- 🖐️ **حساب مطوّر**: الحساب الشخصي الجديد لازم يعمل «اختبار مغلق» بـ 12 مختبر على الأقل، 14 يوم ورا بعض، قبل ما يقدر ينشر للكل ([شروط Google](https://support.google.com/googleplay/android-developer/answer/14151465)).
- **أرقام الإعلانات**: الموجودة أرقام تجربة من Google وما بتدفع. بتنستبدل بثلاث أماكن:
  - `lib/ads/ads.dart`، الكلاس `AdIds`
  - `android/app/src/main/AndroidManifest.xml`، السطر `com.google.android.gms.ads.APPLICATION_ID`
  - `ios/Runner/Info.plist`، السطر `GADApplicationIdentifier`

## 2. مفتاح الرفع

- المفتاح وكلمة سره بمجلد `Documents\Dawwirha-Upload-Key` على جهازك، ونسخة من كلمة السر بـ `android/key.properties`. الاثنين برّا Git.
- 🖐️ انسخ المجلد على فلاشة أو درايف خاص فيك.
- بس ملف المتجر (AAB) بينختم فيه. نسخ التجربة (APK) بتضل على مفتاح التجربة، فكل نسخة بتنزل فوق اللي قبلها والتقدّم المحفوظ بيضل.

## 3. نسخة جديدة للمتجر

1. ارفع الرقم بـ `pubspec.yaml`: مثلاً `1.0.0+1` بتصير `1.0.1+2`. الرقم بعد `+` لازم يزيد بكل رفعة.
2. افحص:
   ```
   flutter analyze lib test
   flutter test
   ```
3. ابني:
   ```
   flutter build appbundle --release
   ```
   الملف بيطلع بـ `build/app/outputs/bundle/release/app-release.aab`. بنفس الوقت بينبعت ملف صغير لـ Crashlytics عشان تقارير الأعطال تكون مقروءة.
4. 🖐️ Play Console ← **Test and release** ← المسار اللي بدك ياه ← **Create new release** ← ارفع الملف.
5. أجوبة «أمان البيانات» وتصنيف المحتوى جاهزة بـ `docs/store_listing.md`.

**للتجربة على جوال موصول بالكيبل:**

```
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 4. الويب وقواعد Firestore

القواعد الجديدة واللعبة الجديدة لازم يطلعوا **سوا**. نسخة قديمة مع قواعد جديدة (أو العكس) ما بتقدر تفتح غرف أونلاين.

1. افحص القواعد على المحاكي (بدها Java، الموجودة مع Android Studio بتكفي):
   ```
   firebase emulators:exec --only firestore --project demo-dawwirha "node --test tool/rules_test.mjs"
   ```
2. ابني ونزّل:
   ```
   flutter build web --release --wasm
   firebase deploy --only firestore:rules,hosting --project dawwirha-game
   ```
3. افتح غرفة من جهازين وجرّب جولة.

**رجعة للقواعد القديمة إذا صار شي:** `git show c7e679c:firestore.rules > firestore.rules`، وبعدها `firebase deploy --only firestore:rules --project dawwirha-game`. ولازم ترجع نسخة الويب القديمة معها: Firebase Console ← Hosting ← النسخة اللي قبل ← **Rollback**.

## 5. تقارير الأعطال (Crashlytics)

- شغّالة بنسخة الجوال بس، ومن أول تشغيل، إلا بالدول اللي بتطلب موافقة (أوروبا): هناك طافية لحد ما اللاعب يشغّلها من «الإعدادات والخصوصية».
- 🖐️ لوحة Crashlytics بـ Firebase Console بتبيّن بعد ما يوصل أول تقرير.
- نسخة التجربة اللي بتشتغل من `flutter run` ما بتبعت شي.

## 6. الإحصائيات (Google Analytics)

🖐️ بدها تشغيل مرة وحدة: Firebase Console ← ⚙️ **Project settings** ← **Integrations** ← **Google Analytics** ← **Enable**. قبلها اللعبة بتشتغل عادي، بس ما بيوصل شي.

اللعبة بتبعت هالأحداث، بدون أي اسم أو نص أو كود غرفة (في اختبار بيتأكد):

| الحدث | متى | شو معه |
|---|---|---|
| `party_start` | بدت سهرة | `players`, `mode`, `length`, `pack`, `rounds` |
| `round_start` | بدت فقرة | `round`, `number` |
| `party_finish` | خلصت السهرة | `players`, `rounds`, `minutes` |
| `party_quit` | طلعوا بالنص | `round`, `number`, `rounds`, `at`, `minutes` |
| `daily_done` | خلص لغز اليوم | `won`, `clues`, `streak` |
| `case_done` | خلصت قضية | `case`, `solved`, `stars`, `detectives` |
| `harbouq_level_done` | خلصت مرحلة بعالم حربوق | `game`, `level` (اسمها الثابت: `lv1`، `lv2`…)، `stars`, `kind` |
| `room_open`, `room_start`, `room_finish` | غرفة أونلاين (بس من جوال المضيف) | `players`, `rounds` |
| `share` | ضغط «شارك» | `content_type` |

🖐️ عشان تشوف اللي بالعمود الأخير بالتقارير، لازم تعرّفه مرة وحدة: Google Analytics ← **Admin** ← **Data display** ← **Custom definitions** ← **Create custom dimension**، والـ Scope يكون **Event**، والاسم بالضبط متل الجدول. ابدأ بهدول: `round`, `at`, `pack`, `length`, `game`, `kind`. الأرقام بتبيّن بعد 24 إلى 48 ساعة.

**أول سؤالين بيجاوبوا كثير:** من كل 10 سهرات بدت، كم وحدة خلصت (`party_finish` على `party_start`)؟ وبأي فقرة الناس بتطلع (`party_quit` حسب `round`)؟
