import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const winNotes = [
  'You did it! Your brain levelled up 🚀',
  'Nesty is proud of you. Drink some water.',
  'Promise kept. Great session!',
];

Future<void> saveSession(int seconds) async {
  final prefs = await SharedPreferences.getInstance();
  final list = prefs.getStringList('history') ?? [];
  list.add('${DateTime.now().toIso8601String()}|$seconds');
  await prefs.setStringList('history', list);
}

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My study records')),
      body: FutureBuilder<SharedPreferences>(
        future: SharedPreferences.getInstance(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!.getStringList('history') ?? [];
          var total = 0;
          for (final e in list) {
            total += int.parse(e.split('|')[1]);
          }
          return ListView(
            children: [
              ListTile(
                title: Text('Sessions: ${list.length}'),
                subtitle: Text('Total study time: ${total ~/ 60} min'),
              ),
              const Divider(),
              for (final e in list.reversed)
                ListTile(
                  title: Text('${int.parse(e.split('|')[1]) ~/ 60} min'),
                  subtitle: Text(e.substring(0, 16).replaceFirst('T', '  ')),
                ),
            ],
          );
        },
      ),
    );
  }
}