import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:uuid/uuid.dart';
import 'dart:io';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DB.instance.open();
  runApp(const RoseNote());
}

class DB {
  DB._();
  static final instance = DB._();
  Database? db;
  Future<void> open() async {
    final dir = await getApplicationDocumentsDirectory();
    db = await openDatabase(p.join(dir.path, 'rose_note.db'), version: 2,
      onCreate: (d, v) async {
        await d.execute('CREATE TABLE categories(id TEXT PRIMARY KEY,name TEXT NOT NULL,color INTEGER NOT NULL,icon TEXT NOT NULL)');
        await d.execute('CREATE TABLE notes(id TEXT PRIMARY KEY,title TEXT NOT NULL,content TEXT NOT NULL,category_id TEXT NOT NULL,created_at TEXT NOT NULL,updated_at TEXT NOT NULL,is_pinned INTEGER NOT NULL DEFAULT 0,is_archived INTEGER NOT NULL DEFAULT 0)');
        await d.execute('CREATE TABLE tasks(id TEXT PRIMARY KEY,title TEXT NOT NULL,due_at TEXT NOT NULL,done INTEGER NOT NULL DEFAULT 0,note_id TEXT)');
        await d.execute('CREATE TABLE documents(id TEXT PRIMARY KEY,name TEXT NOT NULL,path TEXT NOT NULL,added_at TEXT NOT NULL)');
        await seed(d);
      },
      onUpgrade: (d, old, next) async {
        if (old < 2) {
          await d.insert('categories', {'id':'uncategorized','name':'بدون دسته‌بندی','color':0xff888888,'icon':'folder_off'}, conflictAlgorithm: ConflictAlgorithm.ignore);
          await d.execute("UPDATE notes SET category_id='uncategorized' WHERE category_id NOT IN (SELECT id FROM categories)");
        }
      });
    await db!.insert('categories', {'id':'uncategorized','name':'بدون دسته‌بندی','color':0xff888888,'icon':'folder_off'}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
  Future<void> seed(Database d) async {
    final cats = [
      ['uncategorized','بدون دسته‌بندی',0xff888888,'folder_off'],
      ['ai','هوش مصنوعی',0xff7568e8,'psychology'], ['prompt','پرامپت‌نویسی',0xff258f88,'terminal'],
      ['sales','فروش',0xffe59b36,'trending_up'], ['personal','شخصی',0xff71956a,'person'],
      ['general','عمومی',0xff7d8794,'folder']
    ];
    for (final c in cats) {
      await d.insert('categories', {'id':c[0],'name':c[1],'color':c[2],'icon':c[3]}, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }
  Future<List<Map<String,Object?>>> categories() => db!.query('categories', orderBy:"CASE WHEN id='uncategorized' THEN 0 ELSE 1 END,name");
  Future<List<Map<String,Object?>>> notes({String? category}) => db!.query('notes', where: category == null ? 'is_archived=0' : 'is_archived=0 AND category_id=?', whereArgs: category == null ? null : [category], orderBy:'is_pinned DESC,updated_at DESC');
  Future<void> save(Map<String,Object?> n) async => db!.insert('notes',n,conflictAlgorithm:ConflictAlgorithm.replace);
  Future<void> removeCategory(String id) async {
    if (id == 'uncategorized') return;
    await db!.transaction((t) async {
      await t.update('notes', {'category_id':'uncategorized'}, where:'category_id=?', whereArgs:[id]);
      await t.delete('categories', where:'id=?', whereArgs:[id]);
    });
  }
}

class RoseNote extends StatelessWidget {
  const RoseNote({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title:'ROSE NOTE', debugShowCheckedModeBanner:false,
    locale:const Locale('fa','IR'), supportedLocales:const [Locale('fa','IR')],
    localizationsDelegates:GlobalMaterialLocalizations.delegates,
    theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff7654a8)),fontFamily:null),
    home:const Home());
}

class Home extends StatefulWidget { const Home({super.key}); @override State<Home> createState()=>_HomeState(); }
class _HomeState extends State<Home> {
  List<Map<String,Object?>> notes=[], cats=[]; String? category; String query=''; bool busy=true;
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    cats=await DB.instance.categories(); notes=await DB.instance.notes(category:category);
    if(mounted)setState(()=>busy=false);
  }
  String jalali(DateTime d) {
    final j=Gregorian(d.year,d.month,d.day).toJalali();
    return '${j.year}/${j.month.toString().padLeft(2,'0')}/${j.day.toString().padLeft(2,'0')}';
  }
  Future<void> edit([Map<String,Object?>? old]) async {
    final title=TextEditingController(text:old?['title'] as String? ?? '');
    final body=TextEditingController(text:old?['content'] as String? ?? '');
    String cat=old?['category_id'] as String? ?? 'uncategorized';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(old==null?'یادداشت جدید':'ویرایش یادداشت'),
      content:SizedBox(width:360,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان')),
        TextField(controller:body,minLines:4,maxLines:10,decoration:const InputDecoration(labelText:'متن')),
        DropdownButtonFormField<String>(value:cats.any((c)=>c['id']==cat)?cat:'uncategorized',items:cats.map((c)=>DropdownMenuItem(value:c['id'] as String,child:Text(c['name'] as String))).toList(),onChanged:(v)=>setDialog(()=>cat=v??'uncategorized'))
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('انصراف')),FilledButton(onPressed:()async{
        if(title.text.trim().isEmpty)return;
        final now=DateTime.now().toIso8601String();
        await DB.instance.save({'id':old?['id']??const Uuid().v4(),'title':title.text.trim(),'content':body.text,'category_id':cat,'created_at':old?['created_at']??now,'updated_at':now,'is_pinned':old?['is_pinned']??0,'is_archived':old?['is_archived']??0});
        if(ctx.mounted)Navigator.pop(ctx);
      },child:const Text('ذخیره'))])));
    await load();
  }
  Future<void> addCategory() async {
    final c=TextEditingController();
    final name=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('دسته جدید'),content:TextField(controller:c),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('لغو')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()),child:const Text('ثبت'))]));
    if(name==null||name.isEmpty)return;
    await DB.instance.db!.insert('categories',{'id':'custom_${const Uuid().v4()}','name':name,'color':0xff7654a8,'icon':'folder'});
    await load();
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('ROSE NOTE'),actions:[IconButton(onPressed:addCategory,icon:const Icon(Icons.create_new_folder_outlined))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:()=>edit(),icon:const Icon(Icons.add),label:const Text('یادداشت جدید')),
    body:busy?const Center(child:CircularProgressIndicator()):Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'جست‌وجو',border:OutlineInputBorder()))),
      SizedBox(height:48,child:ListView(scrollDirection:Axis.horizontal,children:[
        ChoiceChip(label:const Text('همه'),selected:category==null,onSelected:(_){category=null;load();}),
        ...cats.map((c)=>Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:GestureDetector(onLongPress:()async{
          if(c['id']=='uncategorized')return;
          final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف دسته؟'),content:const Text('یادداشت‌ها حفظ و به بدون دسته‌بندی منتقل می‌شوند.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('لغو')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));
          if(ok==true){await DB.instance.removeCategory(c['id'] as String);if(category==c['id'])category=null;await load();}
        },child:ChoiceChip(label:Text(c['name'] as String),selected:category==c['id'],onSelected:(_){category=c['id'] as String;load();}))))
      ])),
      Expanded(child:ListView.builder(itemCount:notes.where((n)=>(n['title'] as String).contains(query)||(n['content'] as String).contains(query)).length,itemBuilder:(ctx,i){
        final shown=notes.where((n)=>(n['title'] as String).contains(query)||(n['content'] as String).contains(query)).toList();final n=shown[i];
        final dt=DateTime.tryParse(n['updated_at'] as String? ?? '')??DateTime.now();
        return Card(child:ListTile(title:Text(n['title'] as String),subtitle:Text('${n['content']}\nویرایش: ${jalali(dt)}',maxLines:3,overflow:TextOverflow.ellipsis),onTap:()=>edit(n),trailing:PopupMenuButton<String>(onSelected:(v)async{
          if(v=='delete')await DB.instance.db!.delete('notes',where:'id=?',whereArgs:[n['id']]);
          if(v=='archive')await DB.instance.db!.update('notes',{'is_archived':1},where:'id=?',whereArgs:[n['id']]);
          if(v=='pin')await DB.instance.db!.update('notes',{'is_pinned':(n['is_pinned'] as int)==1?0:1},where:'id=?',whereArgs:[n['id']]);
          await load();
        },itemBuilder:(_)=>const [PopupMenuItem(value:'pin',child:Text('سنجاق/برداشتن')),PopupMenuItem(value:'archive',child:Text('بایگانی')),PopupMenuItem(value:'delete',child:Text('حذف'))])));
      })),
    ]));
}
