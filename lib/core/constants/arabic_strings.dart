/// Centralized Arabic UI strings for the Muslim Pack app.
///
/// Keeping every user-facing label here makes it easy to audit the Arabic
/// copy and to keep notification/UI wording consistent.
class ArabicStrings {
  const ArabicStrings._();

  static const appName = 'زاد المسلم';

  // Navigation
  static const tabToday = 'صلوات اليوم';
  static const tabCalendar = 'التقويم';
  static const tabQada = 'القضاء';
  static const tabSettings = 'الإعدادات';

  // Common
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const close = 'إغلاق';
  static const confirm = 'تأكيد';
  static const undo = 'تراجع';
  static const done = 'تم';
  static const yes = 'نعم';
  static const no = 'لا';
  static const retry = 'إعادة المحاولة';
  static const loading = 'جارٍ التحميل...';
  static const errorGeneric = 'حدث خطأ غير متوقع، حاول مرة أخرى.';
  static const minutes = 'دقيقة';
  static const minuteShort = 'د';
  static const rakahs = 'ركعات';

  // Prayer names
  static const fajr = 'الفجر';
  static const sunrise = 'الشروق';
  static const dhuhr = 'الظهر';

  /// Jumu'ah replaces Dhuhr on Fridays. Notification templates already say
  /// "صلاة %s", so the bare name keeps those sentences natural.
  static const fridayPrayer = 'الجمعة';
  static const asr = 'العصر';
  static const maghrib = 'المغرب';
  static const isha = 'العشاء';

  // Status labels
  static const statusUpcoming = 'قادمة';
  static const statusActivePending = 'حالية - بانتظار الصلاة';
  static const statusDoneOnTime = 'تمت في وقتها';
  static const statusMissed = 'فائتة';
  static const statusQadaDone = 'تم قضاؤها';
  static const prayed = 'صليت';
  static const prayedNow = 'صليت الآن';
  static const prayedIsha = 'صليت العشاء';
  static const acceptedByAllah = 'تقبل الله!';
  static const missedBadge = 'فائتة';

  // Today screen
  static const todayTitle = 'صلوات اليوم';
  static const nextReminderAt = 'التذكير القادم الساعة';
  static const timeLeft = 'الوقت المتبقي';
  static const crossMidnightIsha = 'صلاة العشاء (الليلة الحالية) لم تُسجّل بعد';
  static const sunriseMilestone = 'انتهى وقت الفجر';
  static const fajrLateWarning = 'خرج وقت الشروق';
  static const totalDebt = 'متبقي في ذمتك';
  static const prayerWord = 'صلاة';
  static const quickQada = 'قضاء سريع';
  static const nextPrayer = 'الصلاة القادمة';
  static const activePrayer = 'الصلاة الحالية';
  static const markPrayerDone = 'صليت الصلاة الآن';
  static const todayLocationUnavailable = 'الموقع غير محدد';

