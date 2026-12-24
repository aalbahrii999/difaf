<div align="center"><img src="docs/icon.png" width="128" alt="ضفاف Difaf">

# ضفاف · Difaf

[العربية](#العربية) · [English](#english)</div>

<div dir="rtl">

## العربية

شاشة هاتفك الأندرويد على الماك، مع نقل الملفات بالسحب في الاتجاهين. مجاني ومفتوح المصدر، ولا يستخدم أي خادم.

> **نسخة تجريبية 0.1.** جُرّبت الفكرة على Galaxy S24 فقط، وقد لا يعمل بعضها على هواتف أخرى.

### شرح الميزات

#### العرض والتحكم
| الميزة | ماذا تفعل؟ | كيف تستخدمها؟ |
|---|---|---|
| **شاشة الهاتف** | تعرض هاتفك في نافذة، وتتحكم به بالماوس ولوحة اللمس | افتح ضفاف ثم اضغط زره على الهاتف، أو وصّل السلك |
| **سطح المكتب DeX** | يعرض الهاتف كشاشة كمبيوتر بنوافذ. لأجهزة سامسونج التي تدعمه | أيقونة ضفاف في شريط القوائم ← «سطح المكتب DeX» |
| **الكتابة من الماك** | لوحة مفاتيح الماك تكتب على الهاتف بالعربية والإنجليزية | انقر داخل النافذة واكتب |
| **إطفاء شاشة الهاتف** | تبقى شاشة الهاتف مطفأة والعرض مستمر على الماك | شريط القوائم ← «أطفئ شاشة الهاتف أثناء العرض» |
| **عرض أنعم** | يقلل التقطيع عبر الواي فاي مقابل تأخير بسيط جدًا | مفعّل تلقائيًا، وتغيّره من شريط القوائم |
| **أعلى جودة للفيديو** | صورة أدق وبيانات أكثر لمشاهدة الفيديو، وDeX بدقة 2560×1600. السلك أفضل لها بكثير | شريط القوائم ← «أعلى جودة للفيديو» |
| **التنقل بإصبعين** | سحبة أفقية على لوحة اللمس تقلب صفحة واحدة، كأنك تلمس الهاتف | اسحب بإصبعين يمينًا أو يسارًا |

#### نقل الملفات
| الاتجاه | الطريقة | أين يصل؟ |
|---|---|---|
| الهاتف ← الماك | مشاركة ← «إرسال إلى الماك» ← «إرسال» | سطح مكتب الماك، مع صوت تنبيه |
| الهاتف ← الماك | السحب إلى حافة النافذة، كما في الرسم | سطح مكتب الماك، مع صوت تنبيه |
| الماك ← الهاتف | أفلت الملف على نافذة ضفاف | مجلد Download/Mac، مع بطاقة فيها زر «فتح المجلد» |

<img src="docs/drag-ar.svg" width="680" alt="اضغط مطولًا على الملف مرتين، ثم اسحبه إلى الشريط عند حافة النافذة فيصل إلى سطح مكتب الماك">

الضغطة المطولة الأولى تحدد الملف، والثانية ترفعه لتسحبه. تُنقل كل أنواع الملفات، وعدة ملفات معًا. المجلد الكامل يحتاج إلى ضغطه في ملف ZIP أولًا. إذا لم يسمح تطبيق بالسحب، فاستخدم زر المشاركة.

#### الراحة والأمان
- **زر واحد على الهاتف:** يبدأ العرض ويوقفه، ويمكن وضعه في الإعدادات السريعة.
- **فتح تلقائي:** يمكن أن يعمل ضفاف مع تشغيل الماك، من شريط القوائم.
- **يسألك أولًا:** قبل إرسال ملف من قائمة المشاركة، وقبل تثبيت APK، وقبل ربط هاتف موصول بالسلك.
- **مباشر بين جهازيك:** لا خادم ولا حساب ولا إعلانات.

#### ما لا يفعله
قد تظهر شاشة سوداء في تطبيقات الأفلام المحمية مثل Netflix، لأنها تمنع عرض الشاشة. لا ينقل الإشعارات ولا المكالمات، ولا يعمل مع iPhone.

### المتطلبات
- ماك بمعالج Apple، وmacOS 14 أو أحدث.
- أندرويد 13 أو أحدث.
- لا يحتاج إلى أدوات إضافية، فكل شيء داخل التطبيق.

### التحميل والفتح لأول مرة
1. من صفحة [الإصدارات](../../releases) حمّل ملف `mac-arm64.zip` وافتحه، ثم انقل «ضفاف» إلى مجلد التطبيقات.
2. افتحه. سيمنعه الماك لأن التطبيق غير موثّق لدى Apple.
3. افتح إعدادات النظام ← الخصوصية والأمن، وانزل إلى رسالة ضفاف، واضغط «فتح على أي حال». يحدث هذا مرة واحدة.
4. لا تحتاج إلى تحميل ملف الأندرويد، فالماك يعرض تثبيته بعد الربط.

افتح التطبيق بهذه الطريقة فقط إذا حمّلته من هذه الصفحة.

> **لم يُجرَّب بعد:** الربط برمز QR، والإغلاق التلقائي للتصحيح اللاسلكي. إذا لم يعمل الرمز، فاربط بالسلك: شغّل «تصحيح أخطاء USB» من خيارات المطور.

### أول تشغيل
1. على الهاتف: الإعدادات ← حول الهاتف ← معلومات البرنامج، واضغط «رقم الإصدار» 7 مرات. يختلف المكان بين الهواتف.
2. افتح خيارات المطور، ثم «تصحيح الأخطاء اللاسلكي»، وشغّله.
3. افتح ضفاف على الماك، واختر على الهاتف «إقران الجهاز برمز QR»، وصوّر الرمز.
4. وافق على تثبيت تطبيق الهاتف إذا أردت زر العرض ونقل الملفات.

### حل المشكلات
- **الماك متصل بنقطة اتصال الهاتف:** استخدم السلك. أندرويد لا يشغّل التصحيح اللاسلكي إلا إذا كان الهاتف متصلًا بشبكة واي فاي.
- **لا يظهر الهاتف:** تأكد أن الجهازين على شبكة واحدة، وأوقف التصحيح اللاسلكي ثم شغّله.
- **الماك يمنع البحث:** إعدادات النظام ← الخصوصية والأمن ← الشبكة المحلية.

اقرأ [صفحة الأمان والخصوصية](SECURITY.md) قبل الاستخدام.

</div>

## English

Your Android phone's screen on your Mac, with drag-and-drop files both ways. Free, open source, no server.

> **Preview 0.1.** The idea has been tried on a Galaxy S24 only. Parts of it may not work on other phones.

![Pairing screen](docs/pairing.png)

### Features explained

#### Screen and control
| Feature | What it does | How to use it |
|---|---|---|
| **Phone screen** | Shows your phone in a window you control with the mouse and trackpad | Open Difaf and tap its button on the phone, or connect the cable |
| **DeX desktop** | Shows the phone as a computer desktop with windows, on Samsung phones that support it | Difaf in the menu bar → Desktop (DeX) |
| **Type from the Mac** | The Mac's keyboard types on the phone, in Arabic and English | Click in the window and type |
| **Phone screen off** | The phone's own screen stays dark while the Mac shows it | Menu bar → Turn the phone's screen off while mirroring |
| **Smoother picture** | Less stutter over Wi-Fi for a very small delay | On by default; change it in the menu bar |
| **Best video quality** | A finer picture with more data for watching video, with DeX at 2560×1600. Far better over a cable | Menu bar → Best video quality |
| **Two-finger swipes** | One sideways swipe turns one page, as if you touched the phone | Swipe left or right with two fingers |

#### Files
| Direction | How | Where it goes |
|---|---|---|
| Phone → Mac | Share → Send to Mac → Send | The Mac's Desktop, with a sound |
| Phone → Mac | Drag it to the window's edge, as drawn below | The Mac's Desktop, with a sound |
| Mac → phone | Drop the file on the Difaf window | Download/Mac, with a card that opens the folder |

<img src="docs/drag-en.svg" width="680" alt="Long-press the file twice, then drag it to the strip at the window's edge and it arrives on the Mac desktop">

The first long press selects the file and the second lifts it. Any file type works, and several at once. Zip a whole folder first. If an app does not allow dragging, use Share.

#### Convenience and safety
- **One button on the phone** starts and stops mirroring, and can sit in Quick Settings.
- **Open at login** can be turned on in the menu bar.
- **It asks first** before sending from the share sheet, installing an APK, or using a phone on the cable.
- **Directly between your devices:** no server, account or ads.

#### What it does not do
Protected film apps such as Netflix may show black, because they forbid mirroring. It does not carry notifications or calls, and does not work with iPhone.

### Requirements
A Mac with Apple silicon and macOS 14 or later, and Android 13 or later. Nothing else to install.

### Download and first opening
1. From [Releases](../../releases) download the `mac-arm64.zip` file, open it, and move Difaf to Applications.
2. Open it. macOS will block it, because the app is not notarised by Apple.
3. Go to System Settings → Privacy & Security, scroll to the message about Difaf, and click Open Anyway. This happens once.
4. You do not need the Android file: the Mac offers to install it after pairing.

Open it this way only if you downloaded it from this page.

> **Not tried yet:** QR pairing, and switching wireless debugging off by itself. If the code does not work, pair by cable: turn on USB debugging in Developer options.

### First run
1. On the phone, open Settings → About phone → Software information and tap Build number 7 times. The place differs between phones.
2. In Developer options, turn on Wireless debugging.
3. Open Difaf on the Mac. On the phone choose Pair device with QR code and scan the code.
4. Agree to install the phone app if you want the mirroring button and file transfer.

**Using the phone's own hotspot?** Connect the cable. Android starts wireless debugging only while the phone is joined to a Wi-Fi network.

Read [Security and privacy](SECURITY.md) before you use it.

## Build · البناء

Needs the Xcode command line tools, a JDK, and Android SDK platform 36 with build-tools 36.0.0.

```bash
android/build.sh
```

```bash
mac/build.sh
```

```bash
tests/run.sh
```

## Credits · شكر

The picture and control come from [scrcpy](https://github.com/Genymobile/scrcpy) by Romain Vimont and Genymobile (Apache 2.0). Difaf is not affiliated with them, Google, Samsung or Apple. Android, Galaxy, DeX and Mac are trademarks of their owners.

Licence: [Apache 2.0](LICENSE). Software from others in the Mac download: [licenses](licenses/README.md).
