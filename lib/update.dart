import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const appBuild = 4;
const releases = 'https://github.com/dshubham07/Focusnest/releases/latest/download';

Future<void> checkForUpdate(BuildContext context) async {
  if (identical(0, 0.0)) return; // browser demo
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(Uri.parse('$releases/version.txt'));
    final response = await request.close();
    if (response.statusCode != 200) return;
    final latest = int.tryParse((await response.transform(utf8.decoder).join()).trim()) ?? 0;
    if (latest <= appBuild || !context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update available'),
        content: const Text('A new version of FocusNest is ready. Please update now: download it, then tap the file.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
          FilledButton(
            onPressed: () => launchUrl(Uri.parse('$releases/FocusNest.apk'),
                mode: LaunchMode.externalApplication),
            child: const Text('Update now'),
          ),
        ],
      ),
    );
  } catch (_) {
    // No internet: just open the app normally
  } finally {
    client.close();
  }
}
