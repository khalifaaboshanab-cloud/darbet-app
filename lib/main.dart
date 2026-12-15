import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

const kPrimary = Color(0xFF7C3AED);
const kLight = Color(0xFFA78BFA);
const kBg = Color(0xFF0F0B1E);
const kLive = Color(0xFFEF4444);
const kGold = Color(0xFFFFC83D);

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
    await m.subscribeToTopic('all');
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

final brandName = ValueNotifier<String>('ضربة البداية');
final brandLogo = ValueNotifier<String>('');
final _seenSp = <String>{};

String _day() {
  final n = DateTime.now();
  return '${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}';
}

Future<void> track() async {
  try {
    final saved = prefs.getString('did');
    final first = saved == null;
    final r = Random.secure();
    final String id = saved ?? List.generate(20, (_) => r.nextInt(16).toRadixString(16)).join();
    if (first) await prefs.setString('did', id);
    var notif = false;
    try {
      final st = await FirebaseMessaging.instance.getNotificationSettings();
      notif = st.authorizationStatus == AuthorizationStatus.authorized;
    } catch (_) {}
    final now = Timestamp.now();
    await col('devices').doc(id).set({
      if (first) 'first': now,
      if (first) 'platform': Platform.isIOS ? 'ios' : 'android',
      'last': now,
      'opens': FieldValue.increment(1),
      'notif': notif,
      'v': '1.1',
    }, SetOptions(merge: true));
    await col('stats').doc(_day()).set({
      'd': _day(),
      'opens': FieldValue.increment(1),
      if (first) 'newDevices': FieldValue.increment(1),
    }, SetOptions(merge: true));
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
  track();
  col('config').doc('app').snapshots().listen((s) {
    final d = s.data() ?? {};
    final n = (d['brandName'] ?? '').toString();
    brandName.value = n.isEmpty ? 'ضربة البداية' : n;
    brandLogo.value = (d['brandLogo'] ?? '').toString();
  }, onError: (_) {});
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
  final String id, home, away, homeId, awayId, homeCrest, awayCrest, league, status, channel, summary, note;
  final int sh, sa;
  final bool pin;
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
        summary = _s(d, 'summary'),
        note = _s(d, 'note'),
        pin = d['pin'] == true,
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
          ? SvgCached(url, fb())
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              placeholder: (_, __) => fb(),
              errorWidget: (_, __, ___) => fb()),
    );
  }
}

class SvgCached extends StatefulWidget {
  final String url;
  final Widget fb;
  const SvgCached(this.url, this.fb, {super.key});
  @override
  State<SvgCached> createState() => _SvgCachedState();
}

class _SvgCachedState extends State<SvgCached> {
  late final Future<File> f = DefaultCacheManager().getSingleFile(widget.url);
  @override
  Widget build(BuildContext context) => FutureBuilder<File>(
      future: f,
      builder: (c, s) => s.hasData ? SvgPicture.file(s.data!, fit: BoxFit.contain) : widget.fb);
}

class FadeChips extends StatelessWidget {
  final List<String> items;
  final int sel;
  final ValueChanged<int> onTap;
  final bool gold;
  const FadeChips(this.items, this.sel, this.onTap, {this.gold = false, super.key});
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
                  gradient: i == sel && !gold ? const LinearGradient(colors: [kPrimary, Color(0xFFA855F7)]) : null,
                  color: i == sel ? (gold ? kGold : null) : Colors.white10,
                ),
                child: Text(items[i],
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: i == sel ? (gold ? const Color(0xFF1A1200) : Colors.white) : Colors.white60)),
              ),
            ),
          ),
        ),
      );
}

