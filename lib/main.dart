import 'dart:async';
import 'dart:math';
import 'package:chewie/chewie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

const kPrimary = Color(0xFF7C3AED);
const kLight = Color(0xFFA78BFA);
const kBg = Color(0xFF0F0B1E);
const kLive = Color(0xFFEF4444);
const kAdminPass = String.fromEnvironment('ADMIN_PASS');

final db = FirebaseFirestore.instance;
CollectionReference<Map<String, dynamic>> col(String n) => db.collection(n);
final oled = ValueNotifier<bool>(false);
final favTick = ValueNotifier<int>(0);
late SharedPreferences prefs;

String _s(Map<String, dynamic> d, String k) => (d[k] ?? '').toString();
List<Map<String, dynamic>> _l(dynamic v) =>
    ((v ?? []) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
Color bg(BuildContext c) => Theme.of(c).scaffoldBackgroundColor;
void toast(BuildContext c, String t) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));
Widget msg(String t) => Padding(
    padding: const EdgeInsets.all(40),
    child: Center(child: Text(t, style: const TextStyle(color: Colors.white54))));
String ago(Timestamp? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t.toDate());
  if (d.inMinutes < 60) return 'منذ ${max(d.inMinutes, 1)} د';
  if (d.inHours < 24) return 'منذ ${d.inHours} س';
  return 'منذ ${d.inDays} يوم';
}

bool isFav(String id) => (prefs.getStringList('favs') ?? []).any((e) => e.split(':').first == id);

Future<void> toggleFav(String id, String name) async {
  final l = List<String>.from(prefs.getStringList('favs') ?? []);
  try {
    if (isFav(id)) {
      l.removeWhere((e) => e.split(':').first == id);
      await FirebaseMessaging.instance.unsubscribeFromTopic('team_$id');
    } else {
      l.add('$id:$name');
      await FirebaseMessaging.instance.subscribeToTopic('team_$id');
    }
  } catch (_) {}
  await prefs.setStringList('favs', l);
  favTick.value++;
}

Future<void> syncTopics() async {
  final m = FirebaseMessaging.instance;
  try {
    if (prefs.getBool('onlyFav') ?? false) {
      await m.unsubscribeFromTopic('goals');
    } else {
      await m.subscribeToTopic('goals');
    }
    for (final f in prefs.getStringList('favs') ?? []) {
      await m.subscribeToTopic('team_${f.split(':').first}');
    }
  } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAPldI6BsscqI3zQ1F7BQYsIz70AxZ8DTc',
      appId: '1:124621760768:android:c374221ad49db16859abe5',
      messagingSenderId: '124621760768',
      projectId: 'darbet',
      storageBucket: 'darbet.firebasestorage.app',
    ),
  );
  prefs = await SharedPreferences.getInstance();
  oled.value = prefs.getBool('oled') ?? false;
  try {
    await FirebaseMessaging.instance.requestPermission();
  } catch (_) {}
  syncTopics();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: oled,
        builder: (_, o, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'ضربة البداية',
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: o ? Colors.black : kBg,
            colorScheme: const ColorScheme.dark(primary: kPrimary, secondary: kLight),
            textTheme: GoogleFonts.tajawalTextTheme(ThemeData.dark().textTheme),
            appBarTheme: AppBarTheme(
                backgroundColor: o ? Colors.black : kBg, elevation: 0, scrolledUnderElevation: 0),
          ),
          builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const Splash(),
        ),
      );
}

class Credit extends StatelessWidget {
  const Credit({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Developer: Mohamed Khalifa',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Colors.white38, letterSpacing: .5)),
      );
}

// ---------------- Splash ----------------
class _P {
  double x, y, vx, vy, r, l;
  Color c;
  _P(this.x, this.y, this.vx, this.vy, this.r, this.l, this.c);
}

class FirePainter extends CustomPainter {
  final List<_P> ps;
  FirePainter(this.ps, Listenable repaint) : super(repaint: repaint);
  @override
  void paint(Canvas canvas, Size size) {
    for (final p in ps) {
      canvas.drawCircle(
          Offset(p.x, p.y),
          p.r * 1.5,
          Paint()
            ..color = p.c.withOpacity(p.l.clamp(0.0, 1.0).toDouble())
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, p.r));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2500));
  final rnd = Random();
  final ps = <_P>[];
  Size sz = Size.zero;
  static const cols = [Color(0xFFFFAA28), Color(0xFFFF5A1E), Color(0xFFA78BFA)];

