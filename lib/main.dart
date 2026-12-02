import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  await GameStore.instance.init();
  runApp(const RealmsApp());
}

class RealmTheme {
  final String id, name, decor;
  final Color bg, surface, panel, accent, text, muted;
  const RealmTheme(this.id, this.name, this.bg, this.surface, this.panel,
      this.accent, this.text, this.muted, this.decor);
  static const all = <RealmTheme>[
    RealmTheme('botanical','Botanical',Color(0xFFF0F1E8),Color(0xFFFAF9F2),Color(0xFFE2E8D9),Color(0xFF71845E),Color(0xFF303A2B),Color(0xFF78806F),'assets/themes/botanical/decor/uglovaya-kompoziciya.svg'),
    RealmTheme('lavender','Lavender',Color(0xFFF0ECF5),Color(0xFFFAF7FC),Color(0xFFE5DDED),Color(0xFF9580AE),Color(0xFF393044),Color(0xFF82788B),'assets/themes/lavender/decor/uglovaya-kompoziciya.svg'),
    RealmTheme('midnight','Midnight',Color(0xFF171B30),Color(0xFF202641),Color(0xFF292F4D),Color(0xFF9B91C7),Color(0xFFF0ECF5),Color(0xFFA8A9BE),'assets/themes/midnight/decor/uglovaya-kompoziciya.svg'),
    RealmTheme('moonlight','Moonlight',Color(0xFF202943),Color(0xFF293451),Color(0xFF34415F),Color(0xFFB5B9DA),Color(0xFFF4F1F8),Color(0xFFB2B7CA),'assets/themes/moonlight/decor/uglovaya-kompoziciya.svg'),
    RealmTheme('rose_garden','Rose Garden',Color(0xFFF5ECEB),Color(0xFFFCF7F4),Color(0xFFEEDCDA),Color(0xFFB77D84),Color(0xFF49343A),Color(0xFF927C80),'assets/themes/rose_garden/decor/uglovaya-kompoziciya.svg'),
    RealmTheme('vintage_library','Vintage Library',Color(0xFFEAE0CC),Color(0xFFF7F0E2),Color(0xFFDED0B5),Color(0xFF92734B),Color(0xFF382D22),Color(0xFF82715D),'assets/themes/vintage_library/decor/bibliotechnaya-kompoziciya.svg'),
  ];
  bool get dark => id == 'midnight' || id == 'moonlight';
}

class Game {
  final int? id;
  final String title, platform, status, genre;
  Game({this.id,required this.title,required this.platform,required this.status,required this.genre});
  Map<String,Object?> toMap()=>{'title':title,'platform':platform,'status':status,'genre':genre};
  factory Game.fromMap(Map<String,Object?> m)=>Game(id:m['id'] as int,title:m['title'] as String,platform:m['platform'] as String,status:m['status'] as String,genre:m['genre'] as String);
}
class GameStore {
  GameStore._();
  static final instance=GameStore._();
  Database? db;
  Future<void> init() async {
    final dir=await getApplicationSupportDirectory();
    await Directory(dir.path).create(recursive:true);
    db=await openDatabase(p.join(dir.path,'lunora_realms.db'),version:1,onCreate:(d,v)=>d.execute('CREATE TABLE games(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,platform TEXT NOT NULL,status TEXT NOT NULL,genre TEXT NOT NULL)'));
  }
  Future<List<Game>> games() async => (await db!.query('games',orderBy:'id DESC')).map(Game.fromMap).toList();
  Future<void> add(Game g) async { await db!.insert('games',g.toMap()); }
}

class RealmsApp extends StatefulWidget {
  const RealmsApp({super.key});
  @override State<RealmsApp> createState()=>_RealmsAppState();
}
class _RealmsAppState extends State<RealmsApp> {
  RealmTheme theme=RealmTheme.all[3];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final p=await SharedPreferences.getInstance();
    final id=p.getString('realm_theme');
    if(mounted)setState(()=>theme=RealmTheme.all.firstWhere((x)=>x.id==id,orElse:()=>RealmTheme.all[3]));
  }
  Future<void> _change(RealmTheme t) async {
    setState(()=>theme=t);
    final p=await SharedPreferences.getInstance(); await p.setString('realm_theme',t.id);
  }
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'Lunora Realms',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,brightness:theme.dark?Brightness.dark:Brightness.light,
      scaffoldBackgroundColor:theme.bg,colorScheme:ColorScheme.fromSeed(seedColor:theme.accent,brightness:theme.dark?Brightness.dark:Brightness.light,surface:theme.surface)),
    home:Shell(theme:theme,onTheme:_change));
}