class Countdown extends StatefulWidget {
  final DateTime to;
  final bool big;
  const Countdown(this.to, {this.big = false, super.key});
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
    final st = widget.big
        ? const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: kGold, letterSpacing: 1)
        : const TextStyle(fontSize: 11, color: Colors.white54);
    final d = widget.to.difference(DateTime.now());
    if (d.isNegative) return Text('على وشك', style: st.copyWith(fontSize: widget.big ? 20 : 11));
    String p(int n) => n.toString().padLeft(2, '0');
    if (!widget.big && d.inHours >= 24) return Text('بعد ${d.inDays} يوم', style: st);
    final hh = widget.big ? d.inHours % 24 : d.inHours;
    final days = widget.big && d.inDays > 0 ? '${d.inDays} يوم  ' : '';
    return Text('$days${p(hh)}:${p(d.inMinutes % 60)}:${p(d.inSeconds % 60)}',
        textDirection: TextDirection.ltr, style: st);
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

class NextCard extends StatelessWidget {
  final M m;
  const NextCard(this.m, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
              begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF4C1FB8), Color(0xFF1D1247)]),
          border: Border.all(color: const Color(0xFF6D4BE0)),
          boxShadow: [BoxShadow(color: kPrimary.withOpacity(.25), blurRadius: 24)],
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(children: [
          Positioned(
              left: -40,
              bottom: -70,
              child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white12, width: 2)))),
          Positioned(left: 0, right: 0, bottom: 44, child: Container(height: 2, color: Colors.white10)),
          Column(children: [
          Text('الماتش الجاي - ${m.league}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: TeamCol(m.home, m.homeId, m.homeCrest)),
            const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('ضد', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700))),
            Expanded(child: TeamCol(m.away, m.awayId, m.awayCrest)),
          ]),
          const SizedBox(height: 10),
          Countdown(m.kickoff, big: true),
          const SizedBox(height: 2),
          const Text('فاضل على بداية الماتش', style: TextStyle(fontSize: 12, color: Colors.white60)),
          ]),
        ]),
      );
}

class PulseDot extends StatefulWidget {
  const PulseDot({super.key});
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: .25, end: 1).animate(c),
        child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: kLive, shape: BoxShape.circle)),
      );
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
        const Row(mainAxisSize: MainAxisSize.min, children: [
          PulseDot(),
          SizedBox(width: 5),
          Text('مباشر', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: kLive)),
        ]),
        Text('${m.sh} - ${m.sa}', style: score),
        Text(m.minuteText, style: small),
      ]);
    } else if (m.done) {
      mid = Column(mainAxisSize: MainAxisSize.min,
          children: [const Text('انتهت', style: small), Text('${m.sh} - ${m.sa}', style: score)]);
    } else {
      final k = m.kickoff.toLocal(), nw = DateTime.now();
      final sameDay = k.year == nw.year && k.month == nw.month && k.day == nw.day;
      mid = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(hm(m.kickoff), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kLight)),
        if (!sameDay) Text('${k.day}/${k.month}', style: small),
        Countdown(m.kickoff),
      ]);
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF251B4B), Color(0xFF171230)]),
        border: Border.all(color: m.pin ? kGold.withOpacity(.6) : Colors.white10),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (m.servers.isEmpty && !m.done) {
              toast(context, 'البث لسه مفيش، ارجع قبل الماتش');
            } else {
              Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(m)));
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(children: [
              Row(children: [
                if (m.pin) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.push_pin_rounded, size: 13, color: kGold)),
                Expanded(child: Text(m.league, style: small, overflow: TextOverflow.ellipsis)),
                if (m.channel.isNotEmpty)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.live_tv_rounded, size: 13, color: Colors.white54),
                    const SizedBox(width: 4),
                    Text(m.channel, style: small),
                  ]),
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
              if (m.done && m.summary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(m.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.white54, height: 1.5)),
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
  final VoidCallback? onTap;
  const InfoTile(this.tag, this.title, this.sub, {this.green = false, this.onTap, super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
        width: double.infinity,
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
      ));
}