  @override
  void initState() {
    super.initState();
    c.addListener(tick);
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (_, __, ___) => const Home(),
          transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ch),
        ));
      }
    });
    c.forward();
  }

  void tick() {
    if (sz == Size.zero) return;
    for (var i = 0; i < 3; i++) {
      ps.add(_P(
          sz.width / 2 + (rnd.nextDouble() - .5) * sz.width * .5,
          sz.height * .5 + rnd.nextDouble() * sz.height * .08,
          (rnd.nextDouble() - .5) * 1.2,
          -(1.1 + rnd.nextDouble() * 2.4),
          2 + rnd.nextDouble() * 4,
          1,
          cols[rnd.nextInt(3)]));
    }
    for (final p in ps) {
      p.x += p.vx + sin(p.y / 30) * .3;
      p.y += p.vy;
      p.l -= .012;
    }
    ps.removeWhere((p) => p.l <= 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    sz = MediaQuery.of(context).size;
    final w = min(sz.width * .84, 360.0);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: RadialGradient(
                center: Alignment(0, -.1), radius: .9, colors: [Color(0xFF2A1458), kBg])),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: FirePainter(ps, c))),
          Center(
            child: AnimatedBuilder(
              animation: c,
              builder: (_, __) {
                final pop = Curves.elasticOut.transform((c.value / .4).clamp(0.0, 1.0).toDouble());
                final op = (c.value / .15).clamp(0.0, 1.0).toDouble();
                final t = ((c.value - .35) / .5).clamp(0.0, 1.0).toDouble();
                return Opacity(
                  opacity: op,
                  child: Transform.scale(
                    scale: .2 + .8 * pop,
                    child: SizedBox(
                      width: w,
                      height: w,
                      child: Stack(alignment: Alignment.center, children: [
                        Container(
                          width: w * .6,
                          height: w * .6,
                          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                            BoxShadow(color: kPrimary.withOpacity(.45), blurRadius: 90, spreadRadius: 10)
                          ]),
                        ),
                        ShaderMask(
                          blendMode: BlendMode.srcATop,
                          shaderCallback: (r) {
                            final x = -1.6 + 3.2 * t;
                            return LinearGradient(
                              begin: Alignment(x - .4, -1),
                              end: Alignment(x + .4, 1),
                              colors: [Colors.transparent, Colors.white.withOpacity(.85), Colors.transparent],
                            ).createShader(r);
                          },
                          child: Image.asset('assets/logo.png', width: w, height: w),
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(child: Credit())),
        ]),
      ),
    );
  }
}

// ---------------- Models & small widgets ----------------
class M {
  final String id, home, away, homeId, awayId, homeCrest, awayCrest, league, status, channel;
  final int sh, sa;
  final DateTime kickoff;
  final List<Map<String, dynamic>> servers, events;
  final Map<String, dynamic> pred;
  M(this.id, Map<String, dynamic> d)
      : home = _s(d, 'home'),
        away = _s(d, 'away'),
        homeId = _s(d, 'homeId'),
        awayId = _s(d, 'awayId'),
        homeCrest = _s(d, 'homeCrest'),
        awayCrest = _s(d, 'awayCrest'),
        league = _s(d, 'league'),
        channel = _s(d, 'channel'),
        status = (d['status'] ?? 'TIMED').toString(),
        sh = (d['sh'] as num?)?.toInt() ?? 0,
        sa = (d['sa'] as num?)?.toInt() ?? 0,
        kickoff = (d['kickoff'] as Timestamp?)?.toDate() ?? DateTime.now(),
        servers = _l(d['servers']),
        events = _l(d['events']),
        pred = Map<String, dynamic>.from((d['pred'] ?? {}) as Map);
  bool get live => status == 'IN_PLAY' || status == 'PAUSED';
  bool get done => status == 'FINISHED';
  int get mm {
    var m = DateTime.now().difference(kickoff).inMinutes;
    if (m > 60) m -= 15;
    return m < 1 ? 1 : (m > 90 ? 90 : m);
  }

