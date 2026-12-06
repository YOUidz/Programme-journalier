import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// Mets ici ton URL Apps Script, ou laisse vide pour mode LOCAL
const String SHEET_URL = "";

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Affectation Agents',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: const HomePage(),
    );
  }
}

class Agent {
  String id; String nom; String grade; String mat; String dateAffect; String groupeId;
  Agent({required this.id, required this.nom, required this.grade, required this.mat, required this.dateAffect, required this.groupeId});
  Map<String,dynamic> toJson() => {'id':id,'nom':nom,'grade':grade,'mat':mat,'date':dateAffect,'groupe':groupeId};
  factory Agent.fromJson(Map<String,dynamic> j) => Agent(id: j['id'].toString(), nom: j['nom'].toString(), grade: j['grade'].toString(), mat: j['mat'].toString(), dateAffect: j['date'].toString(), groupeId: j['groupe'].toString());
}

class Groupe {
  String id; String nom; String shift;
  Groupe({required this.id, required this.nom, required this.shift});
}

class AppData {
  List<Agent> agents = [];
  List<Groupe> groupes = [
    Groupe(id:'g1', nom:'Groupe A', shift:'Jour 08h30 - 20h30'),
    Groupe(id:'g2', nom:'Groupe B', shift:'Nuit 20h30 - 08h30'),
    Groupe(id:'g3', nom:'Groupe C', shift:'Journée couverte'),
    Groupe(id:'g4', nom:'Groupe D', shift:'Repos compensateur'),
  ];
  List<String> postes = ['Entrée Principale','Parking','Rondes','PC Sécurité'];
  Map<String, Map<String,String>> affectations = {};
  bool modeAuto = false;
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }

class _HomePageState extends State<HomePage> {
  final AppData db = AppData();
  int index = 0;
  DateTime dateJour = DateTime.now();
  bool loading = true;

  @override void initState(){ super.initState(); charger(); }

  Future<void> charger() async {
    if (SHEET_URL.contains("script.google.com")) {
      try {
        final res = await http.get(Uri.parse(SHEET_URL));
        final data = jsonDecode(res.body);
        db.agents = (data['agents'] as List).map((e)=>Agent.fromJson(Map<String,dynamic>.from(e))).toList();
        db.groupes = (data['groupes'] as List).map((e)=>Groupe(id:e['id'].toString(), nom:e['nom'].toString(), shift:e['shift'].toString())).toList();
        db.postes = List<String>.from(data['postes']);
        db.affectations = {};
        for (var a in data['affectations']) {
          String d = a['date'].toString().split('T')[0];
          db.affectations.putIfAbsent(d, ()=>{})[a['agentId'].toString()] = a['poste'].toString();
        }
        setState(()=>loading=false); return;
      } catch(e){ debugPrint("Sheets error $e"); }
    }
    final prefs = await SharedPreferences.getInstance();
    String? s = prefs.getString('db');
    if (s != null) {
      final j = jsonDecode(s);
      db.agents = (j['agents'] as List).map((e)=>Agent.fromJson(Map<String,dynamic>.from(e))).toList();
      db.postes = List<String>.from(j['postes']);
      db.modeAuto = j['modeAuto'] ?? false;
      db.affectations = (j['affectations'] as Map).map((k,v)=>MapEntry(k.toString(), Map<String,String>.from(v)));
    }
    setState(()=>loading=false);
  }

