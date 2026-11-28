import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_storage.dart';

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    _load();
    return const Locale('en');
  }

  Future<void> _load() async {
    final code = await LocalStorage.getLanguage();
    if (code == 'hi' || code == 'en') {
      state = Locale(code!);
    }
  }

  Future<void> setLocale(String code) async {
    state = Locale(code);
    await LocalStorage.setLanguage(code);
  }
}

class AppStrings {
  static const Map<String, Map<String, String>> _values = {
    'en': {
      'appName': 'My Dairy',
      'tagline': 'Fresh Milk Collection & Ledger',
      'customerLogin': 'Farmer / Customer',
      'adminLogin': 'Dairy Admin',
      'amcuIdOrPhone': 'AMCU ID or Phone',
      'username': 'Admin Username',
      'password': 'Password',
      'rememberMe': 'Keep me signed in',
      'signIn': 'Sign In',
      'forgotPassword': 'Forgot password?',
      'home': 'Home',
      'passbook': 'Passbook',
      'alerts': 'Alerts',
      'profile': 'Profile',
      'slips': 'Milk Slips',
      'todayCollection': "Today's Collection",
      'morning': 'Morning',
      'evening': 'Evening',
      'total': 'Total',
      'litres': 'Litres',
      'fat': 'Fat',
      'snf': 'SNF',
      'amount': 'Amount',
      'pouringDays': 'Pouring Days',
      'monthlyMilk': 'Monthly Milk',
      'monthlyEarnings': 'Monthly Earnings',
      'balance': 'Net Balance',
      'recentPayments': 'Recent Payments',
      'all': 'All',
      'milk': 'Milk',
      'payments': 'Payments',
      'exportPdf': 'Export PDF',
      'share': 'Share',
      'offlineBanner': 'Offline mode — showing cached data',
      'language': 'Language',
      'theme': 'Appearance',
      'logout': 'Sign Out',
      'news': 'Dairy News',
      'about': 'About Dairy',
      'dashboard': 'Dashboard',
      'customers': 'Customers',
      'entries': 'Milk Entries',
      'amcu': 'AMCU Live',
      'reports': 'Reports',
      'settings': 'Settings',
      'advances': 'Advances',
    },
    'hi': {
      'appName': 'माई डेयरी',
      'tagline': 'ताज़ा दूध संग्रह एवं खाता बही',
      'customerLogin': 'किसान / ग्राहक',
      'adminLogin': 'डेयरी एडमिन',
      'amcuIdOrPhone': 'AMCU आईडी या फ़ोन',
      'username': 'एडमिन यूज़रनेम',
      'password': 'पासवर्ड',
      'rememberMe': 'लॉगिन याद रखें',
      'signIn': 'लॉगिन करें',
      'forgotPassword': 'पासवर्ड भूल गए?',
      'home': 'होम',
      'passbook': 'पासबुक',
      'alerts': 'सूचनाएं',
      'profile': 'प्रोफ़ाइल',
      'slips': 'दूध पर्चियां',
      'todayCollection': 'आज का संग्रह',
      'morning': 'सुबह',
      'evening': 'शाम',
      'total': 'कुल',
      'litres': 'लीटर',
      'fat': 'फैट',
      'snf': 'एसएनएफ',
      'amount': 'राशि',
      'pouringDays': 'दूध के दिन',
      'monthlyMilk': 'मासिक दूध',
      'monthlyEarnings': 'मासिक कमाई',
      'balance': 'शेष राशि',
      'recentPayments': 'हाल के भुगतान',
      'all': 'सभी',
      'milk': 'दूध',
      'payments': 'भुगतान',
      'exportPdf': 'PDF डाउनलोड',
      'share': 'शेयर करें',
      'offlineBanner': 'ऑफ़लाइन मोड — सहेजा गया डेटा दिख रहा है',
      'language': 'भाषा',
      'theme': 'थीम',
      'logout': 'लॉगआउट',
      'news': 'डेयरी समाचार',
      'about': 'डेयरी के बारे में',
      'dashboard': 'डैशबोर्ड',
      'customers': 'ग्राहक',
      'entries': 'दूध प्रविष्टियाँ',
      'amcu': 'AMCU लाइव',
      'reports': 'रिपोर्ट्स',
      'settings': 'सेटिंग्स',
      'advances': 'अग्रिम राशि',
    },
  };

  static String t(Locale locale, String key) {
    final lang = _values[locale.languageCode] ?? _values['en']!;
    return lang[key] ?? _values['en']![key] ?? key;
  }
}