  String get minuteText => status == 'PAUSED' ? 'استراحة' : (mm >= 90 ? '90+′' : '$mm′');
}

class Crest extends StatelessWidget {
  final String url, name;
  final double s;
  const Crest(this.url, this.name, {this.s = 32, super.key});
  Widget fb() => CircleAvatar(
      radius: s / 2,
      backgroundColor: kPrimary.withOpacity(.5),
      child: Text(name.isEmpty ? '?' : name[0], style: const TextStyle(fontWeight: FontWeight.w900)));
  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return fb();
    return SizedBox(
      width: s,
      height: s,
      child: url.endsWith('.svg')
          ? SvgPicture.network(url, fit: BoxFit.contain, placeholderBuilder: (_) => fb())
          : Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fb()),
    );
  }
}

class FadeChips extends StatelessWidget {
  final List<String> items;
  final int sel;
  final ValueChanged<int> onTap;
  const FadeChips(this.items, this.sel, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
            stops: [0, .06, .94, 1],
          ).createShader(r),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: i == sel ? const LinearGradient(colors: [kPrimary, Color(0xFFA855F7)]) : null,
                  color: i == sel ? null : Colors.white10,
                ),
                child: Text(items[i],
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: i == sel ? Colors.white : Colors.white60)),
              ),
            ),
          ),
        ),
      );
}

class Countdown extends StatefulWidget {
  final DateTime to;
  const Countdown(this.to, {super.key});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final Timer t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.to.difference(DateTime.now());
    if (d.isNegative) return const Text('على وشك', style: TextStyle(fontSize: 11, color: Colors.white54));
    String p(int n) => n.toString().padLeft(2, '0');
    return Text('${p(d.inHours)}:${p(d.inMinutes % 60)}:${p(d.inSeconds % 60)}',
        textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, color: Colors.white54));
  }
}

class TeamCol extends StatelessWidget {
  final String name, id, crest;
  const TeamCol(this.name, this.id, this.crest, {super.key});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Crest(crest, name),
        const SizedBox(height: 4),
        Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        if (id.isNotEmpty)
          ValueListenableBuilder<int>(
            valueListenable: favTick,
            builder: (_, __, ___) => GestureDetector(
              onTap: () {
                toggleFav(id, name);
                toast(context, isFav(id) ? 'اتشال من المفضلة' : 'هنبعتلك إشعارات $name');
              },
              child: Icon(isFav(id) ? Icons.star : Icons.star_border, size: 18, color: kLight),
            ),
          ),
      ]);
}

class MatchCard extends StatelessWidget {
  final M m;
  const MatchCard(this.m, {super.key});
  String hm(DateTime t) {
    final l = t.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 11, color: Colors.white54);
    const score = TextStyle(fontSize: 22, fontWeight: FontWeight.w900);
    Widget mid;
    if (m.live) {
      mid = Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(color: kLive, borderRadius: BorderRadius.circular(8)),
          child: const Text('مباشر', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ),
        Text('${m.sh} - ${m.sa}', style: score),
        Text(m.minuteText, style: small),
      ]);
    } else if (m.done) {
      mid = Column(mainAxisSize: MainAxisSize.min,
          children: [const Text('انتهت', style: small), Text('${m.sh} - ${m.sa}', style: score)]);
    } else {
      mid = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(hm(m.kickoff), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kLight)),
        Countdown(m.kickoff),
      ]);
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF251B4B), Color(0xFF171230)]),
        border: Border.all(color: Colors.white10),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (m.servers.isEmpty) {
              toast(context, m.done ? 'الماتش انتهى' : 'البث لسه مفيش، ارجع قبل الماتش');
            } else {
              Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(m)));
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(m.league, style: small, overflow: TextOverflow.ellipsis)),
                if (m.channel.isNotEmpty) Text('📺 ${m.channel}', style: small),
              ]),
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: TeamCol(m.home, m.homeId, m.homeCrest)),
                SizedBox(width: 92, child: mid),
                Expanded(child: TeamCol(m.away, m.awayId, m.awayCrest)),
              ]),
              if (m.live)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                        value: m.mm / 90, minHeight: 3, color: kPrimary, backgroundColor: Colors.white10),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class InfoTile extends StatelessWidget {
  final String tag, title, sub;
  final bool green;
  const InfoTile(this.tag, this.title, this.sub, {this.green = false, super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF251B4B), Color(0xFF171230)]),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
                color: green ? Colors.green.withOpacity(.25) : kPrimary.withOpacity(.3),
                borderRadius: BorderRadius.circular(8)),
            child: Text(tag, style: TextStyle(fontSize: 11, color: green ? Colors.greenAccent : kLight)),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5)),
          const SizedBox(height: 4),
          Text(sub, style: const TextStyle(fontSize: 12, color: Colors.white54)),
        ]),
      );
}

