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
      title: 'Affectation Quotidienne',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  bool autoMode = false;
  List<String> groupes = ['Groupe A', 'Groupe B', 'Groupe C', 'Groupe D'];
  List<String> postes = ['Entree Principale', 'Parking', 'Rondes', 'PC Securite'];
  List<Map<String, dynamic>> agents = [];
  Map<String, Map<String, String>> affectations = {};
  DateTime dateJour = DateTime.now();

  final nomCtrl = TextEditingController();
  final gradeCtrl = TextEditingController();
  final matCtrl = TextEditingController();
  final posteCtrl = TextEditingController();
  final groupeCtrl = TextEditingController();
  DateTime? dateAffectation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('db');
    if (data != null) {
      final m = jsonDecode(data);
      setState(() {
        groupes = List<String>.from(m['groupes'] ?? groupes);
        postes = List<String>.from(m['postes'] ?? postes);
        agents = List<Map<String, dynamic>>.from((m['agents'] ?? []).map((e) => Map<String, dynamic>.from(e)));
        autoMode = m['auto'] ?? false;
        final aff = m['affectations'] ?? {};
        affectations = (aff as Map).map((k, v) => MapEntry(k.toString(), Map<String, String>.from(v)));
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('db', jsonEncode({
      'groupes': groupes,
      'postes': postes,
      'agents': agents,
      'auto': autoMode,
      'affectations': affectations,
    }));
  }

  String get dateKey => "${dateJour.year}-${dateJour.month.toString().padLeft(2, '0')}-${dateJour.day.toString().padLeft(2, '0')}";

  void genererAuto() {
    final aff = <String, String>{};
    for (int i = 0; i < agents.length; i++) {
      final idx = (i + dateJour.day) % (postes.isEmpty ? 1 : postes.length);
      aff[agents[i]['id'].toString()] = postes.isEmpty ? 'Repos' : postes[idx];
    }
    setState(() => affectations[dateKey] = aff);
    _save();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rotation generee')));
  }

  void ajouterAgent() {
    if (nomCtrl.text.trim().isEmpty || gradeCtrl.text.trim().isEmpty || matCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nom, Grade et Matricule obligatoires')));
      return;
    }
    setState(() {
      agents.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'nom': nomCtrl.text.trim(),
        'grade': gradeCtrl.text.trim(),
        'mat': matCtrl.text.trim(),
        'date': dateAffectation == null ? '' : "${dateAffectation!.year}-${dateAffectation!.month.toString().padLeft(2, '0')}-${dateAffectation!.day.toString().padLeft(2, '0')}",
        'groupe': groupes.isEmpty ? '' : groupes[0],
      });
      nomCtrl.clear(); gradeCtrl.clear(); matCtrl.clear(); dateAffectation = null;
    });
    _save();
  }

  void voirHistorique(Map<String, dynamic> agent) {
    final List<Map<String, String>> hist = [];
    affectations.forEach((date, map) {
      final p = map[agent['id'].toString()];
      if (p != null) hist.add({'date': date, 'poste': p});
    });
    hist.sort((a, b) => b['date']!.compareTo(a['date']!));
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Historique - ${agent['nom']}'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Grade: ${agent['grade']} | Mat: ${agent['mat']}"),
              Text("Date affectation: ${agent['date'] ?? '-'}"),
              const SizedBox(height: 10),
              if (hist.isEmpty) const Text('Aucun poste encore affecte.'),
              ...hist.take(30).map((h) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(h['date']!), Text(h['poste']!, style: const TextStyle(fontWeight: FontWeight.bold))]),
              )),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final affJour = affectations[dateKey] ?? {};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Affectation Quotidienne'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        actions: [
          Row(children: [
            const Text('MANUEL', style: TextStyle(fontSize: 11)),
            Switch(value: autoMode, activeColor: Colors.green, onChanged: (v) { setState(() => autoMode = v); _save(); }),
            const Text('AUTO  ', style: TextStyle(fontSize: 11)),
          ]),
        ],
      ),
      body: _index == 0 ? _buildAffectation(affJour) : _index == 1 ? _buildAgents() : _index == 2 ? _buildConfig() : _buildStats(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Affectation'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Agents'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Groupes & Postes'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
        ],
      ),
    );
  }

  Widget _buildAffectation(Map<String, String> affJour) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                const Text('Date : ', style: TextStyle(fontWeight: FontWeight.bold)),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(context: context, initialDate: dateJour, firstDate: DateTime(2020), lastDate: DateTime(2035));
                    if (d != null) setState(() => dateJour = d);
                  },
                  child: Text(dateKey),
                ),
                const Spacer(),
                ElevatedButton(onPressed: genererAuto, child: const Text('Generer Rotation')),
              ]),
              const SizedBox(height: 6),
              Text(autoMode ? 'Rotation AUTOMATIQUE active : A -> B -> C -> D chaque jour.' : 'Mode MANUEL : vous deplacez les agents vous-meme.', style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ]),
          ),
        ),
        ...groupes.map((g) {
          final list = agents.where((a) => a['groupe'] == g).toList();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                if (list.isEmpty) const Text('Aucun agent dans ce groupe', style: TextStyle(color: Colors.grey)),
                ...list.map((a) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: InkWell(onTap: () => voirHistorique(a), child: Text(a['nom'], style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)))),
                    Text("${a['grade']} - ${a['mat']}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: (affJour[a['id'].toString()] != null && (postes.contains(affJour[a['id'].toString()]) || affJour[a['id'].toString()] == 'Repos compensateur' || affJour[a['id'].toString()] == 'Absent')) ? affJour[a['id'].toString()] : null,
                      hint: const Text('-- Poste --'),
                      items: [...postes, 'Repos compensateur',
