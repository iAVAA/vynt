import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../services/player_service.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../../widgets/vinyl.dart';
import '../compose/track_picker.dart';
import '../music/track_actions.dart';
import '../profile/profile_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chatId, required this.other});
  final String chatId;
  final AppUser other;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  late final ChatsRepo _chats = context.read<ChatsRepo>();
  late final String _me = context.read<Session>().uid!;
  final _recorder = AudioRecorder();
  bool _recording = false;
  DateTime? _recordStart;
  Timer? _recordTick;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _chats.markRead(widget.chatId, _me).catchError((_) {});
    _text.addListener(() {
      final has = _text.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _chats.markRead(widget.chatId, _me).catchError((_) {});
    _recordTick?.cancel();
    _recorder.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    HapticFeedback.selectionClick();
    try {
      await _chats.sendText(widget.chatId, _me, text);
    } catch (_) {
      if (mounted) showToast(context, 'Message didn’t send. Check your connection.');
    }
  }

  Future<void> _sendTrack() async {
    final track = await sheet<Track>(
      context,
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Builder(builder: (ctx) => TrackPicker(onPicked: (t) => Navigator.pop(ctx, t))),
      ),
      full: true,
    );
    if (track != null) await _chats.sendTrack(widget.chatId, _me, track);
  }

  Future<void> _sendPhoto() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 82);
    if (f == null) return;
    if (mounted) showToast(context, 'Sending photo…');
    try {
      await _chats.sendImage(widget.chatId, _me, File(f.path));
    } catch (_) {
      if (mounted) showToast(context, 'Photo didn’t send. Try again.');
    }
  }

  Future<void> _startRecording() async {
    if (!await _recorder.hasPermission()) {
      if (mounted) showToast(context, 'Allow microphone access in Settings to send voice messages.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000), path: path);
    HapticFeedback.mediumImpact();
    setState(() {
      _recording = true;
      _recordStart = DateTime.now();
    });
    _recordTick = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
  }

  Future<void> _stopRecording({required bool send}) async {
    _recordTick?.cancel();
    final path = await _recorder.stop();
    final duration = DateTime.now().difference(_recordStart ?? DateTime.now());
    setState(() => _recording = false);
    if (!send || path == null || duration < const Duration(milliseconds: 700)) return;
    try {
      await _chats.sendVoice(widget.chatId, _me, File(path), duration);
    } catch (_) {
      if (mounted) showToast(context, 'Voice message didn’t send. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Pressable(
          onTap: () => push(context, ProfileScreen(uid: widget.other.uid)),
          semanticLabel: 'Open ${widget.other.displayName}’s profile',
          child: Row(
            children: [
              Avatar(user: widget.other, size: 36, showLive: true),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.other.displayName, style: t.titleMedium),
                  if (widget.other.nowPlaying?.isFresh ?? false)
                    Text('♪ ${widget.other.nowPlaying!.track.title}', style: t.labelSmall?.copyWith(color: VyntColors.magenta))
                  else
                    Text(widget.other.handle, style: t.labelSmall),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chats.messages(widget.chatId),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final msgs = snap.data!;
                if (msgs.isEmpty) {
                  return EmptyState(
                    icon: Icons.waving_hand_outlined,
                    title: 'Say hi to ${widget.other.displayName}',
                    message: 'Or send them the song you can’t stop playing.',
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: VyntSpace.md, vertical: VyntSpace.md),
                  itemCount: msgs.length,
                  itemBuilder: (context, i) {
                    final m = msgs[i];
                    final mine = m.authorId == _me;
                    final newer = i > 0 ? msgs[i - 1] : null;
                    final older = i < msgs.length - 1 ? msgs[i + 1] : null;
                    final groupedWithNewer = newer != null && newer.authorId == m.authorId &&
                        newer.createdAt.difference(m.createdAt).inMinutes < 3;
                    final showTime = older == null || m.createdAt.difference(older.createdAt).inMinutes > 30;
                    return Column(
                      children: [
                        if (showTime)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: VyntSpace.md),
                            child: Text(_stamp(m.createdAt), style: t.labelSmall),
                          ),
                        _Bubble(message: m, mine: mine, tail: !groupedWithNewer),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          _Composer(
            controller: _text,
            hasText: _hasText,
            recording: _recording,
            recordElapsed: _recordStart == null ? Duration.zero : DateTime.now().difference(_recordStart!),
            onSend: _sendText,
            onTrack: _sendTrack,
            onPhoto: _sendPhoto,
            onRecordStart: _startRecording,
            onRecordEnd: (send) => _stopRecording(send: send),
          ),
        ],
      ),
    );
  }

  String _stamp(DateTime d) {
    final now = DateTime.now();
    final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (now.difference(d).inDays == 0 && now.day == d.day) return 'Today $hm';
    return '${timeAgo(d)} · $hm';
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.hasText,
    required this.recording,
    required this.recordElapsed,
    required this.onSend,
    required this.onTrack,
    required this.onPhoto,
    required this.onRecordStart,
    required this.onRecordEnd,
  });

  final TextEditingController controller;
  final bool hasText;
  final bool recording;
  final Duration recordElapsed;
  final VoidCallback onSend;
  final VoidCallback onTrack;
  final VoidCallback onPhoto;
  final VoidCallback onRecordStart;
  final ValueChanged<bool> onRecordEnd;

  @override
  Widget build(BuildContext context) {
    final palette = VyntPalette.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(VyntSpace.sm, VyntSpace.xs, VyntSpace.sm, VyntSpace.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!recording) ...[
              IconButton(tooltip: 'Send a song', onPressed: onTrack, icon: const Icon(Icons.album_rounded, color: VyntColors.magenta)),
              IconButton(tooltip: 'Send a photo', onPressed: onPhoto, icon: Icon(Icons.image_outlined, color: palette.textMuted)),
            ],
            Expanded(
              child: AnimatedSwitcher(
                duration: VyntMotion.fast,
                child: recording
                    ? Container(
                        key: const ValueKey('rec'),
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: VyntSpace.lg),
                        decoration: BoxDecoration(
                          color: VyntColors.live.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(VyntRadii.pill),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.fiber_manual_record_rounded, color: VyntColors.live, size: 14),
                            const SizedBox(width: 8),
                            Text(formatDuration(recordElapsed), style: t.labelLarge),
                            const Spacer(),
                            Text('Release to send', style: t.labelSmall),
                          ],
                        ),
                      )
                    : TextField(
                        key: const ValueKey('text'),
                        controller: controller,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Message',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: palette.line)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: palette.line)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: VyntColors.magenta)),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 4),
            if (hasText)
              IconButton.filled(
                tooltip: 'Send',
                style: IconButton.styleFrom(backgroundColor: VyntColors.magenta),
                onPressed: onSend,
                icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
              )
            else
              GestureDetector(
                onLongPressStart: (_) => onRecordStart(),
                onLongPressEnd: (_) => onRecordEnd(true),
                onLongPressCancel: () => onRecordEnd(false),
                child: Tooltip(
                  message: 'Hold to record a voice message',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: recording ? VyntColors.live : palette.pressed,
                    ),
                    child: Icon(Icons.mic_rounded, color: recording ? Colors.white : null),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, required this.tail});
  final ChatMessage message;
  final bool mine;
  final bool tail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final palette = VyntPalette.of(context);
    final maxW = MediaQuery.sizeOf(context).width * 0.74;
    const r = Radius.circular(20);
    const small = Radius.circular(6);
    final radius = BorderRadius.only(
      topLeft: r,
      topRight: r,
      bottomLeft: mine ? r : (tail ? small : r),
      bottomRight: mine ? (tail ? small : r) : r,
    );

    Widget content = switch (message.kind) {
      MessageKind.track when message.track != null => _TrackMessage(track: message.track!, mine: mine),
      MessageKind.image when message.uri != null => GestureDetector(
          onTap: () => push(context, _ImageViewer(url: message.uri!)),
          child: Hero(
            tag: message.id,
            child: CoverArt(url: message.uri, size: maxW * 0.8, radius: 18, seed: message.id),
          ),
        ),
      MessageKind.audio when message.uri != null => _VoiceMessage(url: message.uri!, duration: message.durationMs, mine: mine),
      MessageKind.file => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: palette.pressed, borderRadius: radius),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.insert_drive_file_outlined),
            const SizedBox(width: 8),
            Flexible(child: Text(message.name ?? 'File', style: t.bodyMedium)),
          ]),
        ),
      _ => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: mine ? VyntColors.brandGradient : null,
            color: mine ? null : palette.pressed,
            borderRadius: radius,
          ),
          child: Text(
            message.text ?? '',
            style: t.bodyLarge?.copyWith(color: mine ? Colors.white : null, height: 1.35),
          ),
        ),
    };

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(top: 2, bottom: tail ? 8 : 2),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: AnimatedOpacity(
            opacity: message.pending ? 0.6 : 1,
            duration: VyntMotion.fast,
            child: content,
          ),
        ),
      ),
    );
  }
}