void showInfo(BuildContext c, String tag, String title, String sub, String link, String body) =>
    showModalBottomSheet(
      context: c,
      backgroundColor: const Color(0xFF1A1433),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: kPrimary.withOpacity(.3), borderRadius: BorderRadius.circular(8)),
                child: Text(tag, style: const TextStyle(fontSize: 12, color: kLight)),
              ),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.7)),
              const SizedBox(height: 6),
              Text(sub, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              if (body.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 14), child: Text(body, style: const TextStyle(height: 1.8))),
              const SizedBox(height: 18),
              if (link.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('افتح الخبر الكامل'),
                    onPressed: () async {
                      var ok = false;
                      try {
                        ok = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
                      } catch (_) {}
                      if (!ok) {
                        Clipboard.setData(ClipboardData(text: link));
                        if (c.mounted) toast(c, 'مقدرتش أفتح الرابط، اتنسخ');
                      }
                    },
                  ),
                ),
            ]),
          ),
        ),
      ),
    );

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
          final off = (s.data?.data()?['heroMode'] ?? 'manual') == 'off';
          final url = off ? '' : (s.data?.data()?['heroUrl'] ?? '').toString();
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
                  right: 16,
                  bottom: 62,
                  child: Row(children: [
                    Icon(Icons.play_circle_fill_rounded, size: 18, color: kGold),
                    SizedBox(width: 6),
                    Text('لقطات المباراة', style: TextStyle(fontWeight: FontWeight.w700)),
                  ])),
          ]);
        },
      );
}

class CfgBanner extends StatelessWidget {
  const CfgBanner({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('config').doc('app').snapshots(),
        builder: (c, s) {
          final d = s.data?.data() ?? {};
          final t = _s(d, 'bannerText'), u = _s(d, 'bannerUrl');
          if (t.isEmpty) return const SizedBox();
          return GestureDetector(
            onTap: () {
              if (u.isNotEmpty) {
                Clipboard.setData(ClipboardData(text: u));
                toast(c, 'اتنسخ الرابط، افتحه في المتصفح');
              }
            },
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(colors: [kPrimary, Color(0xFFA855F7)])),
              child: Row(children: [
                const Icon(Icons.campaign_rounded, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5))),
              ]),
            ),
          );
        },
      );
}

// ---------------- Sponsors ----------------
class SponsorStrip extends StatefulWidget {
  const SponsorStrip({super.key});
  @override
  State<SponsorStrip> createState() => _SponsorState();
}

class _SponsorState extends State<SponsorStrip> {
  final pc = PageController();
  Timer? t;
  int n = 0, cur = 0;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (n > 1 && pc.hasClients) {
        pc.animateToPage((cur + 1) % n, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    t?.cancel();
    pc.dispose();
    super.dispose();
  }

  void seen(String id) {
    if (_seenSp.add(id)) {
      col('sponsors').doc(id).update({'imp': FieldValue.increment(1)}).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('sponsors').where('active', isEqualTo: true).snapshots(),
        builder: (c, s) {
          final docs = s.data?.docs ?? [];
          n = docs.length;
          if (docs.isEmpty) return const SizedBox();
          if (cur >= docs.length) cur = 0;
          WidgetsBinding.instance.addPostFrameCallback((_) => seen(docs[cur].id));
          return Column(children: [
            SizedBox(
              height: 100,
              child: PageView.builder(
                controller: pc,
                itemCount: docs.length,
                onPageChanged: (i) {
                  cur = i;
                  seen(docs[i].id);
                  setState(() {});
                },
                itemBuilder: (_, i) {
                  final d = docs[i].data();
                  final img = _s(d, 'imageUrl'), link = _s(d, 'link');
                  return GestureDetector(
                    onTap: () {
                      col('sponsors').doc(docs[i].id).update({'clk': FieldValue.increment(1)}).catchError((_) {});
                      if (link.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: link));
                        toast(context, 'اتنسخ رابط الراعي');
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      clipBehavior: Clip.hardEdge,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(colors: [Color(0xFF251B4B), Color(0xFF171230)]),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Stack(fit: StackFit.expand, children: [
                        if (img.isNotEmpty)
                          CachedNetworkImage(
                              imageUrl: img,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Center(child: Text(_s(d, 'title'))))
                        else
                          Center(child: Text(_s(d, 'title'), style: const TextStyle(fontWeight: FontWeight.w800))),
                        Positioned(
                          left: 8,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                            child: const Text('إعلان', style: TextStyle(fontSize: 10, color: Colors.white70)),
                          ),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
            if (docs.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < docs.length; i++)
                    Container(
                      width: i == cur ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                          color: i == cur ? kGold : Colors.white24, borderRadius: BorderRadius.circular(3)),
                    ),
                ]),
              ),
          ]);
        },
      );
}

// ---------------- Home ----------------
class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('config').doc('app').snapshots(),
        builder: (c, s) {
          final t = _s(s.data?.data() ?? {}, 'maintenance');
          if (t.isEmpty) return const HomeMain();
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/logo.png', height: 120),
                  const SizedBox(height: 20),
                  const Text('التطبيق في صيانة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.7)),
                ]),
              ),
            ),
          );
        },
      );
}