  // Onboarding
  static const onboarding = 'البداية';
  static const next = 'التالي';
  static const previous = 'السابق';
  static const startNow = 'ابدأ الآن';
  static const finish = 'إنهاء';
  static const stepOneTitle = 'الموقع والمظهر';
  static const stepTwoTitle = 'أذونات التنبيه بالخلفية';
  static const stepThreeTitle = 'فوائت الصلاة السابقة (اختياري)';
  static const detectLocation = 'تحديد موقعي تلقائياً (GPS)';
  static const chooseCityManually = 'اختيار مدينة يدوياً';
  static const enterCoordinatesManually = 'إدخال خط العرض والطول يدوياً';
  static const latitude = 'خط العرض';
  static const longitude = 'خط الطول';
  static const locationName = 'اسم الموقع';
  static const invalidCoordinates =
      'أدخل خط عرض بين -90 و90 وخط طول بين -180 و180.';
  static const calculationMethod = 'طريقة الحساب';
  static const madhab = 'المذهب الفقهي';
  static const madhabShafi = 'الشافعي';
  static const madhabHanafi = 'الحنفي';
  static const madhabHint =
      'يؤثر فقط على وقت صلاة العصر: الشافعي عند ظلٍّ بطول الجسم، والحنفي عند ظلٍّ بطولين (فيتأخر العصر).';
  static const themeColor = 'لون التطبيق';
  static const permissionsIntro =
      'لكي تعمل التنبيهات بدقة في الخلفية، يلزم منح الأذونات التالية.';
  static const permissionNotifications = 'إشعارات الصلاة';
  static const permissionNotificationsDesc = 'إظهار تنبيهات الصلاة على الشاشة.';
  static const permissionExactAlarms = 'المنبهات الدقيقة بالوقت المحدد';
  static const permissionExactAlarmsDesc =
      'جدولة التنبيهات في وقتها بدون تأخير.';
  static const permissionBattery = 'تجاوز قيود البطارية (مهم جداً)';
  static const permissionBatteryDesc =
      'يمنع النظام من إيقاف التنبيهات عند إغلاق الشاشة.';
  static const permissionFullScreen = 'إظهار المنبه فوق شاشة القفل';
  static const permissionFullScreenDesc =
      'يعرض منبه الفجر فوق شاشة القفل عند الحاجة.';
  static const permissionGranted = 'ممنوح';
  static const permissionDenied = 'غير ممنوح';
  static const permissionEnable = 'تفعيل';
  static const locationPermissionDenied =
      'تعذر تحديد الموقع. يمكنك اختيار مدينة يدوياً.';
  static const noPreviousQada = 'لا يوجد فوائت سابقة';
  static const havePreviousQada = 'لدي صلوات فائتة أريد جدولتها';
  static const bulkEstimator = 'حاسبة الفوائت';
  static const years = 'سنوات';
  static const months = 'أشهر';
  static const days = 'أيام';
  static const applyToAll = 'تطبيق على الصلوات الخمس';
  static const customQadaCounts = 'عدد الفوائت لكل صلاة';
  static const onboardingDone = 'تم إعداد التطبيق بنجاح';

  // Calendar
  static const calendarTitle = 'التقويم';
  static const goToToday = 'اليوم';
  static const pickMonth = 'اختيار شهر';
  static const shamiMonthNamesToggle = 'أسماء الأشهر الشامية';
  static const shamiMonthNamesDesc =
      'كانون الأول، كانون الثاني، تشرين الأول بدلاً من ديسمبر، يناير، أكتوبر';
  static const summaryOnTime = 'في وقتها';
  static const summaryQada = 'مقضية';
  static const summaryMissed = 'فائتة غير مقضية';
  static const legend = 'دليل الألوان';
  static const dayDetails = 'تفاصيل اليوم';
  static const noPrayersForDay = 'لا توجد صلوات مسجلة لهذا اليوم';
  static const tapDayToInspect = 'اضغط على أي يوم لعرض تفاصيله وتعديل حالته.';
  static const calendarSunnahStarsLegend = 'سنن منجزة';

  // Prayer streaks
  static const streakGold = 'ذهبي';
  static const streakSilver = 'فضي';
  static const streakGoldHint = 'صلوات متتالية في وقتها';
  static const streakSilverHint = 'صلوات متتالية مع قضاء مشروط';
  static const streakSilverPending = 'بانتظار الصلاة التالية';
  static const streakBest = 'الأفضل';
  static const streakRulesTitle = 'كيف تُحسب السلسلة';
  static const streakRulesBody = '''
تُحسب السلسلة لكل صلاة فرض على حدة، بالترتيب: الفجر ثم الظهر ثم العصر ثم المغرب ثم العشاء ثم فجر اليوم التالي. العشاء تبقى على يومها حتى بعد منتصف الليل.

الذهبي: سلسلة صلوات سُجّلت في وقتها فقط. أي قضاء أو فوات يعيد الذهبي إلى صفر. تسجيل "صليتها بوقتها" ولو متأخراً يمدّ الذهبي والفضي معاً.

الفضي: نفس السلسلة، مع السماح بقضاء واحد في الوسط إذا تحققت ثلاثة شروط معاً:
• الصلاة التي قبل القضاء سُجّلت في وقتها. القضاء لا يبدأ سلسلة فضية، ولا يجوز قضاءان متتاليان.
• الصلاة التي بعد القضاء سُجّلت في وقتها، أو ما زالت قادمة أو حالية. في هذه الحالة تبقى السلسلة معلّقة حتى تُحسم الصلاة التالية.
• وقت تسجيل القضاء يقع داخل نافذة الصلاة التالية.

القضاء المتأخر ما زال يسدّد الدين، لكنه لا يُبقي الفضي. القضاء من رصيد الفوائت القديمة لا يؤثر على السلسلة. الصلاة الحالية التي لم تُسجَّل بعد لا تقطع السلسلة، أما الفائتة فتقطعها. السنن والنوافل لا تدخل في الحساب.''';
  static const calendarMonthEmpty = 'لا توجد بيانات لهذا الشهر بعد.';