  Future<void> sauvegarder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('db', jsonEncode({
      'agents': db.agents.map((e)=>e.toJson()).toList(),
      'postes': db.postes,
      'modeAuto': db.modeAuto,
      'affectations': db.affectations,
    }));
    if (SHEET_URL.contains("script.google.com")) {
      try {
        await http.post(Uri.parse(SHEET_URL), body: jsonEncode({
          'sheet':'Agents','action':'clear',
          'rows': db.agents.map((a)=>[a.id,a.nom,a.grade,a.mat,a.dateAffect,a.groupeId]).toList()
        }));
      } catch(e){ debugPrint("Save cloud $e"); }
    }
    setState((){});
  }

  String get dateStr => DateFormat('yyyy-MM-dd').format(dateJour);

  void genererRotationAuto(){
    int decalage = dateJour.day % (db.groupes.isEmpty?1:db.groupes.length);
    Map<String,String> aff = {};
    for (int i=0;i<db.agents.length;i++){
      var a = db.agents[i];
      var g = db.groupes.firstWhere((g)=>g.id==a.groupeId, orElse:()=>db.groupes.first);
      if (g.nom.toLowerCase().contains('repos')) { aff[a.id]='Repos compensateur'; continue; }
      if (db.postes.isEmpty) { aff[a.id]='-'; continue; }
      aff[a.id] = db.postes[(i+decalage)%db.postes.length];
    }
    db.affectations[dateStr]=aff;
    sauvegarder();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rotation générée pour $dateStr')));
  }

  @override Widget build(BuildContext context){
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = [
      AffectationPage(db:db, dateJour:dateJour, onDate:(d)=>setState(()=>dateJour=d), onSave:sauvegarder, onAuto:genererRotationAuto),
      AgentsPage(db:db, onSave:sauvegarder),
      GroupesPostesPage(db:db, onSave:sauvegarder),
      StatsPage(db:db),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Affectation - ${DateFormat('dd/MM/yyyy').format(dateJour)}'), actions: [
        Row(children:[
          const Text('MANUEL', style:TextStyle(fontSize:11)),
          Switch(value: db.modeAuto, onChanged:(v){db.modeAuto=v; sauvegarder();}),
          const Text('AUTO', style:TextStyle(fontSize:11)),
          const SizedBox(width:8),
        ])
      ]),
      body: pages[index],
      bottomNavigationBar: NavigationBar(selectedIndex: index, onDestinationSelected:(i)=>setState(()=>index=i), destinations: const [
        NavigationDestination(icon: Icon(Icons.calendar_today), label:'Affectation'),
        NavigationDestination(icon: Icon(Icons.people), label:'Agents'),
        NavigationDestination(icon: Icon(Icons.groups), label:'Groupes/Postes'),
        NavigationDestination(icon: Icon(Icons.bar_chart), label:'Stats'),
      ]),
    );
  }
}