class HomeMain extends StatefulWidget {
  const HomeMain({super.key});
  @override
  State<HomeMain> createState() => _HomeState();
}

class _HomeState extends State<HomeMain> {
  int nav = 0, sub = 1, lgSel = 0;
  StreamSubscription? goalSub;
  final lastTotal = <String, int>{};
  bool firstSnap = true;

  @override
  void initState() {
    super.initState();
    goalSub = col('matches').snapshots().listen((s) {
      for (final d in s.docs) {
        final m = M(d.id, d.data());
        final tot = m.sh + m.sa;
        final prev = lastTotal[m.id];
        lastTotal[m.id] = tot;
        final wanted = !(prefs.getBool('onlyFav') ?? false) || isFav(m.homeId) || isFav(m.awayId);
        if (!firstSnap && prev != null && m.live && tot > prev && wanted && mounted) showGoal(context, m);
      }
      firstSnap = false;
    });
  }

  @override
  void dispose() {
    goalSub?.cancel();
    super.dispose();
  }

  static const items = [
    (Icons.sports_soccer_rounded, 'ماتشات'),
    (Icons.newspaper_rounded, 'أخبار'),
    (Icons.swap_horiz_rounded, 'انتقالات'),
    (Icons.emoji_events_rounded, 'الترتيب'),
    (Icons.person_rounded, 'حسابي'),
  ];

  List<String>? subs() => nav == 0 ? ['مباشر', 'اليوم', 'الغد', 'القادمة', 'أمس'] : nav == 2 ? ['الكل', 'رسمي', 'شائعات'] : null;