  // Qada
  static const qadaTitle = 'القضاء';
  static const qadaSummaryTitle = 'إجمالي الصلوات المتبقية';
  static const qadaCustomPart = 'فوائت قديمة مخصصة';
  static const qadaCalendarPart = 'فوائت التقويم';
  static const qadaProgress = 'نسبة ما تم قضاؤه';
  static const qadaPace = 'بمعدل %s قضاء يومياً، تختم الفوائت خلال %s يوم';
  static const undoLastQada = 'تراجع عن آخر قضاء';
  static const qadaCalculator = 'حاسبة / إضافة فوائت';
  static const payOneQada = 'قضيت صلاة %s (-1)';
  static const customBalance = 'رصيد مخصص';
  static const calendarMissed = 'فوائت التقويم';
  static const calendarHealingHint =
      'الضغط الآن يحوّل فوائت التقويم إلى مقضية تلقائياً';
  static const noRemainingDebt = 'لا يوجد قضاء متبقٍ لهذه الصلاة';
  static const qadaHealedCalendar =
      'تقبل الله! تم تحويل صلاة %s ليوم %s في التقويم إلى مقضية';
  static const qadaPaidCustom = 'تقبل الله! تم خصم قضاء صلاة %s';
  static const noQadaToUndo = 'لا يوجد قضاء مسجل للتراجع عنه';
  static const qadaUndone = 'تم التراجع عن آخر قضاء';
  static const qadaCountNegative = 'لا يمكن أن يكون العدد سالباً';
  static const addCustomQada = 'إضافة فوائت مخصصة';
  static const editCustomQada = 'تعديل رصيد الفوائت المخصصة';
  static const qadaLogs = 'سجل القضاء';
  static const nothingRemaining = 'لا توجد فوائت متبقية، تقبل الله منك.';
  static const qadaListTitle = 'الفوائت';
  static const qadaSort = 'ترتيب';
  static const qadaSortByType = 'حسب النوع';
  static const qadaSortOldest = 'من الأقدم إلى الأحدث';
  static const payThisQada = 'قضيت هذه الصلاة';

  // Resolve specific prayer
  static const resolvePrayerTitle = 'تسوية صلاة فائتة';
  static const prayedOnTimeCorrection = 'صليتها بوقتها (نسيت التسجيل)';
  static const madeUpSpecificDayNow = 'قضيت صلاة هذا اليوم الآن';
  static const resolveDone = 'تم تحديث حالة الصلاة';
  static const futurePrayerCannotBeMarked =
      'لا يمكن تسجيل صلاة لم يدخل وقتها بعد.';