class _TrackMessage extends StatelessWidget {
  const _TrackMessage({required this.track, required this.mine});
  final Track track;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final palette = VyntPalette.of(context);
    final player = context.watch<PlayerService>();
    final playing = player.isCurrent(track) && player.isPlaying;
    return Pressable(
      onTap: () => player.toggle(track),
      onLongPress: () => showTrackActions(context, track),
      semanticLabel: 'Song: ${track.title} by ${track.artist}',
      child: Container(
        width: 250,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: mine ? VyntColors.magenta.withValues(alpha: 0.5) : palette.line),
        ),
        child: Row(
          children: [
            VinylRecord(size: 54, labelUrl: track.thumb, spinning: playing, seed: track.title),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                  Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                ],
              ),
            ),
            Icon(playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: VyntColors.magenta, size: 32),
          ],
        ),
      ),
    );
  }
}

class _VoiceMessage extends StatefulWidget {
  const _VoiceMessage({required this.url, required this.duration, required this.mine});
  final String url;
  final int? duration;
  final bool mine;

  @override
  State<_VoiceMessage> createState() => _VoiceMessageState();
}

class _VoiceMessageState extends State<_VoiceMessage> {
  AudioPlayer? _player;
  bool _playing = false;
  Duration _pos = Duration.zero;
  final List<StreamSubscription<dynamic>> _subs = [];

