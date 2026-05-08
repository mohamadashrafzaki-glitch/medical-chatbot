import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const localizationsDelegates = [
    _AppLocalizationsDelegate(),
    // Add Flutter's built-in delegates here in the actual app
  ];

  static const _en = {
    'appName': 'MediMe',
    'tagline': 'Your Personal Health Companion',
    'welcomeBack': 'Welcome back,',
    'signIn': 'Sign In',
    'signOut': 'Sign Out',
    'email': 'Email Address',
    'password': 'Password',
    'createAccount': 'Create one',
    'dontHaveAccount': "Don't have an account?",
    'home': 'Home',
    'schedule': 'Schedule',
    'meds': 'Meds',
    'family': 'Family',
    'latestAlert': 'Latest Alert',
    'nextAppointment': 'Next Appointment',
    'viewFullSchedule': 'View Full Schedule',
    'mySchedule': 'My Schedule',
    'myScheduleDesc': 'View all Appointments & History.',
    'bookMe': 'Book Me',
    'bookMeDesc': 'Book a personalized doctor appointment.',
    'myMedication': 'My Medication',
    'myMedicationDesc': 'Manage your medications.',
    'myReports': 'My Reports',
    'myReportsDesc': 'View past medical reports and lab results.',
    'familyCare': 'Family Care',
    'familyCareDesc': 'Manage health profiles for your entire family.',
    'doctorBot': 'DoctorBot',
    'doctorBotDesc': 'AI-powered symptom checker and guide.',
    'mySummary': 'My Summary',
    'mySummaryDesc': 'Summarize DoctorBot chats.',
    'notifications': 'Notifications',
    'markAllRead': 'Mark all as read',
    'allCaughtUp': 'You are all caught up!',
    'medicationManager': 'Medication Manager',
    'addToRefillCart': 'Add to Refill Cart',
    'removeFromCart': 'Remove from Cart',
    'refillCart': 'Refill Cart',
    'proceedToCheckout': 'Proceed to Checkout',
    'markAsTaken': 'Mark as Taken',
    'markAsUntaken': 'Mark as Untaken',
    'dailySchedule': 'Daily Schedule',
    'completed': 'Completed',
    'pending': 'Pending',
    'familyMembers': 'Family Members',
    'addNewMember': 'Add New Member',
    'sendInvitation': 'Send Invitation',
    'doctorReports': 'Doctor Reports',
    'uploadNewReport': 'Upload New Report',
    'scheduleDoctor': 'Schedule Doctor',
    'findDoctors': 'Find Doctors',
    'bookAppointment': 'Book Appointment',
    'bookNow': 'Book Now',
    'appointmentConfirmed': 'Appointment Confirmed!',
    'insuranceInfo': 'Insurance Information',
    'paymentMethods': 'Payment Methods',
    'linkedAccounts': 'Linked Accounts',
    'lowStock': 'LOW STOCK',
    'dosesLeft': 'doses left',
    'askDoctorBot': 'Ask DoctorBot a health question...',
    'profile': 'Profile',
    'save': 'Save',
    'cancel': 'Cancel',
    'confirm': 'Confirm',
    'back': 'Back',
  };

  static const _ar = {
    'appName': 'ميدي مي',
    'tagline': 'رفيقك الصحي الشخصي',
    'welcomeBack': 'مرحباً بعودتك،',
    'signIn': 'تسجيل الدخول',
    'signOut': 'تسجيل الخروج',
    'email': 'البريد الإلكتروني',
    'password': 'كلمة المرور',
    'createAccount': 'إنشاء حساب',
    'dontHaveAccount': 'ليس لديك حساب؟',
    'home': 'الرئيسية',
    'schedule': 'الجدول',
    'meds': 'الأدوية',
    'family': 'العائلة',
    'latestAlert': 'آخر تنبيه',
    'nextAppointment': 'الموعد القادم',
    'viewFullSchedule': 'عرض الجدول الكامل',
    'mySchedule': 'جدولي',
    'myScheduleDesc': 'عرض جميع المواعيد والسجل.',
    'bookMe': 'احجز لي',
    'bookMeDesc': 'حجز موعد طبيب شخصي.',
    'myMedication': 'أدويتي',
    'myMedicationDesc': 'إدارة أدويتك.',
    'myReports': 'تقاريري',
    'myReportsDesc': 'عرض التقارير الطبية.',
    'familyCare': 'رعاية العائلة',
    'familyCareDesc': 'إدارة الملفات الصحية لعائلتك.',
    'doctorBot': 'دكتور بوت',
    'doctorBotDesc': 'فاحص أعراض بالذكاء الاصطناعي.',
    'mySummary': 'ملخصي',
    'mySummaryDesc': 'تلخيص محادثات دكتور بوت.',
    'notifications': 'الإشعارات',
    'markAllRead': 'تحديد الكل كمقروء',
    'allCaughtUp': 'أنت على اطلاع!',
    'medicationManager': 'مدير الأدوية',
    'addToRefillCart': 'إضافة إلى سلة التعبئة',
    'removeFromCart': 'إزالة من السلة',
    'refillCart': 'سلة إعادة التعبئة',
    'proceedToCheckout': 'المتابعة إلى الدفع',
    'markAsTaken': 'وضع علامة كمأخوذ',
    'markAsUntaken': 'وضع علامة كغير مأخوذ',
    'dailySchedule': 'الجدول اليومي',
    'completed': 'مكتمل',
    'pending': 'معلق',
    'familyMembers': 'أفراد العائلة',
    'addNewMember': 'إضافة عضو جديد',
    'sendInvitation': 'إرسال الدعوة',
    'doctorReports': 'تقارير الطبيب',
    'uploadNewReport': 'تحميل تقرير جديد',
    'scheduleDoctor': 'حجز طبيب',
    'findDoctors': 'البحث عن أطباء',
    'bookAppointment': 'حجز موعد',
    'bookNow': 'احجز الآن',
    'appointmentConfirmed': 'تم تأكيد الموعد!',
    'insuranceInfo': 'معلومات التأمين',
    'paymentMethods': 'طرق الدفع',
    'linkedAccounts': 'الحسابات المرتبطة',
    'lowStock': 'مخزون منخفض',
    'dosesLeft': 'جرعة متبقية',
    'askDoctorBot': 'اسأل DoctorBot سؤالاً صحياً...',
    'profile': 'الملف الشخصي',
    'save': 'حفظ',
    'cancel': 'إلغاء',
    'confirm': 'تأكيد',
    'back': 'رجوع',
  };

  String t(String key) {
    final map = locale.languageCode == 'ar' ? _ar : _en;
    return map[key] ?? key;
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'ar'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate old) => false;
}