  // Settings
  static const settingsTitle = 'الإعدادات';
  static const settingsHubHint = 'اختر قسماً للتعديل';
  static const settingsGroupExperience = 'التجربة والتخصيص';
  static const settingsGroupData = 'البيانات والموثوقية';
  static const settingsEnabledShort = 'مفعّل';
  static const settingsDisabledShort = 'متوقف';
  static const appearanceCard = 'المظهر والألوان';
  static const themeMode = 'وضع المظهر';
  static const themeSystem = 'تلقائي';
  static const themeLight = 'فاتح';
  static const themeDark = 'داكن';
  static const colorPresets = 'ألوان التطبيق الجاهزة';
  static const customColor = 'اختيار لون مخصص...';
  static const backupCard = 'النسخ الاحتياطي والاستعادة (قاعدة البيانات)';
  static const backupCardHub = 'النسخ الاحتياطي والاستعادة';
  static const backupCardShort = 'النسخ الاحتياطي';
  static const lastBackupAt = 'آخر نسخة احتياطية';
  static const neverBackedUp = 'لم يتم إنشاء نسخة بعد';
  static const saveDbFile = 'حفظ ملف DB';
  static const shareDbFile = 'مشاركة ملف DB';
  static const importDbFile = 'استيراد قاعدة بيانات (.db)';
  static const backupCreated = 'تم إنشاء النسخة الاحتياطية بنجاح';
  static const backupFailed = 'تعذر إنشاء النسخة الاحتياطية';
  static const importInstruction =
      'اختر ملف نسخة احتياطية (.db) للتحقق منه قبل الاستعادة.';
  static const backupInvalid = 'الملف المختار ليس نسخة احتياطية صالحة';
  static const backupInspectionTitle = 'مراجعة النسخة الاحتياطية';
  static const backupDaysTracked = 'عدد الأيام المسجلة';
  static const backupDonePrayers = 'عدد الصلوات المكتملة';
  static const backupRemainingDebt = 'عدد الفوائت المتبقية';
  static const backupCreatedAt = 'تاريخ النسخة';
  static const restoreWarning =
      'سيتم استبدال بياناتك الحالية بالكامل بالبيانات الموجودة في هذه النسخة.';
  static const restoreNow = 'استعادة هذه النسخة';
  static const restoreSuccess = 'تم استعادة النسخة الاحتياطية بنجاح';
  static const restoreFailed = 'تعذر استعادة النسخة الاحتياطية';
  static const cancelImport = 'إلغاء الاستيراد';
  static const prayerSettingsCard = 'المواقيت والتنبيهات المتكررة';
  static const repeatInterval = 'فاصل تكرار التنبيه عند عدم الصلاة';
  static const preReminder = 'تذكير قبل الأذان';
  static const disabled = 'بدون';
  static const fajrCutoff = 'نهاية تكرار الفجر';
  static const fajrCutoffSunrise = 'عند الشروق (موصى به)';
  static const fajrCutoffDhuhr = 'الاستمرار حتى الظهر';
  static const ishaCutoff = 'نهاية تكرار العشاء ليلاً';
  static const ishaCutoffMidnight = 'عند منتصف الليل الشرعي';
  static const ishaCutoffMidnightHint = 'يتوقف التذكير ليلاً حتى لا يوقظك';
  static const ishaCutoffFajr = 'الاستمرار حتى الفجر';
  static const maxRepeats = 'الحد الأقصى للتكرار';
  static const unlimited = 'غير محدود';
  static const strictAlarmClock = 'استخدام ساعة المنبه لنظام أندرويد';
  static const strictAlarmClockDesc =
      'يجعل الإشعارات تظهر كمنبه نظامي صارم (قد يتأثر بصوت الجهاز).';
  static const alertModes = 'طريقة تنبيه كل صلاة';
  static const alertNotification = 'إشعار تفاعلي';
  static const alertFullscreen = 'منبه كامل الشاشة';
  static const alertSilent = 'صامت بدون تنبيه';
  static const perPrayerOffsets = 'تعديل دقائق المواقيت';
  static const offsetMinutes = 'دقائق';
  static const alarmAudio = 'صوت المنبه';
  static const defaultSystemSound = 'الصوت الافتراضي للنظام';
  static const chooseAudioFile = 'اختيار ملف صوتي من الجهاز';
  static const customAudioSelected = 'تم اختيار ملف صوتي مخصص';
  static const audioSelectionFailed = 'تعذر اختيار الملف الصوتي';
  static const locationAndMethod = 'الموقع وطريقة الحساب';
  static const editLocation = 'تعديل الموقع';
  static const healthCard = 'موثوقية العمل في الخلفية (أندرويد)';
  static const healthCardHub = 'موثوقية العمل في الخلفية';
  static const healthNotifications = 'إشعارات النظام';
  static const healthExactAlarms = 'المنبهات الدقيقة';
  static const healthFullScreen = 'المنبه فوق شاشة القفل';
  static const healthBattery = 'تجاوز قيود البطارية';
  static const healthLocation = 'إذن الموقع';
  static const healthStorage = 'الوصول إلى الملفات (للنسخ الاحتياطي)';
  static const healthGranted = 'يعمل';
  static const healthMissing = 'يحتاج تفعيل';
  static const healthChecking = 'جارٍ الفحص...';
  static const oemGuide = 'تعليمات هواتف شاومي وسامسونج وأوبو';
  static const oemGuideBody = '''
• شاومي/ريديمي: الإعدادات ← التطبيقات ← إدارة التطبيقات ← زاد المسلم ← التحكم التلقائي في التشغيل (تفعيل)، ثم توفير الطاقة ← بدون قيود.
• سامسونج: الإعدادات ← العناية بالبطارية ← الحد من استهلاك الخلفية ← أضف زاد المسلم إلى التطبيقات غير المقيدة.
• أوبو/ريلمي: الإعدادات ← البطارية ← تحسين استهلاك الطاقة ← اسمح لزاد المسلم بالعمل في الخلفية.
• الجميع: اسمح بالإشعارات والمنبهات الدقيقة، وثبّت التطبيق في قائمة التطبيقات الحديثة.''';
  static const refreshHealth = 'تحديث الحالة';
  static const requestAllPermissions = 'طلب جميع الأذونات';
  static const openSystemSettings = 'فتح إعدادات النظام';
  static const settingsSaved = 'تم حفظ الإعدادات';
  static const advancedSettings = 'إعدادات متقدمة';
  static const hijriOffset = 'تعديل التاريخ الهجري (أيام)';

