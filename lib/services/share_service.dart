import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shares [text] through the device's own share menu, which offers whatever is
/// installed (Bluetooth, WhatsApp, Telegram, SMS, mail...). Linux and browsers
/// have no reliable share menu, so they get a small one of ours.
Future<void> shareText(
  BuildContext context, {
  required String subject,
  required String text,
}) async {
  if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ShareSheet(subject: subject, text: text),
    );
    return;
  }

  // iPads need to know where to attach the menu.
  final box = context.findRenderObject() as RenderBox?;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } on Exception catch (e) {
    debugPrint('Sharing failed: $e');
    messenger.showSnackBar(const SnackBar(content: Text('Paylaşım menüsü açılamadı')));
  }
}

class _ShareSheet extends StatelessWidget {
  final String subject;
  final String text;

  const _ShareSheet({required this.subject, required this.text});

  Future<void> _open(BuildContext context, String url, {bool copyFirst = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    var opened = false;
    try {
      if (copyFirst) await Clipboard.setData(ClipboardData(text: text));
      opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on Exception catch (e) {
      debugPrint('Opening $url failed: $e');
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(content: Text('Uygulama açılamadı')));
    } else if (copyFirst) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Liste kopyalandı. Sohbete yapıştırabilirsin.')),
      );
    }
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text('Liste kopyalandı')));
  }

  @override
  Widget build(BuildContext context) {
    // Not Uri(queryParameters:), which turns spaces into "+" in mails.
    final body = Uri.encodeComponent(text);
    final title = Uri.encodeComponent(subject);
    final onPhone =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Listeyi paylaş')),
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('WhatsApp'),
              onTap: () => _open(context, 'https://wa.me/?text=$body'),
            ),
            ListTile(
              leading: const Icon(Icons.send),
              title: const Text('Telegram'),
              // Telegram links can only prefill web addresses, not plain text.
              subtitle: const Text('Listeyi kopyalar, sonra Telegram’ı açar'),
              onTap: () => _open(context, 'https://web.telegram.org/', copyFirst: true),
            ),
            ListTile(
              leading: const Icon(Icons.mail),
              title: const Text('E-posta'),
              onTap: () => _open(context, 'mailto:?subject=$title&body=$body'),
            ),
            if (onPhone)
              ListTile(
                leading: const Icon(Icons.sms),
                title: const Text('SMS'),
                onTap: () => _open(context, 'sms:?body=$body'),
              ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Kopyala'),
              onTap: () => _copy(context),
            ),
          ],
        ),
      ),
    );
  }
}
