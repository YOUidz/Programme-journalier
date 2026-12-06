import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const Home(),
      theme: ThemeData(useMaterial3: true),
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
  bool auto = false;
  List<String> groupes = ['Groupe A', 'Groupe B', 'Groupe C', 'Groupe D'];
  List<String> postes = ['Entree Principale', 'Parking', 'Rondes', 'PC Securite'];
  List<Map<String, dynamic>> agents = [];
  Map<String, Map<String, String>> aff = {};
  DateTime jour = DateTime.now();

  final nC = TextEditingController();
  final gC = TextEditingController();
  final mC = TextEditingController();
  final pC = TextEditingController();
  final grC = TextEditingController();
  DateTime? dAff;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final d = p.getString('db');
    if (d != null) {
      final m = jsonDecode(d);
      setState(() {
        groupes = List<String>.from(m['groupes']);
        postes = List<String>.from(m['postes']);
        agents = List<Map<String, dynamic>>.from(
            (m['agents'] as List).map((e) => Map<String, dynamic>.from(e)));
        auto = m['auto'] ?? false;
        aff = (m['affectations'] as Map).map((k, v) =>
            MapEntry(k.toString(), Map<String, String>.from(v)));
      });
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    p.setString(
        'db',
        jsonEncode({
          'groupes': groupes,
          'postes': postes,
          'agents': agents,
          'auto': auto,
          'affectations': aff,
        }));
  }

  String get key =>
      "${jour.year}-${jour.month.toString().padLeft(2, '0')}-${jour.day.toString().padLeft(2, '0')}";

  void _gen() {
    final m = <String, String>{};
    for (int i = 0; i < agents.length; i++) {
      m[agents[i]['id']] =
          postes.isEmpty ? 'Repos' : postes[(i + jour.day) % postes.length];
    }
    setState(() {
      aff[key] = m;
    });
    _save();
  }

  void _addAgent() {
    if (nC.text.trim().isEmpty ||
        gC.text.trim().isEmpty ||
        mC.text.trim().isEmpty) {
      return;
    }
    setState(() {
      agents.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'nom': nC.text.trim(),
        'grade': gC.text.trim(),
        'mat': mC.text.trim(),
        'date': dAff == null
            ? ''
            : "${dAff!.day}/${dAff!.month}/${dAff!.year}",
        'groupe': groupes.isNotEmpty ? groupes[0] : '',
      });
      nC.clear();
      gC.clear();
      mC.clear();
      dAff = null;
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final aj = aff[key] ?? {};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Affectation Quotidienne'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        actions: [
          const Text('MANUEL', style: TextStyle(fontSize: 11)),
          Switch(
            value: auto,
            activeColor: Colors.green,
            onChanged: (v) {
              setState(() {
                auto = v;
              });
              _save();
            },
          ),
          const Text('AUTO  ', style: TextStyle(fontSize: 11)),
        ],
      ),
      body: idx == 0
          ? _pageAffect(aj)
          : idx == 1
              ? _pageAgents()
              : idx == 2
                  ? _pageConfig()
                  : _pageStats(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: idx,
        onTap: (i) {
          setState(() {
            idx = i;
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Affectation'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Agents'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Config'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
        ],
      ),
    );
  }

  Widget _pageAffect(Map<String, String> aj) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            title: Text('Date : $key'),
            trailing: ElevatedButton(
              onPressed: _gen,
              child: const Text('Generer'),
            ),
          ),
        ),
        Text(
          auto ? 'Mode AUTO actif' : 'Mode MANUEL',
          style: const TextStyle(color: Colors.grey),
        ),
        ...groupes.map((g) {
          final l = agents.where((a) => a['groupe'] == g).toList();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  if (l.isEmpty)
                    const Text('Aucun agent',
                        style: TextStyle(color: Colors.grey)),
                  ...l.map((a) {
                    final all = [
                      ...postes,
                      'Repos compensateur',
                      'Absent'
                    ];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              a['nom'],
                              style: const TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          DropdownButton<String>(
                            value: aj[a['id']] != null &&
                                    all.contains(aj[a['id']])
                                ? aj[a['id']]
                                : null,
                            hint: const Text('-- Poste --'),
                            items: all
                                .map((p) => DropdownMenuItem(
                                    value: p, child: Text(p)))
                                .toList(),
                            onChanged: (v) {
                              setState(() {
                                aff[key] ??= {};
                                aff[key]![a['id']] = v!;
                              });
                              _save();
                            },
                          ),
                          DropdownButton<String>(
                            value: a['groupe'],
                            items: groupes
                                .map((x) => DropdownMenuItem(
                                    value: x, child: Text(x)))
                                .toList(),
                            onChanged: (v) {
                              setState(() {
                                a['groupe'] = v!;
                              });
                              _save();
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        }),
        ElevatedButton(
          onPressed: () {
            _save();
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Jour sauvegarde')));
          },
          child: const Text('Sauvegarder Jour'),
        ),
      ],
    );
  }

  Widget _pageAgents() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                const Text('Ajouter Agent',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                TextField(
                    controller: nC,
                    decoration:
                        const InputDecoration(labelText: 'Nom et Prenom *')),
                TextField(
                    controller: gC,
                    decoration:
                        const InputDecoration(labelText: 'Grade *')),
                TextField(
                    controller: mC,
                    decoration:
                        const InputDecoration(labelText: 'Matricule *')),
                Row(
                  children: [
                    Text(dAff == null
                        ? "Date affectation"
                        : "Date: ${dAff!.day}/${dAff!.month}/${dAff!.year}"),
                    TextButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2035));
                        if (d != null) {
                          setState(() {
                            dAff = d;
                          });
                        }
                      },
                      child: const Text('Choisir'),
                    ),
                    const Spacer(),
                    ElevatedButton(
                        onPressed: _addAgent,
                        child: const Text('+ Ajouter')),
                  ],
                ),
              ],
            ),
          ),
        ),
        ...agents.map((a) {
          return Card(
            child: ListTile(
              title: Text(a['nom'],
                  style: const TextStyle(
                      color: Colors.blue, fontWeight: FontWeight.bold)),
              subtitle: Text(
                  "${a['grade']} - ${a['mat']} - ${a['date']} - ${a['groupe']}"),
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

  Widget _pageConfig() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('Groupes',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Row(
          children: [
            Expanded(
              child: TextField(
                  controller: grC,
                  decoration:
                      const InputDecoration(hintText: 'Nom groupe')),
            ),
            ElevatedButton(
              onPressed: () {
                if (grC.text.trim().isNotEmpty) {
                  setState(() {
                    groupes.add(grC.text.trim());
                  });
                  grC.clear();
                  _save();
                }
              },
              child: const Text('+'),
            ),
          ],
        ),
        ...groupes.map((g) {
          return ListTile(
            title: Text(g),
            trailing: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () {
                setState(() {
                  groupes.remove(g);
                });
                _save();
              },
            ),
          );
        }),
        const Divider(),
        const Text('Postes - Vous les nommez',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Row(
          children: [
            Expanded(
              child: TextField(
                  controller: pC,
                  decoration:
                      const InputDecoration(hintText: 'Nom poste')),
            ),
            ElevatedButton(
              onPressed: () {
                if (pC.text.trim().isNotEmpty) {
                  setState(() {
                    postes.add(pC.text.trim());
                  });
                  pC.clear();
                  _save();
                }
              },
              child: const Text('+'),
            ),
          ],
        ),
        ...postes.map((p) {
          return ListTile(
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
        Card(
          child: ListTile(
            title: Text('$total affectations'),
            subtitle: Text('${aff.length} jours'),
          ),
        ),
        const Text('Par Agent',
            style: TextStyle(fontWeight: FontWeight.bold)),
        ...agents.map((a) {
          return ListTile(
            title: Text("${a['nom']} (${a['grade']})"),
            trailing: Text("${pa[a['id']] ?? 0} jours"),
          );
        }),
        const Divider(),
        const Text('Par Poste',
            style: TextStyle(fontWeight: FontWeight.bold)),
        ...pp.entries.map((e) {
          return ListTile(
            title: Text(e.key),
            trailing: Text("${e.value} fois"),
          );
        }),
      ],
    );
  }
}
