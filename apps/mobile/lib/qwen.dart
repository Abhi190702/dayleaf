part of 'main.dart';

class LocalStatus {
  LocalStatus(this.map);
  final RowData map;
  String get state => map['state'] ?? 'checking';
  String get abi => map['abi'] ?? '';
  bool get installed => map['installed'] == true;
  bool get active => map['active'] == true;
  int get bytes => map['bytes'] ?? 0;
  int get free => map['free'] ?? 0;
  int get required => map['required'] ?? QwenBridge.size + 1120000000;
  String get details {
    final metrics = map['metrics'] as Map? ?? {};
    return [
      if (map['pressure'] == true) 'Low available memory',
      if (map['backend']?.isNotEmpty == true) map['backend'],
      if (metrics['loadMs'] != null) 'Load ${metrics["loadMs"]} ms',
      if (metrics['firstMs'] != null) 'First text ${metrics["firstMs"]} ms',
      if (metrics['elapsedMs'] != null) 'Total ${metrics["elapsedMs"]} ms',
      if (metrics['decodeRate'] is num)
        '${(metrics['decodeRate'] as num).toStringAsFixed(1)} tokens/s',
      if (metrics['peakKb'] != null) 'Peak ${metrics["peakKb"]} KiB',
    ].join(' · ');
  }
}

// Bound the work per stream event, and tolerate ordinary short repetitions.
bool loopingReply(String text) {
  final tail = text.substring(math.max(0, text.length - 1200));
  final tokens = tail
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9\u0900-\u097f]+'))
      .where((s) => s.isNotEmpty)
      .toList();
  final end = tokens.length;
  for (int width = 1; width <= 12; width++) {
    final span = width * (width == 1 ? 8 : 5);
    if (end < span) continue;
    bool repeats = true;
    for (int k = end - 1; k >= end - span + width; k--) {
      if (tokens[k] != tokens[k - width]) {
        repeats = false;
        break;
      }
    }
    if (repeats) return true;
  }
  return false;
}

class QwenBridge {
  static const size = 977184032;
  static const channel = MethodChannel('dayleaf/qwen');
  final _listeners = <String, void Function(String)>{};
  QwenBridge() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'delta') {
        final a = call.arguments as Map;
        _listeners[a['id']]?.call(a['text']);
      }
    });
  }
  Future<LocalStatus> status() async =>
      LocalStatus((await channel.invokeMapMethod<String, dynamic>('status'))!);
  Future<void> download(bool wifi) =>
      channel.invokeMethod<void>('download', {'wifi': wifi});
  Future<void> importFile() => channel.invokeMethod<void>('import');
  Future<void> validate() => channel.invokeMethod<void>('verify');
  Future<void> load() => channel.invokeMethod<void>('load');
  Future<void> remove() => channel.invokeMethod<void>('remove');
  Future<void> discard() => channel.invokeMethod<void>('discard');
  Future<void> pause() => channel.invokeMethod<void>('pause');
  Future<void> cancel(String id) async {
    _listeners.remove(id);
    await channel.invokeMethod<void>('cancel', {'id': id});
  }

  Future<void> release() async {
    _listeners.clear();
    await channel.invokeMethod<void>('release');
  }

  Future<void> generate(
    String id,
    String question,
    List<RowData> history,
    String facts,
    void Function(String) update, {
    bool structured = false,
  }) async {
    if (_listeners.isNotEmpty) throw const PlatformExceptionMessage('busy');
    var buffer = '';
    var loop = false;
    _listeners[id] = (text) {
      buffer += text;
      if (structured || loop) return;
      if (loopingReply(buffer)) {
        loop = true;
        unawaited(
          channel.invokeMethod<void>('cancel', {'id': id}).catchError((_) {}),
        );
        return;
      }
      // Hold back split control sequences, even when split across tokens.
      if (buffer.contains('<') ||
          buffer.trimLeft().startsWith('{') ||
          buffer.contains('```')) {
        return;
      }
      update(buffer);
    };
    try {
      await channel.invokeMethod<Object?>('generate', {
        'id': id,
        'question': question,
        'facts': facts,
        'history': history,
      });
      if (loop) throw const PlatformExceptionMessage('repetition');
      if (!_listeners.containsKey(id)) {
        throw const PlatformExceptionMessage('cancelled');
      }
      // A structured reply is delivered only to the strict fact decoder.
      // It cannot be rendered as chat text or used as an action.
      if (structured) {
        update(buffer.trim());
        return;
      }
      if (buffer.trim().isEmpty ||
          RegExp(
            r'<(?:/?think|/?tool|\|)|^\s*[\[{]|\x60\x60\x60json',
            caseSensitive: false,
          ).hasMatch(buffer)) {
        throw const PlatformExceptionMessage('format');
      }
      update(buffer.trim());
    } catch (_) {
      if (loop) throw const PlatformExceptionMessage('repetition');
      rethrow;
    } finally {
      _listeners.remove(id);
    }
  }
}

class PlatformExceptionMessage implements Exception {
  const PlatformExceptionMessage(this.code);
  final String code;
}

final localQwen = QwenBridge();