  Widget matchesBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('matches').orderBy('kickoff').snapshots(),
        builder: (c, s) {
          if (s.hasError) return msg('في مشكلة في الاتصال');
          if (!s.hasData) return const Skeleton();
          final all = s.data!.docs.map((d) => M(d.id, d.data())).toList();
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          bool day(M m, int off) {
            final k = m.kickoff.toLocal();
            return DateTime(k.year, k.month, k.day) == today.add(Duration(days: off));
          }

          final next = all.where((m) => !m.live && !m.done && m.kickoff.isAfter(now)).toList()
            ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
          final leagues = <String>{for (final m in all) if (m.league.isNotEmpty) m.league}.toList();
          final chips = ['الكل', 'فرقي', ...leagues];
          final ls = lgSel < chips.length ? lgSel : 0;
          bool inTab(M m) {
            if (sub == 0) return m.live;
            if (sub == 1) return m.live || day(m, 0);
            if (sub == 2) return day(m, 1);
            if (sub == 3) {
              return !m.live && !m.done && !m.kickoff.toLocal().isBefore(today.add(const Duration(days: 2)));
            }
            return day(m, -1);
          }

          var f = all.where(inTab).toList();
          if (ls == 1) {
            f = f.where((m) => isFav(m.homeId) || isFav(m.awayId)).toList();
          } else if (ls > 1) {
            f = f.where((m) => m.league == chips[ls]).toList();
          }
          f.sort((a, b) {
            if (a.pin != b.pin) return a.pin ? -1 : 1;
            return a.kickoff.compareTo(b.kickoff);
          });
          final liveL = f.where((m) => m.live).toList();
          final restL = f.where((m) => !m.live).toList();
          Widget head(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))));
          final restTitle = sub == 2 ? 'الغد' : (sub == 3 ? 'ماتشات قادمة' : (sub == 4 ? 'أمس' : 'النهارده'));
          return Column(children: [
            if (next.isNotEmpty && sub != 4) NextCard(next.first),
            FadeChips(chips, ls, (i) => setState(() => lgSel = i), gold: true),
            if (f.isEmpty) msg(sub == 1 && next.isNotEmpty ? 'مفيش ماتشات النهارده، شوف تبويب القادمة' : 'مفيش ماتشات هنا دلوقتي'),
            if (liveL.isNotEmpty) head('مباشر دلوقتي'),
            for (final m in liveL) MatchCard(m),
            if (restL.isNotEmpty && sub != 0) head(restTitle),
            if (sub != 0) for (final m in restL) MatchCard(m),
          ]);
        },
      );

  Widget newsTile(BuildContext c, Map<String, dynamic> d, String tag, String title, String sub, {bool green = false}) =>
      InfoTile(tag, title, sub,
          green: green, onTap: () => showInfo(c, tag, title, sub, _s(d, 'link'), _s(d, 'body')));

  Widget newsBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('news').orderBy('ts', descending: true).limit(30).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Skeleton();
          if (s.data!.docs.isEmpty) return msg('لسه مفيش أخبار');
          return Column(children: [
            for (final d in s.data!.docs)
              newsTile(c, d.data(), _s(d.data(), 'cat'), _s(d.data(), 'title'),
                  [if (_s(d.data(), 'src').isNotEmpty) _s(d.data(), 'src'), ago(d.data()['ts'] as Timestamp?)].join(' · '))
          ]);
        },
      );

  Widget transfersBody() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: col('transfers').orderBy('ts', descending: true).limit(30).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Skeleton();
          final f = s.data!.docs.where((d) => sub == 0 || _s(d.data(), 'status') == (sub == 1 ? 'رسمي' : 'شائعات')).toList();
          if (f.isEmpty) return msg('لسه مفيش انتقالات');
          return Column(children: [
            for (final d in f)
              newsTile(c, d.data(), _s(d.data(), 'status'), _s(d.data(), 'player'),
                  _s(d.data(), 'from').isEmpty && _s(d.data(), 'to').isEmpty
                      ? [if (_s(d.data(), 'src').isNotEmpty) _s(d.data(), 'src'), ago(d.data()['ts'] as Timestamp?)].join(' · ')
                      : 'من ${_s(d.data(), 'from')} ← إلى ${_s(d.data(), 'to')}',
                  green: _s(d.data(), 'status') == 'رسمي')
          ]);
        },
      );

  Widget body() {
    switch (nav) {
      case 0:
        return Column(children: [const CfgBanner(), const SponsorStrip(), matchesBody()]);
      case 1:
        return newsBody();
      case 2:
        return transfersBody();
      case 3:
        return const Leagues();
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
                sub = i == 0 ? 1 : 0;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: i == nav ? kGold.withOpacity(.12) : null,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: i == nav ? [BoxShadow(color: kGold.withOpacity(.25), blurRadius: 16)] : null,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedScale(
                    scale: i == nav ? 1.2 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(items[i].$1, size: 26, color: i == nav ? kGold : Colors.white54),
                  ),
                  const SizedBox(height: 2),
                  Text(items[i].$2,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: i == nav ? FontWeight.w700 : FontWeight.w400,
                          color: i == nav ? kGold : Colors.white54)),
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
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: PitchPainter(b != Colors.black)))),
        CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: b,
            centerTitle: true,
            expandedHeight: nav == 0 ? 250 : null,
            flexibleSpace: nav == 0 ? const FlexibleSpaceBar(background: HeroBanner(), collapseMode: CollapseMode.parallax) : null,
            title: GestureDetector(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ValueListenableBuilder<String>(
                  valueListenable: brandLogo,
                  builder: (_, u, __) => u.isEmpty
                      ? Image.asset('assets/logo.png', height: 34)
                      : CachedNetworkImage(
                          imageUrl: u,
                          height: 34,
                          errorWidget: (_, __, ___) => Image.asset('assets/logo.png', height: 34)),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<String>(
                  valueListenable: brandName,
                  builder: (_, n, __) => Text(n, style: GoogleFonts.tajawal(fontWeight: FontWeight.w900, fontSize: 20)),
                ),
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

class PitchPainter extends CustomPainter {
  final bool on;
  PitchPainter(this.on);
  @override
  void paint(Canvas canvas, Size size) {
    if (!on) return;
    final r = Offset.zero & size;
    canvas.drawRect(
        r,
        Paint()
          ..shader = const RadialGradient(
                  center: Alignment(0, -1), radius: 1.0, colors: [Color(0x553B1D8F), Colors.transparent])
              .createShader(r));
    final p = Paint()..color = const Color(0x08FFFFFF);
    for (double x = 0; x < size.width; x += 76) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 38, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant PitchPainter o) => o.on != on;
}

class LeagueLogo extends StatelessWidget {
  final String code;
  const LeagueLogo(this.code, {super.key});
  @override
  Widget build(BuildContext context) {
    if (code == 'EGY') return const Center(child: Text('🇪🇬', style: TextStyle(fontSize: 28)));
    if (code == 'TUR') return const Center(child: Text('🇹🇷', style: TextStyle(fontSize: 28)));
    const icon = Icon(Icons.emoji_events_rounded, color: kPrimary, size: 28);
    return SizedBox(
      width: 34,
      height: 34,
      child: CachedNetworkImage(
          imageUrl: 'https://crests.football-data.org/$code.png',
          fit: BoxFit.contain,
          placeholder: (_, __) => icon,
          errorWidget: (_, __, ___) => icon),
    );
  }
}

class Leagues extends StatelessWidget {
  const Leagues({super.key});
  static const L = [
    ('EGY', 'الدوري المصري الممتاز', 'مصر'),
    ('TUR', 'الدوري التركي', 'تركيا'),
    ('PL', 'الدوري الإنجليزي الممتاز', 'إنجلترا'),
    ('PD', 'الدوري الإسباني', 'إسبانيا'),
    ('SA', 'الدوري الإيطالي', 'إيطاليا'),
    ('BL1', 'الدوري الألماني', 'ألمانيا'),
    ('CL', 'دوري أبطال أوروبا', 'أوروبا'),
  ];
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final l in L)
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(colors: [Color(0xFF251B4B), Color(0xFF171230)]),
              border: Border.all(color: Colors.white10),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                iconColor: kGold,
                collapsedIconColor: Colors.white54,
                leading: Container(
                  width: 46,
                  height: 46,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: LeagueLogo(l.$1),
                ),
                title: Text(l.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(l.$3, style: const TextStyle(fontSize: 12, color: Colors.white54)),
                children: [Standings(l.$1)],
              ),
            ),
          ),
      ]);
}

