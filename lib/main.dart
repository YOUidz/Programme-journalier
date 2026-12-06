import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:intl/intl.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Affectation des postes',
      theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto', scaffoldBackgroundColor: const Color(0xFFF1F5F9)),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _H();
}

class _H extends State<Home> {
  int idx = 0;
  bool auto = true;
  DateTime jour = DateTime.now();

  List<Map<String, String>> groupes = [
    {'nom': 'Groupe A', 'shift': 'Jour', 'horaire': '08h30 - 20h30'},
    {'nom': 'Groupe B', 'shift': 'Jour', 'horaire': '08h30 - 20h30'},
    {'nom': 'Groupe C', 'shift': 'Journée couverte', 'horaire': '08h30 - 20h30'},
    {'nom': 'Groupe D', 'shift': 'Nuit', 'horaire': '20h30 - 08h30'},
  ];

  List<String> postes = ['Poste 1', 'Poste 2', 'Poste 3', 'Entrée Principale', 'Parking', 'Rondes', 'PC Sécurité'];
  List<Map<String, dynamic>> agents = [
    {'id': '1', 'nom': 'Karim Benali', 'grade': 'Chef', 'mat': 'M001', 'date': '15/01/2024', 'groupe': 'Groupe A', 'shift': 'Jour'},
    {'id': '2', 'nom': 'Youssef Mansouri', 'grade': 'Agent', 'mat': 'M002', 'date': '01/02/2024', 'groupe': 'Groupe A', 'shift': 'Jour'},
    {'id': '3', 'nom': 'Nadia El Amrani', 'grade': 'Agent', 'mat': 'M003', 'date': '10/03/2024', 'groupe': 'Groupe A', 'shift': 'Jour'},
    {'id': '4', 'nom': 'Samira Idrissi', 'grade': 'Brigadier', 'mat': 'M004', 'date': '12/01/2024', 'groupe': 'Groupe D', 'shift': 'Nuit'},
    {'id': '5', 'nom': 'Zineb Ouali', 'grade': 'Agent', 'mat': 'M005', 'date': '05/02/2024', 'groupe': 'Groupe D', 'shift': 'Nuit'},
    {'id': '6', 'nom': 'Mehdi Alaoui', 'grade': 'Chef', 'mat': 'M006', 'date': '20/01/2024', 'groupe': 'Groupe C', 'shift': 'Journée couverte'},
    {'id': '7', 'nom': 'Houda Fassi', 'grade': 'Agent', 'mat': 'M007', 'date': '18/03/2024', 'groupe': 'Groupe C', 'shift': 'Journée couverte'},
    {'id': '8', 'nom': 'Rachid Bennani', 'grade': 'Agent', 'mat': 'M008', 'date': '02/04/2024', 'groupe': 'Groupe C', 'shift': 'Journée couverte'},
    {'id': '9', 'nom': 'Agent A1', 'grade': 'Agent', 'mat': 'M009', 'date': '01/01/2024', 'groupe': 'Groupe B', 'shift': 'Jour'},
    {'id': '10', 'nom': 'Agent A2', 'grade': 'Agent', 'mat': 'M010', 'date': '01/01/2024', 'groupe': 'Groupe B', 'shift': 'Jour'},
    {'id': '11', 'nom': 'Agent A3', 'grade': 'Agent', 'mat': 'M011', 'date': '01/01/2024', 'groupe': 'Groupe B', 'shift': 'Jour'},
  ];

  Map<String, Map<String, String>> aff = {};
  final nC = TextEditingController();
  final gC = TextEditingController();
  final mC = TextEditingController();
  final pC = TextEditingController();
  DateTime? dAff;

  String get key => DateFormat('yyyy-MM-dd').format(jour);
  String get dateFr => DateFormat('EEEE d MMMM yyyy', 'fr_FR').format(jour);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final d = p.getString('db2');
    if (d != null) {
      final m = jsonDecode(d);
      setState(() {
        postes = List<String>.from(m['postes']);
        agents = List<Map<String, dynamic>>.from((m['agents'] as List).map((e) => Map<String, dynamic>.from(e)));
        aff = (m['affectations'] as Map).map((k, v) => MapEntry(k.toString(), Map<String, String>.from(v)));
        auto = m['auto'] ?? true;
      });
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    p.setString('db2', jsonEncode({'postes': postes, 'agents': agents, 'affectations': aff, 'auto': auto}));
  }

  void _rotationAuto() {
    final m = <String, String>{};
    for (int i = 0; i < agents.length; i++) {
      m[agents[i]['id']] = postes[(i + jour.day) % postes.length];
    }
    setState(() {
      aff[key] = m;
    });
    _save();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rotation auto générée')));
  }

