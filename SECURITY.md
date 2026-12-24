# الأمان والخصوصية · Security and privacy

<div dir="rtl">

## العربية
- **لا خادم ولا حساب ولا تتبع.** ينتقل كل شيء مباشرة بين جهازيك.
- **يعتمد على تصحيح أخطاء أندرويد (adb).** الماك المقترن يستطيع التحكم الكامل بالهاتف، فلا تقرن إلا جهازك.
- **استخدمه على شبكة تثق بها.** اتصال adb مشفّر، والهاتف يتحقق من الماك، لكن adb على الماك لا يتحقق من هوية الهاتف. قد يستطيع مهاجم على شبكتك نفسها انتحال هاتفك واستقبال ما تكتبه أو ترسله. السلك يتجنب ذلك.
- **يُغلق التصحيح اللاسلكي تلقائيًا** عند إغلاق العرض، أو خلال نحو 10 دقائق من انقطاع الماك إذا شُغّل من زر ضفاف. إذا شغّلته أنت من الإعدادات ثم انقطع الاتصال، فأغلقه بنفسك.
- **لا يُرسل ملف من قائمة المشاركة** دون ضغطة تأكيد على الهاتف، ولا يُثبَّت ملف APK تسحبه دون سؤالك.
- الملفات المستلمة توضع عليها علامة التنزيل ليفحصها الماك.

</div>

## English
- **No server, account or tracking.** Everything goes directly between your two devices.
- **It relies on Android debugging (adb).** A paired Mac has full control of the phone, so pair only your own.
- **Use it on a network you trust.** The adb connection is encrypted and the phone checks the Mac, but adb on the Mac does not check the phone's identity. An attacker on the same network could pose as your phone and receive what you type or send. A cable avoids this.
- **Wireless debugging is switched off** when you close the mirror, or about 10 minutes after the Mac is lost if it was started with the Difaf button. If you turned it on in Settings and the connection drops, turn it off yourself.
- **Nothing is sent from the share sheet** without a confirming tap on the phone, and a dropped APK is not installed without asking.
- Received files carry the download mark, so macOS checks them.

## Phone permissions · أذونات تطبيق الهاتف
| Permission | Why · السبب |
|---|---|
| `WRITE_SECURE_SETTINGS` | Turn wireless debugging on and off · تشغيل التصحيح اللاسلكي وإيقافه |
| `SYSTEM_ALERT_WINDOW` | The drag strip and the arrival card · شريط السحب وبطاقة الوصول |
| `FOREGROUND_SERVICE` | Keep the strip while the Mac is connected · إبقاء الشريط أثناء الاتصال |
| `ACCESS_NETWORK_STATE` | Show whether Wi-Fi is on · إظهار حالة الواي فاي |

## Reporting · الإبلاغ عن ثغرة
Use **Security → Report a vulnerability** on GitHub, not a public issue.