class AffectationPage extends StatelessWidget {
  final AppData db; final DateTime dateJour; final Function(DateTime) onDate; final VoidCallback onSave; final VoidCallback onAuto;
  const AffectationPage({super.key, required this.db, required this.dateJour, required this.onDate, required this.onSave, required this.onAuto});
  @override Widget build(BuildContext context){
    String dateStr = DateFormat('yyyy-MM-dd').format(dateJour);
    var aff = db.affectations[dateStr] ?? {};
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children:[
          Row(children:[
            Expanded(child: Text('Date : ${DateFormat('dd/MM/yyyy').format(dateJour)}', style: const TextStyle(fontWeight: FontWeight.bold))),
            IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async {
              var d = await showDatePicker(context: context, initialDate: dateJour, firstDate: DateTime(2024), lastDate: DateTime(2030));
              if (d!=null) onDate(d);
            })
          ]),
          Text(db.modeAuto ? 'Rotation AUTOMATIQUE active : A -> B -> C -> D' : 'Mode MANUEL : vous deplacez vous-meme', style: TextStyle(color: Colors.grey[700])),
          const SizedBox(height:8),
          Row(children:[
            Expanded(child: ElevatedButton.icon(onPressed: onAuto, icon: const Icon(Icons.auto_awesome), label: const Text('Générer Rotation'))),
            const SizedBox(width:8),
            Expanded(child: ElevatedButton.icon(onPressed: (){ onSave(); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Jour sauvegardé'))); }, icon: const Icon(Icons.save), label: const Text('Sauvegarder'))),
          ]),
        ]))),
        ...db.groupes.map((g){
          var agents = db.agents.where((a)=>a.groupeId==g.id).toList();
          return Card(child: ExpansionTile(
            initiallyExpanded: true,
            title: Text('${g.nom} - ${g.shift}'),
            subtitle: Text('${agents.length} agents'),
            children: agents.map((a){
              String poste = aff[a.id] ?? '';
              return ListTile(
                title: GestureDetector(onTap: ()=>showHistorique(context,a), child: Text(a.nom, style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.bold))),
                subtitle: Text('${a.grade} - ${a.mat}'),
                trailing: SizedBox(width: 180, child: DropdownButton<String>(
                  isExpanded: true, value: poste.isEmpty?null:poste,
                  hint: const Text('-- Poste --'),
                  items: [...db.postes, 'Repos compensateur','Absent'].map((p)=>DropdownMenuItem(value:p, child: Text(p))).toList(),
                  onChanged:(v){ aff[a.id]=v!; db.affectations[dateStr]=aff; onSave(); },
                )),
              );
            }).toList(),
          ));
        }),
      ],
    );
  }
  void showHistorique(BuildContext context, Agent a){
    List<MapEntry<String,String>> hist = [];
    db.affectations.forEach((date, map){ if(map.containsKey(a.id)) hist.add(MapEntry(date, map[a.id]!)); });
    hist.sort((a,b)=>b.key.compareTo(a.key));
    showDialog(context: context, builder: (_)=>AlertDialog(
      title: Text('Historique - ${a.nom}'),
      content: SizedBox(width: double.maxFinite, height: 350, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        Text('Grade: ${a.grade}\nMatricule: ${a.mat}\nDate affectation: ${a.dateAffect}'),
        const Divider(),
        Expanded(child: hist.isEmpty? const Text('Aucun poste encore') : ListView(children: hist.take(30).map((h)=>ListTile(title: Text(h.value), subtitle: Text(h.key))).toList())),
      ])),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Fermer'))],
    ));
  }
}