// ---------------- Hero ----------------
class HeroVideo extends StatefulWidget {
  final String url;
  const HeroVideo(this.url, {super.key});
  @override
  State<HeroVideo> createState() => _HVState();
}

class _HVState extends State<HeroVideo> {
  VideoPlayerController? c;
  @override
  void initState() {
    super.initState();
    final v = VideoPlayerController.networkUrl(Uri.parse(widget.url),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    c = v;
    v.initialize().then((_) {
      if (!mounted) return;
      v.setLooping(true);
      v.setVolume(0);
      v.play();
      setState(() {});
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = c;
    if (v == null || !v.value.isInitialized) return const SizedBox();
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: v.value.size.width, height: v.value.size.height, child: VideoPlayer(v)),
    );
  }
}

class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('config').doc('app').snapshots(),
        builder: (c, s) {
          final url = (s.data?.data()?['heroUrl'] ?? '').toString();
          return Stack(fit: StackFit.expand, children: [
            Container(
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B1A7A), kBg])),
            ),
            if (url.isNotEmpty)
              HeroVideo(url, key: ValueKey(url))
            else
              Center(child: Padding(padding: const EdgeInsets.only(bottom: 40), child: Image.asset('assets/logo.png', height: 140))),
            Container(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, bg(c)],
                      stops: const [.45, 1])),
            ),
            if (url.isNotEmpty)
              const Positioned(
                  right: 16, bottom: 62, child: Text('🎬 لقطات المباراة', style: TextStyle(fontWeight: FontWeight.w700))),
          ]);
        },
      );
}

