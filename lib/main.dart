import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = EmpireStore();
  await store.open();
  await store.seedIfEmpty();
  runApp(EmpireApp(store: store));
}

class EmpireApp extends StatelessWidget {
  const EmpireApp({super.key, required this.store});
  final EmpireStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'إمبراطوريتي',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7257D9)),
        scaffoldBackgroundColor: const Color(0xFFF7F6FB),
      ),
      home: HomePage(store: store),
    );
  }
}

class EmpireStore {
  Database? _db;
  Database get db => _db!;

  Future<void> open() async {
    final base = await getDatabasesPath();
    _db = await openDatabase(
      p.join(base, 'hymnex_empire.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE rooms(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            kind TEXT NOT NULL,
            subtitle TEXT NOT NULL,
            unread INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE bots(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            rank TEXT NOT NULL,
            team TEXT NOT NULL,
            stars INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'ساكت'
          )
        ''');
        await db.execute('''
          CREATE TABLE messages(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            room_id INTEGER NOT NULL,
            sender TEXT NOT NULL,
            rank TEXT NOT NULL,
            body TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> seedIfEmpty() async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM rooms'),
    ) ?? 0;
    if (count != 0) return;

    await db.transaction((txn) async {
      final rooms = [
        ['إمبراطوريتي', 'empire', 'الديوان الإمبراطوري'],
        ['مجلس نواب الإمبراطور', 'council', 'غرفة خاصة'],
        ['مجلس الشيوخ السري', 'secret', 'غرفة سرية'],
        ['إدارة إقليم المماليك', 'region', 'رئيس الإقليم والقادة'],
        ['فرقة الفرسان', 'team', 'إقليم المماليك'],
        ['فرقة الصقور', 'team', 'إقليم المماليك'],
        ['إدارة إقليم الأساطير', 'region', 'رئيس الإقليم والقادة'],
        ['فرقة التنين', 'team', 'إقليم الأساطير'],
        ['تسويق الإمبراطوريات', 'marketing', 'رؤساء الإمبراطوريات'],
        ['تسويق الفرق', 'marketing', 'قادة الفرق'],
      ];
      for (final r in rooms) {
        await txn.insert('rooms', {
          'name': r[0], 'kind': r[1], 'subtitle': r[2], 'unread': 0,
        });
      }

      final bots = [
        ['قيس', 'رئيس فريق', 'الفرسان', 82, 'نشط'],
        ['سليم', 'نائب رئيس فريق', 'الفرسان', 64, 'ساكت'],
        ['ليث', 'مشرف', 'الفرسان', 39, 'نشط'],
        ['ريان', 'عضو متميز', 'الفرسان', 25, 'ساكت'],
        ['آدم', 'رئيس فريق', 'الصقور', 91, 'نشط'],
        ['مالك', 'مشرف', 'التنين', 48, 'ساكت'],
      ];
      for (final b in bots) {
        await txn.insert('bots', {
          'name': b[0], 'rank': b[1], 'team': b[2],
          'stars': b[3], 'status': b[4],
        });
      }
      await txn.insert('settings', {'key': 'world_running', 'value': '1'});
      await txn.insert('settings', {'key': 'activity_speed', 'value': 'متوسط'});
      await txn.insert('messages', {
        'room_id': 1, 'sender': 'النظام', 'rank': 'إشعار',
        'body': 'مرحباً بك أيها الإمبراطور. هذا سجل محلي محفوظ على جهازك.',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<List<Map<String, Object?>>> rooms() =>
      db.query('rooms', orderBy: 'id ASC');

  Future<List<Map<String, Object?>>> bots() =>
      db.query('bots', orderBy: 'stars DESC');

  Future<List<Map<String, Object?>>> messages(int roomId) =>
      db.query('messages', where: 'room_id = ?', whereArgs: [roomId],
          orderBy: 'created_at ASC', limit: 100);

  Future<void> sendMessage(int roomId, String body) async {
    if (body.trim().isEmpty) return;
    await db.insert('messages', {
      'room_id': roomId, 'sender': 'أنت', 'rank': 'الإمبراطور',
      'body': body.trim(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<String> setting(String key, {String fallback = ''}) async {
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? fallback : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) =>
      db.insert('settings', {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> addLocalNotice(int roomId, String body) async {
    await db.insert('messages', {
      'room_id': roomId, 'sender': 'النظام', 'rank': 'إشعار',
      'body': body, 'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> reset() async {
    await db.delete('messages');
    await db.delete('bots');
    await db.delete('rooms');
    await db.delete('settings');
    await seedIfEmpty();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});
  final EmpireStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  bool _running = true;
  String _speed = 'متوسط';
  List<Map<String, Object?>> _rooms = [];
  List<Map<String, Object?>> _bots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final running = await widget.store.setting('world_running', fallback: '1');
    final speed = await widget.store.setting('activity_speed', fallback: 'متوسط');
    final rooms = await widget.store.rooms();
    final bots = await widget.store.bots();
    if (!mounted) return;
    setState(() {
      _running = running == '1';
      _speed = speed;
      _rooms = rooms;
      _bots = bots;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _chatsPage(),
      _botsPage(),
      _controlPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('إمبراطوريتي', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (v) => setState(() => _tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'الدردشات'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'الأعضاء'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'مركز القيادة'),
        ],
      ),
    );
  }

  Widget _chatsPage() {
    if (_rooms.isEmpty) return const Center(child: CircularProgressIndicator());
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _rooms.length,
      separatorBuilder: (_, __) => const SizedBox(height: 5),
      itemBuilder: (context, index) {
        final room = _rooms[index];
        final id = room['id'] as int;
        final kind = room['kind'] as String;
        final icon = kind == 'empire' ? Icons.account_balance :
            kind == 'team' ? Icons.shield_outlined :
            kind == 'council' || kind == 'secret' ? Icons.groups_2_outlined :
            kind == 'marketing' ? Icons.campaign_outlined : Icons.apartment;
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Icon(icon)),
            title: Text(room['name'] as String,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(room['subtitle'] as String),
            trailing: const Icon(Icons.chevron_left),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(
                builder: (_) => ChatPage(store: widget.store, room: room),
              ));
              _load();
            },
          ),
        );
      },
    );
  }

  Widget _botsPage() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text('الشخصيات المحفوظة: ${_bots.length}',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._bots.map((b) => Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(b['name'] as String),
            subtitle: Text('${b['rank']} • ${b['team']}'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${b['stars']} ⭐'),
                Text(b['status'] as String, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        )),
      ],
    );
  }

  Widget _controlPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: SwitchListTile(
            title: const Text('تشغيل العالم', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(_running ? 'العالم يعمل أثناء فتح التطبيق' : 'العالم متوقف'),
            value: _running,
            onChanged: (v) async {
              setState(() => _running = v);
              await widget.store.setSetting('world_running', v ? '1' : '0');
              await widget.store.addLocalNotice(1, v
                  ? 'تم تشغيل العالم.'
                  : 'تم إيقاف العالم وحفظ البيانات.');
            },
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.speed),
            title: const Text('سرعة النشاط'),
            subtitle: DropdownButton<String>(
              value: _speed,
              isExpanded: true,
              items: const ['بطيء جداً', 'بطيء', 'متوسط', 'عادي', 'سريع', 'سريع جداً']
                  .map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _speed = v);
                await widget.store.setSetting('activity_speed', v);
              },
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.admin_panel_settings_outlined),
            title: const Text('قواعد التشغيل'),
            subtitle: const Text('البيانات محلية. لا توجد اتصالات بخوادم خارجية في هذا الإصدار.'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restart_alt, color: Colors.red),
            title: const Text('إعادة ضبط بيانات التطبيق'),
            subtitle: const Text('يحذف الغرف والشخصيات والرسائل والإعدادات المحلية.'),
            onTap: _confirmReset,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmReset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد إعادة الضبط'),
        content: const Text('سيتم حذف البيانات المحلية وإعادة إنشاء عالم البداية. هل تريد المتابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إعادة الضبط')),
        ],
      ),
    );
    if (yes == true) {
      await widget.store.reset();
      await _load();
    }
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.store, required this.room});
  final EmpireStore store;
  final Map<String, Object?> room;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, Object?>> _messages = [];
  List<Map<String, Object?>> _members = [];
  bool _loading = true;

