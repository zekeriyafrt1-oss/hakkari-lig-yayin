import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../main.dart';
import '../models.dart';
import '../services/native_broadcast.dart';
import 'score_panel_screen.dart';

const _defaultRtmpUrl = 'rtmp://a.rtmp.youtube.com/live2';

/// Yayın ekibi için giriş noktası: ana telefon, kamera telefonu, skor paneli.
class BroadcastScreen extends StatelessWidget {
  const BroadcastScreen({super.key, required this.league});
  final LeagueSnapshot league;

  @override
  Widget build(BuildContext context) {
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Yayın ekibi', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Ana telefon 4G\'ye bağlanır ve Wi-Fi hotspot açar. Kamera telefonları bu hotspot\'a '
          'katılıp "Kamera telefonu" ekranını açar. Ana telefon kameralar arasında geçiş yapar '
          've seçilen görüntüyü YouTube\'a yayınlar.',
        ),
        const SizedBox(height: 16),
        if (!android)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Kamera ve ana telefon ekranları şimdilik yalnız Android\'de çalışır.'),
            ),
          ),
        _RoleCard(
          icon: Icons.switch_video,
          title: 'Ana telefon (yönetmen)',
          subtitle: 'Kameraları gör, aralarında geç, YouTube\'a yayınla',
          enabled: android,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DirectorSetupScreen())),
        ),
        _RoleCard(
          icon: Icons.videocam,
          title: 'Kamera telefonu',
          subtitle: 'Görüntüyü ana telefona gönder',
          enabled: android,
          onTap: () => _pickCamera(context),
        ),
        _RoleCard(
          icon: Icons.scoreboard,
          title: 'Skor paneli',
          subtitle: 'Skor, gol, kart ve önemli anları gir',
          enabled: true,
          onTap: () => _openScorePanel(context),
        ),
      ],
    );
  }

  Future<void> _pickCamera(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Bu telefon hangi kamera?'),
        children: [
          for (final n in ['Kamera 1', 'Kamera 2', 'Kamera 3', 'Kamera 4'])
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, n), child: Text(n)),
        ],
      ),
    );
    if (name != null) await NativeBroadcast.openCamera(cameraName: name);
  }

  Future<void> _openScorePanel(BuildContext context) async {
    if (AppConfig.hasBackend && !repo.isSignedIn) {
      final ok = await showDialog<bool>(context: context, builder: (_) => const _LoginDialog());
      if (ok != true || !context.mounted) return;
    }
    final candidates = league.matches.where((m) => m.status != MatchStatus.finished).toList();
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Oynanacak maç yok.')));
      return;
    }
    final match = await showDialog<Match>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Maç seçin'),
        children: [
          for (final m in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m),
              child: Text('${league.teamName(m.homeTeamId)} - ${league.teamName(m.awayTeamId)}'),
            ),
        ],
      ),
    );
    if (match != null && context.mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScorePanelScreen(matchId: match.id)));
    }
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.title, required this.subtitle, required this.enabled, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        enabled: enabled,
        leading: Icon(icon, size: 32),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: enabled ? onTap : null,
      ),
    );
  }
}

class _LoginDialog extends StatefulWidget {
  const _LoginDialog();

  @override
  State<_LoginDialog> createState() => _LoginDialogState();
}

class _LoginDialogState extends State<_LoginDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yayın ekibi girişi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-posta'), keyboardType: TextInputType.emailAddress),
          TextField(controller: _password, decoration: const InputDecoration(labelText: 'Şifre'), obscureText: true),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repo.signIn(_email.text.trim(), _password.text);
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (e) {
                    setState(() {
                      _error = 'Giriş başarısız: $e';
                      _busy = false;
                    });
                  }
                },
          child: const Text('Giriş'),
        ),
      ],
    );
  }
}

/// Ana telefon için YouTube yayın anahtarı ayarı.
class DirectorSetupScreen extends StatefulWidget {
  const DirectorSetupScreen({super.key});

  @override
  State<DirectorSetupScreen> createState() => _DirectorSetupScreenState();
}

class _DirectorSetupScreenState extends State<DirectorSetupScreen> {
  final _url = TextEditingController(text: _defaultRtmpUrl);
  final _key = TextEditingController();
  var _hideKey = true;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        _url.text = p.getString('rtmpUrl') ?? _defaultRtmpUrl;
        _key.text = p.getString('streamKey') ?? '';
      });
    });
  }

  Future<void> _start() async {
    final url = _url.text.trim();
    final key = _key.text.trim();
    if (url.isEmpty || key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sunucu adresi ve yayın anahtarı gerekli.')));
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString('rtmpUrl', url);
    await p.setString('streamKey', key);
    await NativeBroadcast.openDirector(rtmpUrl: url, streamKey: key);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ana telefon')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '1. Bu telefonda mobil veriyi ve Wi-Fi hotspot\'u açın.\n'
            '2. Kamera telefonlarını bu hotspot\'a bağlayın ve "Kamera telefonu" ekranını açın.\n'
            '3. YouTube Studio > Canlı yayın > Yayın anahtarını aşağıya yapıştırın.',
          ),
          const SizedBox(height: 16),
          TextField(controller: _url, decoration: const InputDecoration(labelText: 'Sunucu adresi (RTMP)')),
          TextField(
            controller: _key,
            obscureText: _hideKey,
            decoration: InputDecoration(
              labelText: 'Yayın anahtarı',
              suffixIcon: IconButton(
                icon: Icon(_hideKey ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hideKey = !_hideKey),
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(onPressed: _start, icon: const Icon(Icons.switch_video), label: const Text('Yönetmen ekranını aç')),
        ],
      ),
    );
  }
}