  // Alarm screen
  static const alarmTimeFor = 'حان وقت صلاة %s';
  static const alarmBeforePrayerSunnahs = 'سنن قبل الصلاة';
  static const alarmBody = 'حي على الصلاة';
  static const alarmReminderNumber = 'تذكير رقم %s - لم تسجل الصلاة بعد';
  static const alarmPrayedButton = 'صليت (إيقاف وتسجيل الصلاة)';
  static const alarmSunnahDoneButton = 'صليت (إيقاف وتسجيل %s)';
  static const alarmSunnahFollowupDoneButton = 'سجّلتها (إيقاف وتسجيل السنن)';
  static const alarmSunnahBody = 'حان وقت %s';
  static const alarmSnoozeButton = 'تذكير بعد %s دقيقة';
  static const alarmStopped = 'تم إيقاف المنبه';

  // Notification templates
  static const notifPreTitle = 'اقترب أذان %s';
  static const notifPreBody = 'باقي %s دقائق على صلاة %s';
  static const notifNagTitle = 'حان وقت صلاة %s';
  static const notifNagBody = 'لم تسجل صلاة %s بعد. اضغط "صليت" عند الانتهاء.';
  static const notifActionMarkDone = 'صليت';
  static const notifSnooze = 'تذكير لاحقاً';

  // Sunnah reminder notifications
  static const notifSunnahChannelName = 'تذكيرات السنن';
  static const notifSunnahChannelDescription =
      'تذكيرات مؤقتة للنوافل والسنن المرتبطة بالفريضة.';
  static const notifSunnahFollowupTitle = 'سنن %s';
  static const notifSunnahFollowupBody = 'بقي من سنن %s: %s';
  static const notifSunnahTimedTitle = 'تذكير: %s';
  static const notifSunnahTimedBody = 'حان وقت %s. اضغط "صليت" عند الانتهاء.';
  static const sunnahHintPrefix = 'لا تنسَ:';
  static const sunnahListSeparator = '، ';
  static const sunnahActionLogged = 'سجّلتها';