  int get roomId => widget.room['id'] as int;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  Future<void> _loadRoom() async {
    // تحميل الرسائل والأعضاء عند فتح الغرفة فقط، وليس عند فتح قائمة الدردشات.
    final messages = await widget.store.messages(roomId);
    final bots = await widget.store.bots();
    final roomName = widget.room['name'] as String;
    final team = roomName.replaceFirst('فرقة ', '');
    final members = roomName.startsWith('فرقة ')
        ? bots.where((b) => b['team'] == team).toList()
        : bots;
    if (!mounted) return;
    setState(() {
      _messages = messages;
      _members = members;
      _loading = false;
    });
    _jumpBottom();
  }

  void _jumpBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    await widget.store.sendMessage(roomId, text);
    _controller.clear();
    await _loadRoom();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.room['name'] as String),
            Text('${_members.length} شخصية محفوظة',
                style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الأعضاء',
            icon: const Icon(Icons.people_outline),
            onPressed: _showMembers,
          ),
          IconButton(
            tooltip: 'الأزرار',
            icon: const Icon(Icons.grid_view_rounded),
            onPressed: _showRoomActions,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      final mine = m['sender'] == 'أنت';
                      final time = DateTime.fromMillisecondsSinceEpoch(
                          m['created_at'] as int);
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 310),
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFFE8E1FF) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m['sender']} • ${m['rank']}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(m['body'] as String),
                              const SizedBox(height: 4),
                              Text('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 5, 10, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: 'اكتب رسالة...',
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _send,
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  void _showMembers() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .65,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('أعضاء الغرفة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              ),
              ..._members.map((b) => ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(b['name'] as String),
                subtitle: Text('${b['rank']} • ${b['team']}'),
                trailing: Text('${b['stars']} ⭐'),
              )),
            ],
          ),
        ),
      ),
    );
  }

  void _showRoomActions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(title: Text('أدوات الغرفة', style: TextStyle(fontWeight: FontWeight.bold))),
            ListTile(
              leading: const Icon(Icons.people_alt_outlined),
              title: const Text('عرض أعضاء الغرفة'),
              onTap: () { Navigator.pop(ctx); _showMembers(); },
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('تحديث الرسائل'),
              onTap: () { Navigator.pop(ctx); _loadRoom(); },
            ),
          ],
        ),
      ),
    );
  }
}