// ---------------- Home ----------------
class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int nav = 0, sub = 0;
  static const lgs = [
    ['PL', 'الإنجليزي'], ['PD', 'الإسباني'], ['SA', 'الإيطالي'], ['BL1', 'الألماني'], ['CL', 'أبطال أوروبا']
  ];
  static const items = [['⚽', 'ماتشات'], ['📰', 'أخبار'], ['🔄', 'انتقالات'], ['🏆', 'الترتيب'], ['👤', 'حسابي']];

  List<String>? subs() => nav == 0
      ? ['مباشر', 'اليوم', 'الغد', 'أمس']
      : nav == 2
          ? ['الكل', 'رسمي', 'شائعات']
          : nav == 3
              ? lgs.map((e) => e[1]).toList()
              : null;

  Future<void> openAdmin() async {
    if (kAdminPass.isEmpty) return;
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('لوحة التحكم'),
        content: TextField(controller: t, obscureText: true, decoration: const InputDecoration(hintText: 'كلمة السر')),
        actions: [TextButton(onPressed: () => Navigator.pop(d, t.text == kAdminPass), child: const Text('دخول'))],
      ),
    );
    if (ok == true && mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const Admin()));
  }

  Widget matchesBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('matches').orderBy('kickoff').snapshots(),
        builder: (c, s) {
          if (s.hasError) return msg('في مشكلة في الاتصال');
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          final all = s.data!.docs.map((d) => M(d.id, d.data())).toList();
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          bool day(M m, int off) {
            final k = m.kickoff.toLocal();
            return DateTime(k.year, k.month, k.day) == today.add(Duration(days: off));
          }

          final f = all.where((m) => sub == 0 ? m.live : day(m, sub == 1 ? 0 : (sub == 2 ? 1 : -1))).toList();
          if (f.isEmpty) return msg('مفيش ماتشات هنا دلوقتي');
          return Column(children: [for (final m in f) MatchCard(m)]);
        },
      );

  Widget newsBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('news').orderBy('ts', descending: true).limit(30).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          if (s.data!.docs.isEmpty) return msg('لسه مفيش أخبار');
          return Column(children: [
            for (final d in s.data!.docs)
              InfoTile(_s(d.data(), 'cat'), _s(d.data(), 'title'), ago(d.data()['ts'] as Timestamp?))
          ]);
        },
      );

  Widget transfersBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('transfers').orderBy('ts', descending: true).limit(30).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          final f = s.data!.docs.where((d) => sub == 0 || _s(d.data(), 'status') == (sub == 1 ? 'رسمي' : 'شائعات')).toList();
          if (f.isEmpty) return msg('لسه مفيش انتقالات');
          return Column(children: [
            for (final d in f)
              InfoTile(_s(d.data(), 'status'), _s(d.data(), 'player'),
                  'من ${_s(d.data(), 'from')} ← إلى ${_s(d.data(), 'to')}',
                  green: _s(d.data(), 'status') == 'رسمي')
          ]);
        },
      );

  Widget body() {
    switch (nav) {
      case 0:
        return matchesBody();
      case 1:
        return newsBody();
      case 2:
        return transfersBody();
      case 3:
        return Standings(lgs[sub][0]);
      default:
        return const Account();
    }
  }

  Widget navBar(Color b) => Container(
        padding: EdgeInsets.fromLTRB(10, 34, 10, 8 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [b, b, b.withOpacity(0)], stops: const [0, .5, 1]),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          for (var i = 0; i < items.length; i++)
            GestureDetector(
              onTap: () => setState(() {
                nav = i;
                sub = 0;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: i == nav ? kPrimary.withOpacity(.35) : null,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: i == nav ? [BoxShadow(color: kPrimary.withOpacity(.5), blurRadius: 18)] : null,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(items[i][0], style: const TextStyle(fontSize: 22)),
                  Text(items[i][1], style: TextStyle(fontSize: 11, color: i == nav ? Colors.white : Colors.white54)),
                ]),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final b = bg(context);
    final s = subs();
    return Scaffold(
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: b,
            centerTitle: true,
            expandedHeight: nav == 0 ? 250 : null,
            flexibleSpace: nav == 0 ? const FlexibleSpaceBar(background: HeroBanner(), collapseMode: CollapseMode.parallax) : null,
            title: GestureDetector(
              onLongPress: openAdmin,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/logo.png', height: 34),
                const SizedBox(width: 8),
                Text('ضربة البداية', style: GoogleFonts.tajawal(fontWeight: FontWeight.w900, fontSize: 20)),
              ]),
            ),
            bottom: s == null
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(52),
                    child: FadeChips(s, sub, (i) => setState(() => sub = i))),
          ),
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 6), child: body())),
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(bottom: 100), child: Credit())),
        ]),
        Positioned(left: 0, right: 0, bottom: 0, child: navBar(b)),
      ]),
    );
  }
}

class Standings extends StatelessWidget {
  final String code;
  const Standings(this.code, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('standings').doc(code).snapshots(),
        builder: (c, s) {
          final d = s.data?.data();
          if (d == null) return msg('الترتيب لسه مش متاح');
          const h = TextStyle(fontSize: 12, color: Colors.white54);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(children: [
              const Row(children: [
                SizedBox(width: 28, child: Text('#', style: h)),
                Expanded(child: Text('الفريق', style: h)),
                SizedBox(width: 34, child: Text('لعب', style: h)),
                SizedBox(width: 34, child: Text('فرق', style: h)),
                SizedBox(width: 34, child: Text('نقاط', style: h)),
              ]),
              for (final r in _l(d['table']))
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
                  child: Row(children: [
                    SizedBox(width: 28, child: Text('${r['pos']}')),
                    Crest(_s(r, 'crest'), _s(r, 'team'), s: 22),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_s(r, 'team'), overflow: TextOverflow.ellipsis)),
                    SizedBox(width: 34, child: Text('${r['played']}')),
                    SizedBox(width: 34, child: Text('${r['gd']}', textDirection: TextDirection.ltr)),
                    SizedBox(width: 34, child: Text('${r['pts']}', style: const TextStyle(fontWeight: FontWeight.w900))),
                  ]),
                ),
            ]),
          );
        },
      );
}