class AgentsPage extends StatefulWidget { final AppData db; final VoidCallback onSave; const AgentsPage({super.key, required this.db, required this.onSave}); @override State<AgentsPage> createState()=>_AgentsPageState(); }
class _AgentsPageState extends State<AgentsPage> {
  final nomC = TextEditingController(); final gradeC = TextEditingController(); final matC = TextEditingController(); final dateC = TextEditingController();
  @override Widget build(BuildContext context){
    return ListView(padding: const EdgeInsets.all(12), children:[
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children:[
        const Text('Ajouter un Agent', style: TextStyle(fontWeight: FontWeight.bold, fontSize:16)),
        TextField(controller: nomC, decoration: const InputDecoration(labelText: 'Nom et Prénom *')),
        TextField(controller: gradeC, decoration: const InputDecoration(labelText: 'Grade *')),
        TextField(controller: matC, decoration: const InputDecoration(labelText: 'Matricule *')),
        TextField(controller: dateC, decoration: const InputDecoration(labelText: 'Date d affectation (AAAA-MM-JJ)')),
        const SizedBox(height:10),
        ElevatedButton(onPressed: (){
          if (nomC.text.isEmpty||gradeC.text.isEmpty||matC.text.isEmpty) return;
          widget.db.agents.add(Agent(id: DateTime.now().millisecondsSinceEpoch.toString(), nom: nomC.text, grade: gradeC.text, mat: matC.text, dateAffect: dateC.text, groupeId: widget.db.groupes.first.id));
          nomC.clear(); gradeC.clear(); matC.clear(); dateC.clear(); widget.onSave();
        }, child: const Text('+ Ajouter Agent')),
      ]))),
      const Text('Cliquez sur un nom pour voir l historique', style: TextStyle(color: Colors.grey)),
      ...widget.db.agents.map((a)=>Card(child: ListTile(
        title: GestureDetector(onTap: ()=>_showHist(a), child: Text(a.nom, style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.bold))),
        subtitle: Text('${a.grade} | Mat: ${a.mat} | Affecté: ${a.dateAffect}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children:[
          DropdownButton<String>(value: a.groupeId, items: widget.db.groupes.map((g)=>DropdownMenuItem(value:g.id, child: Text(g.nom))).toList(), onChanged:(v){a.groupeId=v!; widget.onSave();}),
          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: (){ widget.db.agents.remove(a); widget.onSave(); }),
        ]),
      ))),
    ]);
  }
  void _showHist(Agent a){
    List<MapEntry<String,String>> hist=[]; widget.db.affectations.forEach((d,m){ if(m.containsKey(a.id)) hist.add(MapEntry(d,m[a.id]!)); }); hist.sort((x,y)=>y.key.compareTo(x.key));
    showDialog(context: context, builder: (_)=>AlertDialog(title: Text(a.nom), content: SizedBox(height:300, child: ListView(children: hist.map((h)=>ListTile(title: Text(h.value), subtitle: Text(h.key))).toList())), actions:[TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Fermer'))]));
  }
}

class GroupesPostesPage extends StatefulWidget { final AppData db; final VoidCallback onSave; const GroupesPostesPage({super.key, required this.db, required this.onSave}); @override State<GroupesPostesPage> createState()=>_GroupesPostesPageState(); }
class _GroupesPostesPageState extends State<GroupesPostesPage> {
  final groupeC = TextEditingController(); final posteC = TextEditingController();
  @override Widget build(BuildContext context){
    return ListView(padding: const EdgeInsets.all(12), children:[
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        const Text('Groupes', style: TextStyle(fontWeight: FontWeight.bold)),
        Row(children:[ Expanded(child: TextField(controller: groupeC, decoration: const InputDecoration(hintText: 'Nom groupe ex: Groupe E'))), IconButton(onPressed: (){ if(groupeC.text.isNotEmpty){ widget.db.groupes.add(Groupe(id: DateTime.now().millisecondsSinceEpoch.toString(), nom: groupeC.text, shift:'A definir')); groupeC.clear(); widget.onSave(); } }, icon: const Icon(Icons.add_circle, color: Colors.indigo)) ]),
        ...widget.db.groupes.map((g)=>ListTile(title: Text(g.nom), subtitle: Text(g.shift), trailing: Row(mainAxisSize: MainAxisSize.min, children:[
          IconButton(icon: const Icon(Icons.edit), onPressed: () async { var n = await _ask('Renommer groupe', g.nom); if(n!=null){g.nom=n; widget.onSave();} }),
          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: (){ widget.db.groupes.remove(g); widget.onSave(); }),
        ]))),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        const Text('Postes de Travail - C est vous qui les nommez', style: TextStyle(fontWeight: FontWeight.bold)),
        Row(children:[ Expanded(child: TextField(controller: posteC, decoration: const InputDecoration(hintText: 'Nom poste ex: Villa 12'))), IconButton(onPressed: (){ if(posteC.text.isNotEmpty){ widget.db.postes.add(posteC.text); posteC.clear(); widget.onSave(); } }, icon: const Icon(Icons.add_circle, color: Colors.indigo)) ]),
        ...widget.db.postes.asMap().entries.map((e)=>ListTile(title: Text(e.value), trailing: Row(mainAxisSize: MainAxisSize.min, children:[
          IconButton(icon: const Icon(Icons.edit), onPressed: () async { var n = await _ask('Renommer poste', e.value); if(n!=null){ widget.db.postes[e.key]=n; widget.onSave(); } }),
          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: (){ widget.db.postes.removeAt(e.key); widget.onSave(); }),
        ]))),
      ]))),
    ]);
  }
  Future<String?> _ask(String title, String init){
    var c = TextEditingController(text: init);
    return showDialog<String>(context: context, builder: (_)=>AlertDialog(title: Text(title), content: TextField(controller:c), actions:[TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Annuler')), TextButton(onPressed: ()=>Navigator.pop(context, c.text), child: const Text('OK'))]));
  }
}

class StatsPage extends StatefulWidget { final AppData db; const StatsPage({super.key, required this.db}); @override State<StatsPage> createState()=>_StatsPageState(); }
class _StatsPageState extends State<StatsPage> {
  DateTime debut = DateTime.now().subtract(const Duration(days:30)); DateTime fin = DateTime.now();
  @override Widget build(BuildContext context){
    String d1 = DateFormat('yyyy-MM-dd').format(debut); String d2 = DateFormat('yyyy-MM-dd').format(fin);
    Map<String,int> parAgent={}; Map<String,int> parPoste={}; int total=0;
    widget.db.affectations.forEach((date, map){ if(date>=d1 && date<=d2){ map.forEach((aid, poste){ parAgent[aid]=(parAgent[aid]??0)+1; parPoste[poste]=(parPoste[poste]??0)+1; total++; }); } });
    return ListView(padding: const EdgeInsets.all(12), children:[
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children:[
        Row(children:[ Text('Du ${DateFormat('dd/MM').format(debut)}'), IconButton(icon: const Icon(Icons.calendar_today), onPressed: () async { var d=await showDatePicker(context:context, initialDate: debut, firstDate: DateTime(2024), lastDate: DateTime(2030)); if(d!=null) setState(()=>debut=d); }), Text('Au ${DateFormat('dd/MM').format(fin)}'), IconButton(icon: const Icon(Icons.calendar_today), onPressed: () async { var d=await showDatePicker(context:context, initialDate: fin, firstDate: DateTime(2024), lastDate: DateTime(2030)); if(d!=null) setState(()=>fin=d); }) ]),
        Text('$total affectations sur la periode', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child: ElevatedButton.icon(onPressed: _exporterCSV, icon: const Icon(Icons.download), label: const Text('Exporter Excel'))),
          const SizedBox(width:8),
          Expanded(child: ElevatedButton.icon(onPressed: _partager, icon: const Icon(Icons.share), label: const Text('Partager'))),
        ]),
      ]))),
      const Text('Par Agent', style: TextStyle(fontWeight: FontWeight.bold, fontSize:16)),
      ...widget.db.agents.map((a)=>Card(child: ListTile(title: Text(a.nom), subtitle: Text('${a.grade} - ${a.mat}'), trailing: Text('${parAgent[a.id]??0} jours', style: const TextStyle(fontWeight: FontWeight.bold))))),
      const SizedBox(height:10),
      const Text('Par Poste', style: TextStyle(fontWeight: FontWeight.bold, fontSize:16)),
      ...parPoste.entries.map((e)=>Card(child: ListTile(title: Text(e.key), trailing: Text('${e.value} fois - ${total==0?0:(e.value/total*100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: LinearProgressIndicator(value: total==0?0:e.value/total)))),
    ]);
  }
  void _exporterCSV(){
    String d1 = DateFormat('yyyy-MM-dd').format(debut); String d2 = DateFormat('yyyy-MM-dd').format(fin);
    StringBuffer sb = StringBuffer('Date;Agent;Grade;Matricule;Poste\n');
    widget.db.affectations.forEach((date, map){ if(date>=d1 && date<=d2){ map.forEach((aid, poste){ var a = widget.db.agents.firstWhere((x)=>x.id==aid, orElse:()=>Agent(id:aid, nom:'?', grade:'', mat:'', dateAffect:'', groupeId:'')); sb.writeln('$date;${a.nom};${a.grade};${a.mat};$poste'); }); } });
    Clipboard.setData(ClipboardData(text: sb.toString()));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV copie ! Colle-le dans Excel / Sheets')));
  }
  void _partager(){
    String txt = 'Statistiques Affectation\nPeriode: ${DateFormat('dd/MM/yyyy').format(debut)} - ${DateFormat('dd/MM/yyyy').format(fin)}\n';
    Clipboard.setData(ClipboardData(text: txt));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copie ! Colle dans WhatsApp')));
  }
}
