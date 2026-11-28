import 'package:another_telephony/telephony.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:url_launcher/url_launcher.dart';

class AlertResult {
  final int sent, failed;
  final String? problem;
  const AlertResult(this.sent, this.failed, this.problem);
}

/// Dispatches SMS and placed calls to contacts or emergency services.
/// Tries direct SMS (via Telephony plugin) with seamless fallback to the system SMS composer.
class Emergency {
  static Future<bool> prepare() async {
    try {
      final telephony = Telephony.instance;
      final ok = await telephony.requestPhoneAndSmsPermissions;
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Sends SMS to all specified contacts. Tries direct SMS first (via Telephony plugin),
  /// and falls back to opening the system SMS app if permissions are denied or unsupported.
  static Future<AlertResult> sendAll(List<String> contacts, String message) async {
    if (contacts.isEmpty) return const AlertResult(0, 0, null);
    int sent = 0;
    int failed = 0;
    String? problem;

    try {
      final telephony = Telephony.instance;
      final isCapable = await telephony.isSmsCapable ?? false;
      if (isCapable) {
        for (final number in contacts) {
          try {
            await telephony.sendSms(to: number, message: message);
            sent++;
          } catch (e) {
            failed++;
            problem = e.toString();
          }
        }
        if (sent > 0) {
          return AlertResult(sent, failed, problem);
        }
      }
    } catch (e) {
      problem = e.toString();
    }

    // Fallback: open default SMS app with the contacts
    try {
      final uri = Uri.parse('sms:${contacts.join(',')}?body=${Uri.encodeComponent(message)}');
      final ok = await launchUrl(uri);
      return AlertResult(ok ? contacts.length : 0, ok ? 0 : contacts.length, problem);
    } catch (e) {
      return AlertResult(0, contacts.length, e.toString());
    }
  }

  /// Sends SMS to a single contact, attempting direct SMS first.
  static Future<bool> sendSingleSms(String number, String message) async {
    try {
      final telephony = Telephony.instance;
      final isCapable = await telephony.isSmsCapable ?? false;
      if (isCapable) {
        await telephony.sendSms(to: number, message: message);
        return true;
      }
    } catch (_) {}
    return sendSms(number, message);
  }

  static Future<bool> call(String number) async {
    try {
      final ok = await FlutterPhoneDirectCaller.callNumber(number);
      if (ok == true) return true;
    } catch (_) {}
    return launchUrl(Uri.parse('tel:$number'));
  }

  static Future<bool> dial(String number) => launchUrl(Uri.parse('tel:$number'));

  /// Open SMS app directly addressed to emergency number (e.g. 112) with prefilled message
  static Future<bool> sendSms(String number, String message) async {
    try {
      final uri = Uri.parse('sms:$number?body=${Uri.encodeComponent(message)}');
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  }
}