class Account extends StatefulWidget {
  const Account({super.key});
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  @override
  Widget build(BuildContext context) {
    final favs = prefs.getStringList('favs') ?? [];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(
          value: prefs.getBool('onlyFav') ?? false,
          title: const Text('إشعارات الأهداف لفرقي المفضلة بس'),
          subtitle: const Text('لو مقفولة هتوصلك أهداف كل الماتشات'),
          onChanged: (v) async {
            await prefs.setBool('onlyFav', v);
            await syncTopics();
            setState(() {});
          },
        ),
        SwitchListTile(
          value: oled.value,
          title: const Text('وضع OLED الأسود'),
          subtitle: const Text('أسود كامل، يوفر البطارية'),
          onChanged: (v) async {
            await prefs.setBool('oled', v);
            oled.value = v;
            setState(() {});
          },
        ),
        const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text('فرقي المفضلة', style: TextStyle(color: kLight, fontWeight: FontWeight.w700))),
        if (favs.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('دوس على النجمة تحت أي فريق في الماتشات', style: TextStyle(color: Colors.white54)))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, children: [
              for (final f in favs)
                InputChip(
                  label: Text(f.contains(':') ? f.split(':').sublist(1).join(':') : f),
                  onDeleted: () async {
                    await toggleFav(f.split(':').first, '');
                    setState(() {});
                  },
                ),
            ]),
          ),
        const SizedBox(height: 12),
        ListTile(
          leading: const Icon(Icons.ios_share, color: kLight),
          title: const Text('شارك التطبيق مع أصحابك'),
          onTap: () => Share.share('جرّب تطبيق ضربة البداية لمتابعة الماتشات والأهداف لحظة بلحظة ⚽'),
        ),
        const ListTile(
          leading: Icon(Icons.login, color: Colors.white38),
          title: Text('تسجيل الدخول بجوجل (قريبًا)'),
          subtitle: Text('للتوقعات وترتيب أصحابك'),
        ),
      ]),
    );
  }
}

// ---------------- Player ----------------
class PlayerScreen extends StatefulWidget {
  final M m;
  const PlayerScreen(this.m, {super.key});
  @override
  State<PlayerScreen> createState() => _PS();
}

class _PS extends State<PlayerScreen> {
  VideoPlayerController? vc;
  ChewieController? cc;
  int idx = 0, gen = 0, tab = 0, sl = 0;
  bool err = false;
  Timer? st;
  String? pick;
  late List<Map<String, dynamic>> servers = widget.m.servers;
  static const sls = [0, 30, 60, 90];

  @override
  void initState() {
    super.initState();
    pick = prefs.getString('pk_${widget.m.id}');
    WidgetsBinding.instance.addPostFrameCallback((_) => load(0));
  }

  Future<void> load(int i) async {
    if (i >= servers.length || !mounted) return;
    final g = ++gen;
    final oc = cc, ov = vc;
    setState(() {
      idx = i;
      err = false;
      cc = null;
      vc = null;
    });
    oc?.dispose();
    await ov?.dispose();
    final c = VideoPlayerController.networkUrl(Uri.parse(_s(servers[i], 'url')));
    vc = c;
    try {
      await c.initialize();
      if (!mounted || g != gen) {
        await c.dispose();
        return;
      }
      c.addListener(() {
        if (c.value.hasError && mounted && g == gen) failover();
      });
      final ar = c.value.aspectRatio > 0 ? c.value.aspectRatio : 16 / 9;
      setState(() => cc = ChewieController(videoPlayerController: c, autoPlay: true, isLive: true, aspectRatio: ar));
    } catch (_) {
      if (mounted && g == gen) failover();
    }
  }

  void failover() {
    final n = idx + 1;
    if (n < servers.length) {
      toast(context, 'السيرفر وقع، حوّلنا لسيرفر ${n + 1}');
      load(n);
    } else {
      gen++;
      setState(() => err = true);
    }
  }