  void _effacerGroupe(String groupe) {
    setState(() {
      aff[key] ??= {};
      for (var a in agents.where((x) => x['groupe'] == groupe)) {
        aff[key]!.remove(a['id']);
      }
    });
    _save();
  }

  void _supprimerExemples() {
    setState(() {
      agents.removeWhere((a) => (a['nom'] as String).startsWith('Agent A'));
    });
    _save();
  }

  void _addAgent() {
    if (nC.text.trim().isEmpty) return;
    setState(() {
      agents.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'nom': nC.text.trim(),
        'grade': gC.text.trim().isEmpty ? 'Agent' : gC.text.trim(),
        'mat': mC.text.trim(),
        'date': dAff == null ? '' : DateFormat('dd/MM/yyyy').format(dAff!),
        'groupe': groupes[0]['nom']!,
        'shift': 'Jour',
      });
      nC.clear();
      gC.clear();
      mC.clear();
      dAff = null;
    });
    _save();
  }

  Color _colorShift(String s) {
    if (s == 'Jour') return const Color(0xFFFEF3C7);
    if (s == 'Nuit') return const Color(0xFFE0E7FF);
    if (s == 'Journée couverte') return const Color(0xFFDCFCE7);
    return const Color(0xFFF1F5F9);
  }

  Color _borderShift(String s) {
    if (s == 'Jour') return Colors.orange;
    if (s == 'Nuit') return Colors.indigo;
    if (s == 'Journée couverte') return Colors.green;
    return Colors.grey;
  }

  String _iconShift(String s) {
    if (s == 'Jour') return '☀️';
    if (s == 'Nuit') return '🌙';
    if (s == 'Journée couverte') return '🛡️';
    return '•';
  }

  void _historique(Map<String, dynamic> a) {
    final List<Map<String, String>> hist = [];
    aff.forEach((date, map) {
      final p = map[a['id']];
      if (p != null) hist.add({'date': date, 'poste': p});
    });
    hist.sort((x, y) => y['date']!.compareTo(x['date']!));
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(a['nom']),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Grade: ${a['grade']} | Mat: ${a['mat']}"),
            Text("Date affectation: ${a['date']} | Groupe: ${a['groupe']}"),
            const SizedBox(height: 10),
            if (hist.isEmpty) const Text('Aucun poste encore.'),
            ...hist.take(20).map((h) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(h['date']!), Text(h['poste']!, style: const TextStyle(fontWeight: FontWeight.bold))])),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Affectation des postes', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20)),
        actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert, color: Colors.black))],
      ),
      body: idx == 0 ? _pageJour() : idx == 1 ? _pageEquipes() : idx == 2 ? _pagePostes() : _pageStats(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: idx,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF2563EB),
        onTap: (i) {
          setState(() {
            idx = i;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.calendar_today), label: 'Jour'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Équipes'),
          BottomNavigationBarItem(icon: Icon(Icons.desktop_windows), label: 'Postes'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
        ],
      ),
    );
  }

  Widget _pageJour() {
    final aj = aff[key] ?? {};
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            const Text('Affectation des postes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(border: Border.all(color: Colors.green), borderRadius: BorderRadius.circular(20)),
              child: const Text('Synchronisé', style: TextStyle(color: Colors.green, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () {
                      setState(() {
                        jour = jour.subtract(const Duration(days: 1));
                      });
                    },
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(child: Center(child: Text(DateFormat('EEEE d MMMM yyyy', 'fr_FR').format(jour), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        jour = jour.add(const Duration(days: 1));
                      });
                    },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [Expanded(child: Text(DateFormat('dd/MM/yyyy').format(jour))), const Icon(Icons.keyboard_arrow_down, size: 18)]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        jour = DateTime.now();
                      });
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade100, foregroundColor: Colors.grey),
                    child: const Text("Aujourd'hui"),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Agents et postes d'exemple : remplacez-les par les vôtres dans les onglets Équipes et Postes.", style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _supprimerExemples, child: const Text("Supprimer les agents d'exemple", style: TextStyle(color: Colors.black))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...groupes.map((g) {
          final shift = g['shift']!;
          final list = agents.where((a) => a['groupe'] == g['nom']).toList();
          final nbAffect = list.where((a) => aj[a['id']] != null && aj[a['id']]!.isNotEmpty).length;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border(left: BorderSide(color: _borderShift(shift), width: 5))),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(g['nom']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                            Text(g['horaire']!, style: const TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: _colorShift(shift), borderRadius: BorderRadius.circular(12)),
                        child: Text(shift, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text("$nbAffect / ${list.length} affectés", style: const TextStyle(color: Colors.grey)),
                      const Spacer(),
                      OutlinedButton(onPressed: _rotationAuto, child: const Text('Rotation auto', style: TextStyle(color: Colors.black, fontSize: 12))),
                      const SizedBox(width: 6),
                      OutlinedButton(onPressed: () => _effacerGroupe(g['nom']!), child: const Text('Effacer', style: TextStyle(color: Colors.black, fontSize: 12))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...list.map((a) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => _historique(a),
                          child: Text(a['nom'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, decoration: TextDecoration.underline, decorationStyle: TextDecorationStyle.dotted)),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(10)),
                          child: DropdownButton<String>(
                            isExpanded: true,
                            underline: const SizedBox(),
                            value: aj[a['id']] != null && postes.contains(aj[a['id']]) ? aj[a['id']] : null,
                            hint: const Text('-- Choisir un poste --'),
                            items: [...postes, 'Repos compensateur', 'Absent'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                            onChanged: (v) {
                              setState(() {
                                aff[key] ??= {};
                                aff[key]![a['id']] = v!;
                              });
                              _save();
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    );
                  }),
                ],
              ),
            ),
          );
        }),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [const Text('●  Agents disponibles du jour', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), const Spacer(), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)), child: Text("${agents.where((a) => (aff[key] ?? {})[a['id']] == null).length} sans poste", style: const TextStyle(fontSize: 12)))]),
              const SizedBox(height: 8),
              const Text('Cliquez sur un agent pour voir son historique ou affectez-le via les menus déroulants des postes.', style: TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 10),
              ...agents.where((a) => (aff[key] ?? {})[a['id']] == null).take(5).map((a) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(a['nom'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("${_iconShift(a['shift'] ?? 'Jour')} ${a['shift']}"),
                  trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)), child: const Text('Non affecté', style: TextStyle(fontSize: 12))),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pageEquipes() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                const Text('Ajouter un Agent', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                TextField(controller: nC, decoration: const InputDecoration(labelText: 'Nom et Prénom *')),
                TextField(controller: gC, decoration: const InputDecoration(labelText: 'Grade *')),
                TextField(controller: mC, decoration: const InputDecoration(labelText: 'Matricule *')),
                Row(children: [
                  Text(dAff == null ? "Date d'affectation" : "Date: ${DateFormat('dd/MM/yyyy').format(dAff!)}"),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2035));
                      if (d != null) {
                        setState(() {
                          dAff = d;
                        });
                      }
                    },
                    child: const Text('Choisir'),
                  ),
                  const Spacer(),
                  ElevatedButton(onPressed: _addAgent, child: const Text('+ Ajouter')),
                ]),
              ],
            ),
          ),
        ),
        ...agents.map((a) {
          return Card(
            child: ListTile(
              title: InkWell(onTap: () => _historique(a), child: Text(a['nom'], style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))),
              subtitle: Text("${a['grade']} - ${a['mat']} - ${a['date']} - ${a['groupe']}"),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  setState(() {
                    agents.remove(a);
                  });
                  _save();
                },
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _pagePostes() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('Postes de Travail - C\'est vous qui les nommez', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: TextField(controller: pC, decoration: const InputDecoration(hintText: 'Nom du poste ex: Entrée Principale', border: OutlineInputBorder()))), const SizedBox(width: 8), ElevatedButton(onPressed: () { if (pC.text.trim().isNotEmpty) { setState(() { postes.add(pC.text.trim()); }); pC.clear(); _save(); } }, child: const Text('+ Ajouter'))]),
        const SizedBox(height: 12),
        ...postes.map((p) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.work, color: Colors.blue),
              title: Text(p),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  setState(() {
                    postes.remove(p);
                  });
                  _save();
                },
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _pageStats() {
    int total = 0;
    final Map<String, int> pa = {};
    final Map<String, int> pp = {};
    aff.forEach((d, m) {
      m.forEach((aid, poste) {
        pa[aid] = (pa[aid] ?? 0) + 1;
        pp[poste] = (pp[poste] ?? 0) + 1;
        total++;
      });
    });
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(child: ListTile(title: Text('$total affectations totales'), subtitle: Text('${aff.length} jours enregistrés'))),
        const Text('Par Agent', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ...agents.map((a) => ListTile(title: Text("${a['nom']} (${a['grade']})"), trailing: Text("${pa[a['id']] ?? 0} jours"))),
        const Divider(),
        const Text('Par Poste', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ...pp.entries.map((e) => ListTile(title: Text(e.key), trailing: Text("${e.value} fois - ${total == 0 ? 0 : ((e.value / total) * 100).round()}%"))),
      ],
    );
  }
}