class Shell extends StatefulWidget {
  final RealmTheme theme; final ValueChanged<RealmTheme> onTheme;
  const Shell({super.key,required this.theme,required this.onTheme});
  @override State<Shell> createState()=>_ShellState();
}
class _ShellState extends State<Shell>{
  int page=0,refresh=0;
  final nav=<({IconData icon,String title})>[
    (icon:Icons.auto_awesome_outlined,title:'РћР±Р·РѕСЂ'),
    (icon:Icons.sports_esports_outlined,title:'Р‘РёР±Р»РёРѕС‚РµРєР°'),
    (icon:Icons.shield_outlined,title:'Р‘РёР»РґС‹'),
    (icon:Icons.person_outline,title:'РџРµСЂСЃРѕРЅР°Р¶Рё'),
    (icon:Icons.menu_book_outlined,title:'Р”РЅРµРІРЅРёРє'),
    (icon:Icons.emoji_events_outlined,title:'Р”РѕСЃС‚РёР¶РµРЅРёСЏ'),
    (icon:Icons.query_stats_outlined,title:'РЎС‚Р°С‚РёСЃС‚РёРєР°'),
    (icon:Icons.settings_outlined,title:'РќР°СЃС‚СЂРѕР№РєРё'),
  ];
  @override Widget build(BuildContext context){
    final t=widget.theme;
    return Scaffold(body:LayoutBuilder(builder:(context,c){
      final compact=c.maxWidth<760;
      return Row(children:[
        if(!compact) _sidebar(t),
        Expanded(child:Stack(children:[
          Positioned.fill(child:ColoredBox(color:t.bg)),
          Positioned(right:-40,top:-35,width:300,height:300,child:IgnorePointer(child:Opacity(opacity:t.dark ? .17 : .22,child:SvgPicture.asset(t.decor,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const SizedBox())))),
          Positioned(left:-55,bottom:-65,width:250,height:250,child:IgnorePointer(child:Opacity(opacity:t.dark ? .10 : .14,child:Transform.rotate(angle:3.14,child:SvgPicture.asset(t.decor,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const SizedBox()))))),
          Column(children:[_topbar(t,compact),Expanded(child:_body(t,compact))])
        ]))
      ]);
    }));
  }
  Widget _sidebar(RealmTheme t)=>Container(width:232,color:t.surface,
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const SizedBox(height:28),
      Padding(padding:const EdgeInsets.symmetric(horizontal:22),child:Row(children:[
        Icon(Icons.nights_stay,color:t.accent,size:27),const SizedBox(width:10),
        Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('LUNORA',style:TextStyle(color:t.text,letterSpacing:3,fontSize:13,fontWeight:FontWeight.bold)),
          Text('REALMS',style:TextStyle(color:t.accent,letterSpacing:4,fontSize:10,fontWeight:FontWeight.bold))
        ])
      ])),
      const SizedBox(height:32),
      Padding(padding:const EdgeInsets.fromLTRB(20,0,10,10),child:Text('РўР’РћРЃ РР“Р РћР’РћР• РџР РћРЎРўР РђРќРЎРўР’Рћ',style:TextStyle(color:t.muted,fontSize:9,letterSpacing:1.2))),
      ...List.generate(nav.length,(i)=>Padding(padding:const EdgeInsets.symmetric(horizontal:9,vertical:2),child:ListTile(
        dense:true,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11)),
        selected:page==i,selectedTileColor:t.accent.withOpacity(.14),
        leading:Icon(nav[i].icon,color:page==i?t.accent:t.muted,size:19),
        title:Text(nav[i].title,style:TextStyle(color:page==i?t.text:t.muted,fontSize:13)),
        onTap:()=>setState(()=>page=i)))),
      const Spacer(),Divider(color:t.accent.withOpacity(.18)),
      Padding(padding:const EdgeInsets.all(17),child:Row(children:[Icon(Icons.cloud_off_outlined,color:t.muted,size:17),const SizedBox(width:8),Text('Р›РѕРєР°Р»СЊРЅС‹Р№ СЂРµР¶РёРј',style:TextStyle(color:t.muted,fontSize:11))]))
    ]));
  Widget _topbar(RealmTheme t,bool compact)=>Container(height:72,padding:EdgeInsets.symmetric(horizontal:compact?12:28),
    decoration:BoxDecoration(color:t.surface.withOpacity(.82),border:Border(bottom:BorderSide(color:t.accent.withOpacity(.16)))),
    child:Row(children:[
      if(compact) IconButton(onPressed:()=>showModalBottomSheet(context:context,backgroundColor:t.surface,builder:(_)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:List.generate(nav.length,(i)=>ListTile(leading:Icon(nav[i].icon,color:t.accent),title:Text(nav[i].title),onTap:(){Navigator.pop(context);setState(()=>page=i);}))))),icon:Icon(Icons.menu,color:t.text)),
      const Spacer(),Text(t.name,style:TextStyle(color:t.muted,fontSize:12)),const SizedBox(width:12),
      PopupMenuButton<RealmTheme>(onSelected:widget.onTheme,itemBuilder:(_)=>RealmTheme.all.map((x)=>PopupMenuItem(value:x,child:Row(children:[CircleAvatar(radius:6,backgroundColor:x.accent),const SizedBox(width:10),Text(x.name),if(x.id==t.id)const Spacer(),if(x.id==t.id)const Icon(Icons.check,size:16)]) )).toList(),
        child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),decoration:BoxDecoration(border:Border.all(color:t.accent.withOpacity(.35)),borderRadius:BorderRadius.circular(22)),child:Row(children:[Icon(Icons.palette_outlined,color:t.accent,size:16),const SizedBox(width:7),Text('РўРµРјС‹',style:TextStyle(color:t.text,fontSize:12)),Icon(Icons.expand_more,color:t.muted,size:16)]))),
      const SizedBox(width:8),IconButton(onPressed:()=>setState(()=>page=7),icon:Icon(Icons.tune,color:t.muted))
    ]));
  Widget _body(RealmTheme t,bool compact){
    if(page==0||page==1)return _libraryHome(t,compact,showAll:page==1);
    if(page==7)return _settings(t);
    final title=nav[page].title;
    final subtitle=switch(page){2=>'РЎР±РѕСЂРєРё РїРµСЂСЃРѕРЅР°Р¶РµР№ Рё РїР»Р°РЅС‹ РїСЂРѕРєР°С‡РєРё.',3=>'Р“РµСЂРѕРё Рё РёС… РёРіСЂРѕРІС‹Рµ РёСЃС‚РѕСЂРёРё.',4=>'Р—Р°РјРµС‚РєРё Рё С…СЂРѕРЅРёРєРё РїСЂРѕС…РѕР¶РґРµРЅРёСЏ.',5=>'РўСЂРѕС„РµРё РёР· С‚РІРѕРёС… РёРіСЂ.',_=>'РРіСЂРѕРІРѕРµ РІСЂРµРјСЏ Рё СЃС‚Р°С‚РёСЃС‚РёРєР°.'};
    return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.auto_awesome,color:t.accent,size:40),const SizedBox(height:14),Text(title,style:TextStyle(color:t.text,fontSize:27)),const SizedBox(height:8),Text(subtitle,style:TextStyle(color:t.muted))]));
  }
  Widget _libraryHome(RealmTheme t,bool compact,{required bool showAll})=>FutureBuilder<List<Game>>(
    key:ValueKey(refresh),future:GameStore.instance.games(),builder:(context,s){
      final games=s.data??[];
      return SingleChildScrollView(padding:EdgeInsets.all(compact?18:32),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(showAll?'РљРћР›Р›Р•РљР¦РРЇ':'РўР’РћР РњРР Р«, РўР’РћР РџР РђР’РР›Рђ',style:TextStyle(color:t.accent,fontSize:10,letterSpacing:2)),
        const SizedBox(height:8),Row(children:[Expanded(child:Text(showAll?'РњРѕСЏ Р±РёР±Р»РёРѕС‚РµРєР°':'Р”РѕР±СЂРѕ РїРѕР¶Р°Р»РѕРІР°С‚СЊ РІ Realms',style:TextStyle(color:t.text,fontSize:compact?24:31))),if(showAll)FilledButton.icon(onPressed:()=>_addGame(t),icon:const Icon(Icons.add,size:17),label:const Text('Р”РѕР±Р°РІРёС‚СЊ'))]),
        const SizedBox(height:8),Text('РРіСЂРѕРІР°СЏ Р±РёР±Р»РёРѕС‚РµРєР°, РїРµСЂСЃРѕРЅР°Р¶Рё Рё РёСЃС‚РѕСЂРёРё РїСЂРѕС…РѕР¶РґРµРЅРёСЏ.',style:TextStyle(color:t.muted,fontSize:12)),
        const SizedBox(height:22),_steamCard(t),if(!showAll)const SizedBox(height:20),
        if(!showAll)Wrap(spacing:12,runSpacing:12,children:[_stat(t,'РР“Р Р«',games.length.toString(),Icons.sports_esports),_stat(t,'Р‘РР›Р”Р«','0',Icons.shield_outlined),_stat(t,'РР“Р РћР’Р«Р• Р§РђРЎР«','Steam',Icons.schedule)]),
        const SizedBox(height:26),if(!showAll)Text('РўРІРѕСЏ Р±РёР±Р»РёРѕС‚РµРєР°',style:TextStyle(color:t.text,fontSize:20)),
        if(!showAll)const SizedBox(height:12),
        if(games.isEmpty)_empty(t)else _gameGrid(t,showAll?games:games.take(4).toList(),compact),
      ]));
    });
  Widget _steamCard(RealmTheme t)=>_card(t,Row(children:[
    Icon(Icons.sports_esports,color:t.accent,size:25),const SizedBox(width:12),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Steam',style:TextStyle(color:t.text,fontWeight:FontWeight.w600)),
      const SizedBox(height:3),Text('РџРѕРґРєР»СЋС‡РµРЅРёРµ Рё РёРјРїРѕСЂС‚ Р±РёР±Р»РёРѕС‚РµРєРё Р±СѓРґСѓС‚ РґРѕР±Р°РІР»РµРЅС‹ СЃР»РµРґСѓСЋС‰РёРј СЌС‚Р°РїРѕРј.',style:TextStyle(color:t.muted,fontSize:11))
    ])),OutlinedButton(onPressed:()=>_showInfo(t),child:Text('РџРѕРґСЂРѕР±РЅРµРµ',style:TextStyle(color:t.accent,fontSize:11)))
  ]));
  void _showInfo(RealmTheme t)=>showDialog(context:context,builder:(_)=>AlertDialog(backgroundColor:t.surface,title:const Text('РРЅС‚РµРіСЂР°С†РёСЏ Steam'),content:const Text('РџРѕРґРєР»СЋС‡РµРЅРёРµ Р±СѓРґРµС‚ СЂРµР°Р»РёР·РѕРІР°РЅРѕ С‡РµСЂРµР· Steam OpenID Рё Steam Web API. Р”Р»СЏ РёРјРїРѕСЂС‚Р° Р»РёС‡РЅРѕР№ Р±РёР±Р»РёРѕС‚РµРєРё РїРѕС‚СЂРµР±СѓРµС‚СЃСЏ РїСѓР±Р»РёС‡РЅС‹Р№ РґРѕСЃС‚СѓРї Рє СЃРІРµРґРµРЅРёСЏРј РѕР± РёРіСЂР°С….'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('РџРѕРЅСЏС‚РЅРѕ'))]));
  Widget _stat(RealmTheme t,String label,String value,IconData icon)=>Container(width:170,padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:t.surface,borderRadius:BorderRadius.circular(15),border:Border.all(color:t.accent.withOpacity(.17))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:t.accent),const SizedBox(height:12),Text(value,style:TextStyle(color:t.text,fontSize:22)),Text(label,style:TextStyle(color:t.muted,fontSize:9,letterSpacing:1))]));
  Widget _empty(RealmTheme t)=>_card(t,Padding(padding:const EdgeInsets.symmetric(vertical:28),child:Center(child:Column(children:[Icon(Icons.auto_awesome,color:t.accent,size:38),const SizedBox(height:12),Text('РўРІРѕСЏ РєРѕР»Р»РµРєС†РёСЏ РїРѕРєР° РїСѓСЃС‚Р°',style:TextStyle(color:t.text,fontSize:17)),const SizedBox(height:6),Text('Р”РѕР±Р°РІСЊ РёРіСЂСѓ РІСЂСѓС‡РЅСѓСЋ РёР»Рё РїРѕРґРєР»СЋС‡Рё Steam.',style:TextStyle(color:t.muted,fontSize:12)),const SizedBox(height:15),FilledButton.icon(onPressed:()=>_addGame(t),icon:const Icon(Icons.add),label:const Text('Р”РѕР±Р°РІРёС‚СЊ РёРіСЂСѓ'))]))));
  Widget _gameGrid(RealmTheme t, List<Game> games, bool compact) {
    return Wrap(
      spacing: 13,
      runSpacing: 13,
      children: games.map((g) {
        return Container(
          width: compact ? 175 : 220,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: t.accent.withOpacity(.17)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 78,
                width: double.infinity,
                decoration: BoxDecoration(color: t.panel, borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.sports_esports_outlined, color: t.accent, size: 31),
              ),
              const SizedBox(height: 10),
              Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.text, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(g.platform, style: TextStyle(color: t.muted, fontSize: 10)),
              const SizedBox(height: 8),
              Text(g.status, style: TextStyle(color: t.accent, fontSize: 10)),
            ],
          ),
        );
      }).toList(),
    );
  }
  Future<void> _addGame(RealmTheme t)async{
    final title=TextEditingController(),genre=TextEditingController();
    String platform='Steam',status='РќРµ РЅР°С‡Р°С‚Р°';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(backgroundColor:t.surface,title:Text('Р”РѕР±Р°РІРёС‚СЊ РёРіСЂСѓ',style:TextStyle(color:t.text)),content:SizedBox(width:360,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:title,decoration:const InputDecoration(labelText:'РќР°Р·РІР°РЅРёРµ РёРіСЂС‹')),
      TextField(controller:genre,decoration:const InputDecoration(labelText:'Р–Р°РЅСЂ')),
      const SizedBox(height:12),DropdownButtonFormField(value:platform,decoration:const InputDecoration(labelText:'РњР°РіР°Р·РёРЅ / РїР»Р°С‚С„РѕСЂРјР°'),items:['Steam','GOG','Epic Games','Microsoft Store','Р”СЂСѓРіРѕР№ PC'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>platform=v??platform)),
      const SizedBox(height:12),DropdownButtonFormField(value:status,decoration:const InputDecoration(labelText:'РЎС‚Р°С‚СѓСЃ'),items:['РќРµ РЅР°С‡Р°С‚Р°','РРіСЂР°СЋ','РџСЂРѕР№РґРµРЅР°','РќР° РїР°СѓР·Рµ','Р—Р°Р±СЂРѕС€РµРЅР°'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>status=v??status))
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('РћС‚РјРµРЅР°')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('РЎРѕС…СЂР°РЅРёС‚СЊ'))])));
    if(ok==true&&title.text.trim().isNotEmpty){await GameStore.instance.add(Game(title:title.text.trim(),genre:genre.text.trim(),platform:platform,status:status));setState(()=>refresh++);}
    title.dispose();genre.dispose();
  }
  Widget _settings(RealmTheme t)=>SingleChildScrollView(padding:const EdgeInsets.all(30),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('РџР•Р РЎРћРќРђР›РР—РђР¦РРЇ',style:TextStyle(color:t.accent,fontSize:10,letterSpacing:2)),const SizedBox(height:8),Text('РўРµРјС‹ РѕС„РѕСЂРјР»РµРЅРёСЏ',style:TextStyle(color:t.text,fontSize:27)),const SizedBox(height:18),
    Wrap(spacing:12,runSpacing:12,children:RealmTheme.all.map((x)=>InkWell(onTap:()=>widget.onTheme(x),child:Container(width:155,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:x.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:x.id==t.id?x.accent:x.accent.withOpacity(.2),width:x.id==t.id?2:1)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(height:48,decoration:BoxDecoration(color:x.bg,borderRadius:BorderRadius.circular(9)),child:Center(child:Icon(Icons.auto_awesome,color:x.accent))),const SizedBox(height:8),Text(x.name,style:TextStyle(color:x.text,fontWeight:FontWeight.w600))])))).toList()),
    const SizedBox(height:25),_steamCard(t),const SizedBox(height:12),_card(t,Text('Р”Р°РЅРЅС‹Рµ РёРіСЂ СЃРѕС…СЂР°РЅСЏСЋС‚СЃСЏ Р»РѕРєР°Р»СЊРЅРѕ. РћР±Р»Р°С‡РЅР°СЏ СЃРёРЅС…СЂРѕРЅРёР·Р°С†РёСЏ Р±СѓРґРµС‚ РґРѕР±Р°РІР»РµРЅР° РѕС‚РґРµР»СЊРЅРѕ.',style:TextStyle(color:t.muted,fontSize:12)))
  ]));
  Widget _card(RealmTheme t,Widget child)=>Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:t.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:t.accent.withOpacity(.17))),child:child);
}

