import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

// ---- put the shop's real details here ----
const supportPhone = '9XXXXXXXXX'; // 10 digits, no +91
const supportWhatsApp = '9XXXXXXXXX'; // 10 digits, no +91
const supportEmail = ''; // leave empty to hide the email option
const supportHours = 'Every day, 6:00 AM - 9:00 PM';

Future<void> _open(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not open this. Please try another option.')));
  }
}

void showSupportSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Need help?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(supportHours, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 12),
          _tile(sheet, Icons.call, 'Call us', '+91 $supportPhone',
              Uri(scheme: 'tel', path: '+91$supportPhone')),
          _tile(
              sheet,
              Icons.chat,
              'WhatsApp',
              'Chat with us',
              Uri.parse(
                  'https://wa.me/91$supportWhatsApp?text=${Uri.encodeComponent('Hi, I need help with my order')}')),
          if (supportEmail.isNotEmpty)
            _tile(sheet, Icons.email_outlined, 'Email', supportEmail,
                Uri(scheme: 'mailto', path: supportEmail)),
        ]),
      ),
    ),
  );
}

Widget _tile(BuildContext c, IconData icon, String title, String sub, Uri uri) =>
    ListTile(
      leading: CircleAvatar(
        backgroundColor: brand.withOpacity(0.1),
        child: Icon(icon, color: brand),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(sub),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(c, uri),
    );