  void cycleSleep() {
    sl = (sl + 1) % sls.length;
    st?.cancel();
    st = null;
    if (sls[sl] > 0) {
      st = Timer(Duration(minutes: sls[sl]), () {
        if (mounted) Navigator.pop(context);
      });
    }
    setState(() {});
    toast(context, sls[sl] == 0 ? 'مؤقت النوم اتقفل' : 'هيقفل البث بعد ${sls[sl]} دقيقة');
  }

  Future<void> doPick(String k) async {
    await prefs.setString('pk_${widget.m.id}', k);
    setState(() => pick = k);
    col('matches').doc(widget.m.id).update({'pred.$k': FieldValue.increment(1)}).catchError((_) {});
  }

  @override
  void dispose() {
    gen++;
    st?.cancel();
    cc?.dispose();
    vc?.dispose();
    super.dispose();
  }

  String ic(String t) => t == 'goal' ? '⚽' : (t == 'card' ? '🟨' : '🔄');

  Widget tabBody(M m) {
    if (tab == 0) {
      if (m.events.isEmpty) return msg('المجريات هتظهر هنا مع تقدم الماتش');
      return Column(children: [
        for (final e in m.events.reversed)
          ListTile(
            dense: true,
            tileColor: e['type'] == 'goal' ? kPrimary.withOpacity(.14) : null,
            leading: SizedBox(
                width: 44, child: Text('${e['min']}′', style: const TextStyle(color: kLight, fontWeight: FontWeight.w700))),
            title: Text('${ic(_s(e, 'type'))} ${_s(e, 'text')}'),
          ),
      ]);
    }
    if (tab == 1) {
      final goals = m.events.where((e) => e['type'] == 'goal').length;
      final cards = m.events.where((e) => e['type'] == 'card').length;
      final subs = m.events.where((e) => e['type'] == 'sub').length;
      return Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(colors: [Color(0xFF2A1458), Color(0xFF1B1535)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('⚡ فاتك إيه؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('النتيجة دلوقتي: ${m.sh} - ${m.sa}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('⚽ $goals أهداف'),
          Text('🟨 $cards إنذارات وطرد'),
          Text('🔄 $subs تبديلات'),
        ]),
      );
    }
    final tot = ['h', 'x', 'a'].fold<int>(0, (a, k) => a + ((m.pred[k] as num?)?.toInt() ?? 0));
    Widget b(String k, String t) {
      final n = (m.pred[k] as num?)?.toInt() ?? 0;
      final p = tot == 0 ? 0 : (n * 100 / tot).round();
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: pick == k ? kPrimary : null,
              disabledBackgroundColor: pick == k ? kPrimary : null,
              disabledForegroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: pick != null ? null : () => doPick(k),
            child: Column(children: [
              Text(t, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (pick != null) Text('$p%', style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(children: [
        const Text('مين هيكسب؟ شوف توقع الجمهور بعد ما توقّع', style: TextStyle(color: Colors.white54, fontSize: 12)),
        Row(children: [b('h', m.home), b('x', 'تعادل'), b('a', m.away)]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('matches').doc(widget.m.id).snapshots(),
        builder: (ctx, s) {
          final m = (s.hasData && s.data!.exists) ? M(widget.m.id, s.data!.data()!) : widget.m;
          servers = m.servers;
          return Scaffold(
            appBar: AppBar(
              title: Text('${m.home} × ${m.away}', style: const TextStyle(fontSize: 16)),
              actions: [
                IconButton(
                    icon: const Icon(Icons.ios_share),
                    onPressed: () => Share.share('تابع ${m.home} × ${m.away} على ضربة البداية ⚽')),
                IconButton(icon: Icon(st != null ? Icons.bedtime : Icons.bedtime_outlined), onPressed: cycleSleep),
              ],
            ),
            body: Column(children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  color: Colors.black,
                  child: err
                      ? const Center(child: Text('السيرفرات مش شغالة دلوقتي، جرّب بعد شوية'))
                      : cc == null
                          ? const Center(child: CircularProgressIndicator())
                          : Chewie(controller: cc!),
                ),
              ),
              Expanded(
                child: ListView(children: [
                  if (m.channel.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
                      child: Text('📺 الماتش بيتذاع على: ${m.channel}', style: const TextStyle(fontSize: 13)),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(spacing: 8, children: [
                      for (var i = 0; i < servers.length; i++)
                        ChoiceChip(
                          label: Text(_s(servers[i], 'name').isEmpty ? 'سيرفر ${i + 1}' : _s(servers[i], 'name')),
                          selected: i == idx,
                          selectedColor: kPrimary,
                          onSelected: (_) => load(i),
                        ),
                    ]),
                  ),
                  FadeChips(const ['مجريات المباراة', 'فاتك إيه؟', 'توقّع'], tab, (i) => setState(() => tab = i)),
                  tabBody(m),
                  const Credit(),
                ]),
              ),
            ]),
          );
        },
      );
}

// ---------------- Admin ----------------
Future<List<String>?> ask(BuildContext c, String title, List<String> hints) async {
  final cs = hints.map((_) => TextEditingController()).toList();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < hints.length; i++)
            TextField(controller: cs[i], decoration: InputDecoration(hintText: hints[i])),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ'))],
    ),
  );
  return ok == true ? cs.map((e) => e.text.trim()).toList() : null;
}

class Admin extends StatelessWidget {
  const Admin({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('لوحة التحكم')),
        body: ListView(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ActionChip(
                  label: const Text('ماتش تجريبي'),
                  onPressed: () async {
                    final r = await ask(context, 'ماتش تجريبي', ['الفريق الأول', 'الفريق التاني', 'رابط m3u8 (اختياري)']);
                    if (r == null) return;
                    await col('matches').add({
                      'home': r[0], 'away': r[1], 'league': 'تجريبي', 'kickoff': Timestamp.now(),
                      'status': 'IN_PLAY', 'sh': 0, 'sa': 0,
                      'servers': r[2].isEmpty ? [] : [{'name': 'سيرفر 1', 'url': r[2]}],
                    });
                  }),
              ActionChip(
                  label: const Text('📰 خبر'),
                  onPressed: () async {
                    final r = await ask(context, 'إضافة خبر', ['العنوان', 'التصنيف (محلي / عالمي)']);
                    if (r == null || r[0].isEmpty) return;
                    await col('news').add({'title': r[0], 'cat': r[1].isEmpty ? 'عام' : r[1], 'ts': Timestamp.now()});
                  }),
              ActionChip(
                  label: const Text('🔄 انتقال'),
                  onPressed: () async {
                    final r = await ask(context, 'إضافة انتقال', ['اللاعب', 'من', 'إلى', 'الحالة (رسمي / شائعات)']);
                    if (r == null || r[0].isEmpty) return;
                    await col('transfers').add({'player': r[0], 'from': r[1], 'to': r[2], 'status': r[3], 'ts': Timestamp.now()});
                  }),
              ActionChip(
                  label: const Text('🎬 فيديو الرئيسية'),
                  onPressed: () async {
                    final r = await ask(context, 'فيديو الصفحة الرئيسية', ['رابط الفيديو (mp4 أو m3u8)، فاضي = شعار']);
                    if (r == null) return;
                    await col('config').doc('app').set({'heroUrl': r[0]}, SetOptions(merge: true));
                  }),
            ]),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: col('matches').orderBy('kickoff').snapshots(),
            builder: (c, s) {
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              return Column(children: [
                for (final d in s.data!.docs)
                  ListTile(
                    title: Text('${d.data()['home']} × ${d.data()['away']}'),
                    subtitle: Text('${_l(d.data()['servers']).length} سيرفر · ${_s(d.data(), 'channel')}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.add_link, color: kLight),
                        onPressed: () async {
                          final r = await ask(c, 'إضافة سيرفر', ['الاسم (سيرفر 2)', 'رابط m3u8']);
                          if (r == null || r[1].isEmpty) return;
                          await d.reference.update({
                            'servers': FieldValue.arrayUnion([{'name': r[0].isEmpty ? 'سيرفر' : r[0], 'url': r[1]}])
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.tv),
                        onPressed: () async {
                          final r = await ask(c, 'القناة الناقلة', ['اسم القناة']);
                          if (r != null) await d.reference.update({'channel': r[0]});
                        },
                      ),
                      IconButton(icon: const Icon(Icons.link_off), onPressed: () => d.reference.update({'servers': []})),
                      IconButton(icon: const Icon(Icons.delete, color: kLive), onPressed: () => d.reference.delete()),
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      );
}
