import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Handles real clipboard copy and native OS share sheet actions.
class ClipboardShareService {
  Future<void> copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
      ),
    );
  }
}