  // Motivation / feedback
  static const celebrationDone =
      'تقبل الله! سُجلت صلاة %s في وقتها. إن أخطأت يمكنك التراجع.';
  static const dayComplete = 'ما شاء الله! أتممت صلوات هذا اليوم.';

  // Workmanager task names
  static const workReplenishTask = 'replenish_schedule';
  static const workReplenishUnique = 'muslim_pack_replenish';

  // Backup filename prefix
  static const backupFilePrefix = 'muslim_pack_backup';
  static const backupShareTitle = 'نسخة احتياطية - زاد المسلم';

  // Hero scene
  static const heroSceneSection = 'مشهد بطاقة المواقيت';
  static const heroSceneStyleLabel = 'نمط المشهد';
  static const heroSceneAnimatedLabel = 'تحريك المشهد';
  static const heroScenePreview = 'معاينة المشهد';
  static const activePrayerCompleted = 'تمت صلاة %s';
  static const nextPrayerHint = 'الصلاة القادمة';
  static const backupSunnahs = 'عدد السنن المسجلة';

  // Automatic backups
  static const autoBackupSection = 'النسخ الاحتياطي التلقائي';
  static const autoBackupEnabled = 'نسخة يومية تلقائية';
  static const autoBackupEnabledDesc =
      'تُنشأ كل يوم عند 00:00 داخل مجلد Muslim Pack/backups';
  static const autoBackupNow = 'نسخ احتياطي الآن';
  static const autoBackupLocation = 'مكان الحفظ';
  static const autoBackupPathValue = 'Muslim Pack/backups';
  static const autoBackupSchedule = 'الموعد';
  static const autoBackupScheduleValue = '00:00 يومياً';
  static const autoBackupRetention = 'الاحتفاظ';
  static const autoBackupRetentionValue = 'جميع النسخ تبقى ولا تُحذف تلقائياً';
  static const autoBackupLastAt = 'آخر نسخة تلقائية';
  static const autoBackupNoneYet = 'لا توجد نسخة بعد';
  static const autoBackupPermissionNeeded =
      'النسخ التلقائي يحتاج إذن الوصول إلى الملفات';
  static const autoBackupPermissionDenied = 'لم يتم منح إذن الوصول إلى الملفات';
  static const autoBackupGrantPermission = 'منح الإذن';
  static const autoBackupHubNeedsPermission = 'يحتاج إذن الوصول';
  static const autoBackupListTitle = 'النسخ التلقائية';
  static const autoBackupEmpty = 'لا توجد نسخ تلقائية بعد';
  static const autoBackupShowAll = 'عرض جميع النسخ (%s)';
  static const autoBackupRestore = 'استعادة';
  static const autoBackupDelete = 'حذف';
  static const autoBackupDeleteTitle = 'حذف النسخة الاحتياطية';
  static const autoBackupDeleteConfirm =
      'هل تريد حذف هذه النسخة الاحتياطية نهائياً؟';
  static const autoBackupDeleted = 'تم حذف النسخة الاحتياطية';
  static const autoBackupCreated = 'تم إنشاء النسخة الاحتياطية التلقائية بنجاح';
  static const autoBackupFailed = 'تعذر إنشاء النسخة الاحتياطية التلقائية';
  static const autoBackupAlreadyExists = 'نسخة اليوم موجودة بالفعل';
  static const autoBackupOverwriteConfirm =
      'توجد نسخة اليوم بالفعل. هل تريد استبدالها بنسخة جديدة؟';
  static const autoBackupNotEncryptedTip =
      'النسخ غير مشفرة؛ أي شخص لديه وصول لمجلد Muslim Pack يمكنه قراءتها.';
  static const autoBackupSurvivesUninstallTip =
      'تبقى النسخ بعد حذف التطبيق، لكن قد تحتاج لمنح إذن الوصول مرة أخرى بعد إعادة التثبيت.';
  static const autoBackupDontDeleteFolderTip =
      'لا تحذف مجلد Muslim Pack من ذاكرة الجهاز.';
  static const autoBackupExtraExportTip =
      'يمكنك دائماً استخدام الحفظ أو المشاركة لنسخة خارجية إضافية.';
  static const autoBackupExactAlarmTip =
      'قد يتأخر النسخ خارج التطبيق حتى يتم منح إذن المنبهات الدقيقة؛ سيتم التعويض عند فتح التطبيق.';
  static const autoBackupPromptTitle = 'النسخ الاحتياطي التلقائي';
  static const autoBackupPromptBody =
      'لإنشاء نسخة يومية تلقائياً عند منتصف الليل داخل مجلد Muslim Pack/backups، يحتاج التطبيق إلى إذن الوصول إلى الملفات. لا يتم إرسال أي بيانات خارج جهازك، وتبقى النسخ بعد حذف التطبيق. يمكنك منح الإذن الآن أو لاحقاً من الإعدادات.';
  static const autoBackupPromptLater = 'لاحقاً';