class Standings extends StatelessWidget {
  final String code;
  const Standings(this.code, {super.key});

  Widget cell(String t, {bool head = false, bool bold = false, bool ltr = false}) => SizedBox(
        width: 42,
        child: Text(t,
            textAlign: TextAlign.center,
            textDirection: ltr ? TextDirection.ltr : null,
            style: TextStyle(
                fontSize: head ? 12 : 14,
                color: head ? Colors.white54 : null,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w500)),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: col('standings').doc(code).snapshots(),
        builder: (c, s) {
          final d = s.data?.data();
          if (d == null) return msg('الترتيب لسه مش متاح');
          final rows = _l(d['table']);
          if (rows.isEmpty) return msg('الترتيب لسه مش متاح');
          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  const SizedBox(
                      width: 32,
                      child: Text('#', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.white54))),
                  const SizedBox(width: 34),
                  const Expanded(child: Text('الفريق', style: TextStyle(fontSize: 12, color: Colors.white54))),
                  cell('لعب', head: true),
                  cell('فرق', head: true),
                  cell('نقاط', head: true),
                ]),
              ),
              for (final r in rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
                  child: Row(children: [
                    SizedBox(
                        width: 32,
                        child: Text('${r['pos']}',
                            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: kLight))),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Crest(_s(r, 'crest'), _s(r, 'team'), s: 22)),
                    Expanded(child: Text(_s(r, 'team'), overflow: TextOverflow.ellipsis)),
                    cell('${r['played']}'),
                    cell(((r['gd'] as num?) ?? 0) > 0 ? '+${r['gd']}' : '${r['gd']}', ltr: true),
                    cell('${r['pts']}', bold: true),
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
          leading: const Icon(Icons.share_rounded, color: kLight),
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

  Widget evIcon(String t) => t == 'goal'
      ? const Icon(Icons.sports_soccer_rounded, size: 18, color: Colors.white)
      : t == 'card'
          ? Container(width: 11, height: 15, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(2)))
          : const Icon(Icons.swap_vert_rounded, size: 18, color: kLight);

  Widget tabBody(M m) {
    if (tab == 0) {
      if (m.events.isEmpty) return msg('المجريات هتظهر هنا مع تقدم الماتش');
      return Column(children: [
        for (final e in m.events.reversed)
          ListTile(
            dense: true,
            tileColor: e['type'] == 'goal' ? kPrimary.withOpacity(.14) : null,
            leading: SizedBox(
              width: 70,
              child: Row(children: [
                SizedBox(width: 22, child: evIcon(_s(e, 'type'))),
                const SizedBox(width: 6),
                Text('${e['min']}′', style: const TextStyle(color: kLight, fontWeight: FontWeight.w700)),
              ]),
            ),
            title: Text(_s(e, 'text')),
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
          const Text('فاتك إيه؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if (m.summary.isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(m.summary, style: const TextStyle(height: 1.7))),
          if (m.note.isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(m.note, style: const TextStyle(color: kLight, height: 1.7))),
          Text('النتيجة دلوقتي: ${m.sh} - ${m.sa}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('$goals أهداف  ·  $cards إنذارات  ·  $subs تبديلات'),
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
                    icon: const Icon(Icons.share_rounded),
                    onPressed: () => Share.share('تابع ${m.home} × ${m.away} على ضربة البداية ⚽')),
                IconButton(icon: Icon(st != null ? Icons.bedtime : Icons.bedtime_outlined), onPressed: cycleSleep),
              ],
            ),
            body: Column(children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  color: Colors.black,
                  child: servers.isEmpty
                      ? const Center(child: Text('مفيش بث للماتش ده'))
                      : err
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
                      child: Row(children: [
                        const Icon(Icons.live_tv_rounded, size: 16, color: kGold),
                        const SizedBox(width: 8),
                        Text('بيتذاع على: ${m.channel}', style: const TextStyle(fontSize: 13)),
                      ]),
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

// ---------------- Skeleton (تحميل ناعم) ----------------
class Skeleton extends StatefulWidget {
  const Skeleton({super.key});
  @override
  State<Skeleton> createState() => _SkState();
}

class _SkState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget blk(double w, double h, {bool circle = false}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
          color: Colors.white,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(8)));

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) => Column(children: [
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(colors: [Color(0xFF251B4B), Color(0xFF171230)]),
                border: Border.all(color: Colors.white10),
              ),
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment(-1.5 + 3 * c.value, 0),
                  end: Alignment(-.5 + 3 * c.value, 0),
                  colors: const [Color(0xFF2A2350), Color(0xFF4A3F8C), Color(0xFF2A2350)],
                ).createShader(r),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Column(children: [blk(34, 34, circle: true), const SizedBox(height: 8), blk(60, 12)]),
                  blk(70, 30),
                  Column(children: [blk(34, 34, circle: true), const SizedBox(height: 8), blk(60, 12)]),
                ]),
              ),
            ),
        ]),
      );
}