  Future<void> _toggle() async {
    if (_player == null) {
      final p = AudioPlayer();
      _player = p;
      _subs.addAll([
        p.onPositionChanged.listen((d) => setState(() => _pos = d)),
        p.onPlayerStateChanged.listen((s) => setState(() => _playing = s == PlayerState.playing)),
        p.onPlayerComplete.listen((_) => setState(() => _pos = Duration.zero)),
      ]);
      await context.read<PlayerService>().pause();
      await p.play(UrlSource(widget.url));
      return;
    }
    _playing ? await _player!.pause() : await _player!.resume();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = Duration(milliseconds: widget.duration ?? 0);
    final palette = VyntPalette.of(context);
    final color = widget.mine ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final progress = total.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    return Container(
      width: 220,
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      decoration: BoxDecoration(
        gradient: widget.mine ? VyntColors.brandGradient : null,
        color: widget.mine ? null : palette.pressed,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: _playing ? 'Pause voice message' : 'Play voice message',
            onPressed: _toggle,
            icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: color),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                color: color,
                backgroundColor: color.withValues(alpha: 0.3),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(formatDuration(_playing ? _pos : total), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(
        child: InteractiveViewer(
          maxScale: 4,
          child: CoverArt(url: url, radius: 0, seed: url),
        ),
      ),
    );
  }
}
