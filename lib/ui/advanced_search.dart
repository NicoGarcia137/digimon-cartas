import 'package:material_ui/material_ui.dart';

/// Asks for any card fields and returns them keyed as the catalog expects.
class AdvancedSearch extends StatefulWidget {
  const AdvancedSearch({super.key});

  @override
  State<AdvancedSearch> createState() => _AdvancedSearchState();
}

class _AdvancedSearchState extends State<AdvancedSearch> {
  static const _colors = [
    'Red',
    'Blue',
    'Yellow',
    'Green',
    'Black',
    'Purple',
    'White',
  ];
  static const _choices = {
    'color': ('Color', _colors),
    'type': ('Card type', ['Digimon', 'Tamer', 'Option', 'Digi-Egg']),
    'attribute': ('Attribute', ['Vaccine', 'Virus', 'Data', 'Free']),
    'evocolor': ('Digivolution color', _colors),
  };
  static const _texts = {
    'n': 'Name',
    'digitype': 'Trait or archetype',
    'desc': 'Text in the card effect',
    'stage': 'Stage (Rookie, Champion...)',
    'level': 'Level',
    'playcost': 'Play cost',
    'evocost': 'Digivolution cost',
    'dp': 'DP',
  };
  static const _numbers = {'level', 'playcost', 'evocost', 'dp'};

  final _fields = <String, String>{};

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Advanced')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final MapEntry(:key, value: label) in _texts.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextFormField(
              keyboardType: _numbers.contains(key)
                  ? TextInputType.number
                  : TextInputType.text,
              decoration: InputDecoration(labelText: label),
              onChanged: (value) => _fields[key] = value,
            ),
          ),
        for (final MapEntry(:key, value: (label, options)) in _choices.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DropdownButtonFormField<String>(
              decoration: InputDecoration(labelText: label),
              items: [
                const DropdownMenuItem(value: '', child: Text('Any')),
                for (final option in options)
                  DropdownMenuItem(value: option, child: Text(option)),
              ],
              onChanged: (value) => _fields[key] = value ?? '',
            ),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _fields),
          child: const Text('Show cards'),
        ),
      ],
    ),
  );
}