String qwenError(String? code) => switch (code) {
  'wifi' => 'Wi-Fi is unavailable. Connect and resume or disable Wi-Fi only.',
  'storage' => 'Free space on your phone and retry.',
  'length' => 'Shorten your question or remove some selected facts.',
  'memory' => 'Close other apps or use offline guidance on this phone.',
  'cancelled' => 'Stopped. No changes applied.',
  'missing' => 'Install the model first in On-device AI.',
  'repetition' =>
    'Qwen started repeating itself. Try a shorter question or start a new chat.',
  'integrity' =>
    'Wrong model file or failed checksum. Download the pinned file again.',
  'busy' => 'Another operation is finishing. Wait a moment and retry.',
  'previous' =>
    'Previous load did not finish. Check available memory before retrying.',
  'format' || 'empty' => 'No usable answer. Try one short question.',
  'incomplete' =>
    'Transfer interrupted. Resume the download or select the complete file.',
  _ =>
    'Qwen could not finish. Check the installation and device support. No cloud fallback was used.',
};

class QwenPanel extends StatefulWidget {
  const QwenPanel({
    super.key,
    required this.use,
    required this.removed,
    required this.last,
  });
  final VoidCallback use, removed;
  final String? last;
  @override
  State<QwenPanel> createState() => _QwenPanelState();
}

class _QwenPanelState extends State<QwenPanel> {
  LocalStatus state = LocalStatus({});
  bool wifi = true, reading = false;
  Timer? timer;
  String? message;
  @override
  void initState() {
    super.initState();
    poll();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => poll());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> poll() async {
    if (reading) return;
    reading = true;
    try {
      final next = await localQwen.status();
      if (mounted) setState(() => state = next);
    } catch (_) {
      if (mounted) {
        setState(() => state = LocalStatus({'state': 'unsupported'}));
      }
    } finally {
      reading = false;
    }
  }

  Future<void> act(Future<void> Function() command) async {
    setState(() => message = null);
    try {
      await command();
    } on PlatformException catch (e) {
      if (mounted) setState(() => message = qwenError(e.code));
    } catch (_) {
      if (mounted) setState(() => message = qwenError(null));
    }
    await poll();
  }

  @override
  Widget build(BuildContext context) {
    final s = state, mode = s.state;
    String mb(int n) => (n / 1000000).toStringAsFixed(1);
    final problem =
        message ?? (s.map['error'] == null ? null : qwenError(s.map['error']));
    return Card.filled(
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Qwen3 · On this phone',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            small,
            Text('1.7B INT4 · ${s.abi} · $mode'),
            if (mode == 'unsupported')
              const Text(
                'This Android device cannot load this runtime. Your local journal and guidance still work.',
              )
            else if (mode != 'checking') ...[
              small,
              const Text(
                'One optional 977.2 MB file. Allow another 1 GB for runtime caches. Chat stays on this phone. Answers can be wrong.',
              ),
              Text(
                '${mb(s.free)} MB free · ${s.installed ? "${mb(s.bytes)} MB installed" : "${mb(s.required)} MB needed to download"}',
              ),
              if (s.details.isNotEmpty) Text(s.details),
              if (widget.last != null)
                Text('Last local answer · ${widget.last}'),
              if (problem != null)
                Text(
                  problem,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (s.active) ...[
                gap,
                LinearProgressIndicator(
                  value: ['downloading', 'importing'].contains(mode)
                      ? (s.bytes / QwenBridge.size).clamp(0, 1)
                      : null,
                ),
                if (['downloading', 'importing'].contains(mode))
                  Text('${mb(s.bytes)} of 977.2 MB'),
                button(
                  mode == 'downloading' ? 'Pause' : 'Stop',
                  () => act(localQwen.pause),
                  secondary: true,
                ),
              ] else ...[
                if (s.installed) ...[
                  button(
                    mode == 'ready' ? 'Use Qwen3' : 'Load and test Qwen3',
                    mode == 'ready' ? widget.use : () => act(localQwen.load),
                  ),
                  TextButton(
                    onPressed: () => act(localQwen.validate),
                    child: const Text('Verify installed file'),
                  ),
                  TextButton(
                    onPressed: () async {
                      if (await confirm(
                            'Remove model?',
                            'This frees the model storage. Your care journal and saved chats stay here. Download or import it again later.',
                            yes: 'Remove',
                          ) &&
                          mounted) {
                        await act(() async {
                          await localQwen.remove();
                          widget.removed();
                        });
                      }
                    },
                    child: const Text('Remove model'),
                  ),
                ],
                if (!s.installed || mode == 'failed') ...[
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Wi-Fi only'),
                    value: wifi,
                    onChanged: (v) => setState(() => wifi = v),
                  ),
                  button(
                    s.bytes > 0 ? 'Resume or retry' : 'Download Qwen3',
                    () async {
                      if (await confirm(
                            'Download 977.2 MB?',
                            'From litert-community on Hugging Face. Keep Dayleaf open. ${wifi ? "Wi-Fi only." : "Mobile data charges may apply."}',
                            yes: 'Download now',
                          ) &&
                          mounted) {
                        await act(() => localQwen.download(wifi));
                      }
                    },
                  ),
                  button(
                    'Import model file',
                    () => act(localQwen.importFile),
                    secondary: true,
                  ),
                  if (!s.installed && s.bytes > 0)
                    TextButton(
                      onPressed: () => act(localQwen.discard),
                      child: const Text('Cancel and clear transfer'),
                    ),
                ],
              ],
            ],
            TextButton(
              onPressed: () => launchUrl(
                Uri.parse(
                  'https://huggingface.co/Qwen/Qwen3-1.7B/blob/main/LICENSE',
                ),
              ),
              child: const Text('Model licence · Apache 2.0'),
            ),
          ],
        ),
      ),
    );
  }
}