// ---------------- Goal celebration ----------------
void showGoal(BuildContext c, M m) => showGeneralDialog(
      context: c,
      barrierDismissible: true,
      barrierLabel: 'goal',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => GoalOverlay(m),
    );

class _Conf {
  final double x, sp, dl, sz, rot, ph;
  final Color c;
  _Conf(this.x, this.sp, this.dl, this.sz, this.rot, this.ph, this.c);
}

class GoalPainter extends CustomPainter {
  final List<_Conf> cs;
  final Animation<double> t;
  GoalPainter(this.cs, this.t) : super(repaint: t);
  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    for (var k = 0; k < 3; k++) {
      final u = v * 3 - k * .35;
      if (u < 0) continue;
      final w = u % 1.0;
      canvas.drawCircle(
          Offset(size.width / 2, size.height * .4),
          40 + w * size.width * .8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = kGold.withOpacity(((1 - w) * .8).clamp(0.0, 1.0).toDouble()));
    }
    for (final p in cs) {
      final l = ((v - p.dl) / (1 - p.dl)).clamp(0.0, 1.0).toDouble();
      if (l <= 0) continue;
      final x = p.x * size.width + sin(l * 8 + p.ph) * 18;
      final y = -30 + l * (size.height + 60) * p.sp;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(l * p.rot * 10);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.sz, height: p.sz * .5), Paint()..color = p.c);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class GoalOverlay extends StatefulWidget {
  final M m;
  const GoalOverlay(this.m, {super.key});
  @override
  State<GoalOverlay> createState() => _GoalState();
}