  // Sunnah & Nawafil
  static const sunnahCard = 'السنن والنوافل';
  static const sunnahSubtitleNote =
      'لا قضاء على السنن والنوافل؛ لكن يمكن تفعيل تذكيرات مؤقتة للنوافل، وتذكير بالسنن المرتبطة بعد أداء الفريضة.';
  static const sunnahTimedRemindersSection = 'تذكيرات النوافل';
  static const sunnahRemindDuha = 'تذكير صلاة الضحى';
  static const sunnahRemindDuhaWindow =
      'من بعد الشروق بربع ساعة إلى قبل الظهر بربع ساعة';
  static const sunnahRemindWitr = 'تذكير صلاة الوتر';
  static const sunnahRemindWitrWindow = 'بعد العشاء بعشر دقائق إلى طلوع الفجر';
  static const sunnahRemindQiyam = 'تذكير قيام الليل';
  static const sunnahRemindQiyamWindow =
      'من بداية الثلث الأخير من الليل إلى الفجر';
  static const sunnahReminderAlarm = 'منبه كامل الشاشة لتذكيرات السنن';
  static const sunnahReminderAlarmDesc =
      'يرن منبه الصلاة عند تذكير النافلة أو السنن بعد الفريضة، بدل الإشعار.';
  static const sunnahEnableTracking = 'تفعيل تتبع السنن والنوافل';
  static const sunnahShowNonConfirmed = 'إظهار السنن غير المؤكدة';
  static const sunnahShowNonConfirmedDesc =
      'قبل العصر والمغرب والعشاء، وركعتان إضافيتان بعد الظهر';
  static const sunnahShowDailyCard = 'إظهار بطاقة النوافل اليومية';
  static const sunnahShowDailyCardDesc =
      'الضحى والوتر وقيام الليل ونوافل الأسباب';
  static const sunnahShowWitrAfterIsha = 'إظهار الوتر ضمن سنن العشاء';
  static const sunnahCustomize = 'تخصيص السنن وعدد الركعات الافتراضي';
  static const sunnahLinkedLabel = 'السنن المرتبطة:';
  static const sunnahAndRawatib = 'السنن والرواتب';
  static const sunnahOccasionalLabel = 'نوافل الأسباب والتطوع:';
  static const nawafilCardTitle = 'السنن والنوافل اليومية';
  static const nawafilActiveNow = 'وقتها الآن';
  static const nawafilAddOther = 'تسجيل نافلة أخرى';
  static const nawafilPickerTitle = 'اختيار نافلة';
  static const rakahCount = 'عدد الركعات';
  static const rakahShortSuffix = 'ركعة';

  // Calendar tiers
  static const calendarTierToggle = 'تمييز الأيام المكتملة في التقويم';
  static const calendarTierLegendRare = 'مكتمل بقضاء';
  static const calendarTierLegendEpic = 'فروض كاملة';
  static const calendarTierLegendLegendary = 'فروض ورواتب';
  static const calendarTierLegendMythic = 'فروض ورواتب ونوافل';
}