class _GoalState extends State<GoalOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  final cs = <_Conf>[];
  @override
  void initState() {
    super.initState();
    final r = Random();
    const cols = [kGold, kLight, Colors.white, kLive, kPrimary];
    for (var i = 0; i < 120; i++) {
      cs.add(_Conf(r.nextDouble(), .5 + r.nextDouble() * .7, r.nextDouble() * .3, 5 + r.nextDouble() * 7,
          r.nextDouble() * 2, r.nextDouble() * 6, cols[i % 5]));
    }
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) Navigator.of(context).pop();
    });
    c.forward();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    final m = widget.m;
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Material(
        color: Colors.transparent,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: GoalPainter(cs, c))),
          Center(
            child: AnimatedBuilder(
              animation: c,
              builder: (_, __) {
                final v = c.value;
                final bounce = Curves.bounceOut.transform((v / .3).clamp(0.0, 1.0).toDouble());
                final tx = Curves.elasticOut.transform(((v - .12) / .3).clamp(0.0, 1.0).toDouble());
                final sh = (v * 2.5) % 1.0;
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.translate(
                    offset: Offset(0, -(1 - bounce) * sz.height * .45),
                    child: Transform.rotate(
                      angle: v * 12,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                        child: const Icon(Icons.sports_soccer, size: 96, color: Colors.black87),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Transform.scale(
                    scale: tx,
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (r) => LinearGradient(
                        begin: Alignment(-1.5 + 3 * sh, 0),
                        end: Alignment(-.5 + 3 * sh, 0),
                        colors: const [Color(0xFFFFB300), Colors.white, Color(0xFFFFB300)],
                      ).createShader(r),
                      child: Text('جووول!',
                          style: GoogleFonts.tajawal(fontSize: 64, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Opacity(
                    opacity: ((v - .25) / .15).clamp(0.0, 1.0).toDouble(),
                    child: Column(children: [
                      Text('${m.home} ${m.sh} - ${m.sa} ${m.away}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(m.league, style: const TextStyle(fontSize: 13, color: Colors.white54)),
                    ]),
                  ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
