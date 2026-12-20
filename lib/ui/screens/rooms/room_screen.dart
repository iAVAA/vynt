import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../data/rooms_repo.dart';
import '../../../data/users_repo.dart';
import '../../../services/player_service.dart';
import '../../../services/spotify_service.dart';
import '../../../state/room_session.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/vinyl.dart';
import '../compose/track_picker.dart';
import '../settings/settings_screen.dart';

class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key, required this.roomId});
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final me = context.read<Session>().me;
    if (me == null) return const Scaffold();
    return ChangeNotifierProvider(
      create: (ctx) => RoomSession(
        roomId: roomId,
        me: me,
        rooms: ctx.read<RoomsRepo>(),
        player: ctx.read<PlayerService>(),
        spotify: ctx.read<SpotifyService>(),
      )..start(),
      child: const _RoomView(),
    );
  }
}

class _RoomView extends StatelessWidget {
  const _RoomView();

  Future<void> _leave(BuildContext context) async {
    final session = context.read<RoomSession>();
    if (session.isHost) {
      final ok = await confirm(
        context,
        title: 'Close this room?',
        message: 'You’re the host, so leaving ends the room for everyone.',
        confirmLabel: 'Close room',
        destructive: true,
      );
      if (!ok) return;
    }
    await session.leave();
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<RoomSession>();
    final room = session.room;
    final t = Theme.of(context).textTheme;

    if (session.closed) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.headphones_outlined,
          title: 'This room has closed',
          message: 'The host ended it. Start your own from the Rooms tab.',
          actionLabel: 'Back',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    if (room == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: session.isHost ? 'Close room' : 'Leave room',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            onPressed: () => _leave(context),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(room.name, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              Row(children: [
                const Icon(Icons.circle, size: 7, color: VyntColors.live),
                const SizedBox(width: 5),
                Text('${room.memberIds.length} listening', style: t.labelSmall),
              ]),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => _leave(context),
              style: TextButton.styleFrom(foregroundColor: VyntPalette.of(context).textMuted),
              child: Text(session.isHost ? 'End' : 'Leave'),
            ),
          ],
        ),
        body: Stack(
          children: [
            // The composer sits below the list (not over it), so the chat
            // field stays visible above the keyboard.
            Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: VyntSpace.lg),
                    children: [
                      _Turntable(room: room),
                      _NowLine(room: room),
                      _ListeningMode(room: room),
                      if (session.canControl) _Controls(room: room),
                      _Members(room: room),
                      _Queue(room: room),
                      const _Chat(),
                    ],
                  ),
                ),
                const _Composer(),
              ],
            ),
            const Positioned.fill(child: IgnorePointer(child: _FloatingReactions())),
          ],
        ),
      ),
    );
  }
}

/// A record on a platter with a tone arm that swings onto it while playing.
class _Turntable extends StatelessWidget {
  const _Turntable({required this.room});
  final Room room;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final size = math.min(w * 0.78, 360.0);
    final palette = VyntPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: VyntSpace.lg),
      child: Center(
        child: SizedBox(
          width: size + 40,
          height: size + 20,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 10,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.raised,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 40, offset: const Offset(0, 20))],
                  ),
                  padding: const EdgeInsets.all(8),
                  child: room.track == null
                      ? VinylRecord(size: size - 16, seed: room.id)
                      : VinylRecord(
                          size: size - 16,
                          labelUrl: room.track!.coverSmallUrl ?? room.track!.coverUrl,
                          spinning: room.isPlaying,
                          seed: room.track!.title,
                        ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: _ToneArm(down: room.isPlaying && room.track != null, length: size * 0.62),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToneArm extends StatelessWidget {
  const _ToneArm({required this.down, required this.length});
  final bool down;
  final double length;

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: down ? 0.075 : 0.0,
      alignment: const Alignment(0.6, -0.85),
      duration: VyntMotion.of(context, const Duration(milliseconds: 700)),
      curve: Curves.easeInOutCubic,
      child: CustomPaint(size: Size(64, length), painter: _ArmPainter()),
    );
  }
}

class _ArmPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width * 0.8, size.width * 0.32);
    canvas.drawCircle(pivot, 16, Paint()..color = const Color(0xFF3A2245));
    canvas.drawCircle(pivot, 8, Paint()..color = VyntColors.haze.withValues(alpha: 0.85));
    final arm = Paint()
      ..color = VyntColors.haze.withValues(alpha: 0.9)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final elbow = Offset(size.width * 0.8, size.height * 0.78);
    final head = Offset(size.width * 0.38, size.height * 0.96);
    final path = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(head.dx, head.dy);
    canvas.drawPath(path, arm);
    final headRect = Rect.fromCenter(center: head, width: 18, height: 26);
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(0.5);
    canvas.translate(-head.dx, -head.dy);
    canvas.drawRRect(RRect.fromRectAndRadius(headRect, const Radius.circular(4)), Paint()..color = VyntColors.magenta);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NowLine extends StatefulWidget {
  const _NowLine({required this.room});
  final Room room;

  @override
  State<_NowLine> createState() => _NowLineState();
}

class _NowLineState extends State<_NowLine> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && widget.room.isPlaying) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final room = widget.room;
    final track = room.track;
    final rooms = context.read<RoomsRepo>();
    final total = room.trackLength;
    var pos = room.positionAt(rooms.serverNow);
    if (pos > total) pos = total;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(track?.title ?? 'Nothing playing yet', style: t.headlineMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(
            track?.artist ?? (context.read<RoomSession>().canControl ? 'Add a song to get started.' : 'Waiting for the host to pick a song.'),
            style: t.bodyLarge?.copyWith(color: muted),
          ),
          if (track != null && room.isPlaying && pos >= total && room.queue.isEmpty) ...[
            const SizedBox(height: 4),
            Text(
              context.read<RoomSession>().canControl ? 'That was the last song. Add another to keep going.' : 'Waiting for the next song.',
              style: t.bodySmall,
            ),
          ],
          if (track != null) ...[
            const SizedBox(height: VyntSpace.lg),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: total.inMilliseconds == 0 ? 0 : pos.inMilliseconds / total.inMilliseconds,
                minHeight: 4,
                color: VyntColors.magenta,
                backgroundColor: muted.withValues(alpha: 0.2),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(pos), style: t.labelSmall),
                Text(formatDuration(total), style: t.labelSmall),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ListeningMode extends StatelessWidget {
  const _ListeningMode({required this.room});
  final Room room;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<RoomSession>();
    final spotify = context.watch<SpotifyService>();
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final String text;
    VoidCallback? action;
    if (!session.listening) {
      text = 'You’ve muted this room on your phone.';
    } else if (session.hearingFullTrack) {
      text = 'You’re hearing the full song on Spotify, in sync with the room.';
    } else if (room.fullTracks && !spotify.isConnected) {
      text = 'The host is playing full songs. You’re hearing 30-second previews. Link Spotify Premium to hear it all.';
      action = () => push(context, const SettingsScreen());
    } else if (room.fullTracks) {
      text = 'Full songs need Spotify Premium. You’re hearing 30-second previews in sync.';
    } else {
      text = 'Everyone hears the same 30-second preview at the same moment.';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.lg, VyntSpace.page, 0),
      child: Row(
        children: [
          Icon(session.hearingFullTrack ? Icons.graphic_eq_rounded : Icons.info_outline_rounded, size: 18, color: muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: t.bodySmall)),
          if (action != null) TextButton(onPressed: action, child: const Text('Link')),
          IconButton(
            tooltip: session.listening ? 'Mute on this phone' : 'Unmute',
            onPressed: () => session.setListening(!session.listening),
            icon: Icon(session.listening ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: muted),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.room});
  final Room room;

  @override
  Widget build(BuildContext context) {
    final session = context.read<RoomSession>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: VyntSpace.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Restart song',
            onPressed: room.track == null ? null : () => session.seek(Duration.zero),
            icon: const Icon(Icons.replay_rounded, size: 28),
          ),
          const SizedBox(width: VyntSpace.xl),
          GestureDetector(
            onTap: room.track == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    session.togglePlay();
                  },
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: VyntColors.brandGradient,
                boxShadow: [BoxShadow(color: VyntColors.magenta.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))],
              ),
              child: Semantics(
                button: true,
                label: room.isPlaying ? 'Pause for everyone' : 'Play for everyone',
                child: Icon(room.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 36),
              ),
            ),
          ),
          const SizedBox(width: VyntSpace.xl),
          IconButton(
            tooltip: 'Next song',
            onPressed: room.queue.isEmpty && room.track == null ? null : session.skip,
            icon: const Icon(Icons.skip_next_rounded, size: 32),
          ),
        ],
      ),
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({required this.room});
  final Room room;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return FutureBuilder<Map<String, AppUser>>(
      future: context.read<UsersRepo>().getMany(room.memberIds),
      builder: (context, snap) {
        final members = room.memberIds.map((id) => snap.data?[id]).whereType<AppUser>().toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader('In the room'),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                itemCount: members.length,
                separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.md),
                itemBuilder: (context, i) {
                  final u = members[i];
                  return SizedBox(
                    width: 60,
                    child: Column(children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Avatar(user: u, size: 52),
                          if (u.uid == room.hostId)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(color: VyntColors.magenta, shape: BoxShape.circle),
                                child: const Icon(Icons.headphones_rounded, size: 12, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(u.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall),
                    ]),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Queue extends StatelessWidget {
  const _Queue({required this.room});
  final Room room;

  Future<void> _add(BuildContext context) async {
    final session = context.read<RoomSession>();
    final track = await sheet<Track>(
      context,
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Builder(builder: (ctx) => TrackPicker(onPicked: (t) => Navigator.pop(ctx, t))),
      ),
      full: true,
    );
    if (track == null) return;
    await session.enqueue(track);
    if (context.mounted) showToast(context, room.track == null ? 'Playing ${track.title}' : 'Added ${track.title} to the queue');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('Up next', action: 'Add song', onAction: () => _add(context)),
        if (room.queue.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
            child: Text('The queue is empty. Add a song and it plays next.', style: t.bodySmall),
          )
        else
          for (final tr in room.queue)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: 6),
              child: Row(children: [
                CoverArt(url: tr.thumb, size: 44, seed: tr.title),
                const SizedBox(width: VyntSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                    Text(tr.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                  ]),
                ),
              ]),
            ),
      ],
    );
  }
}

class _Chat extends StatelessWidget {
  const _Chat();

  @override
  Widget build(BuildContext context) {
    final session = context.read<RoomSession>();
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Chat'),
        StreamBuilder<List<RoomMessage>>(
          stream: context.read<RoomsRepo>().messages(session.roomId),
          builder: (context, snap) {
            final msgs = (snap.data ?? const <RoomMessage>[]).where((m) => !m.isReaction).take(30).toList();
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (msgs.isEmpty)
                    Text('No messages yet. Say hi below.', style: t.bodySmall?.copyWith(color: muted)),
                  for (final m in msgs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '${m.authorName}  ', style: t.titleSmall?.copyWith(color: VyntColors.magenta)),
                        TextSpan(text: m.text, style: t.bodyMedium),
                      ])),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

const _reactions = ['🔥', '❤️', '🙌', '😮', '💃', '🎶'];

/// Reactions and the chat field, pinned to the bottom of the room.
class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send(RoomSession session) {
    final v = _text.text.trim();
    if (v.isEmpty) return;
    session.say(v).catchError((Object _) {
      if (mounted) showToast(context, 'Message didn’t send. Try again.');
    });
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.read<RoomSession>();
    final palette = VyntPalette.of(context);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(VyntSpace.md, 0, VyntSpace.md, VyntSpace.md),
        padding: const EdgeInsets.fromLTRB(VyntSpace.md, 4, 4, 8),
        decoration: BoxDecoration(
          color: palette.raised.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(VyntRadii.lg),
          border: Border.all(color: palette.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final r in _reactions)
                  IconButton(
                    tooltip: 'React $r',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      session.say(r, reaction: true).catchError((Object _) {});
                    },
                    icon: Text(r, style: const TextStyle(fontSize: 22)),
                  ),
              ],
            ),
            TextField(
              controller: _text,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(
                hintText: 'Say something to the room',
                counterText: '',
                isDense: true,
                suffixIcon: IconButton(
                  tooltip: 'Send',
                  icon: const Icon(Icons.arrow_upward_rounded, color: VyntColors.magenta),
                  onPressed: () => _send(session),
                ),
              ),
              onSubmitted: (_) => _send(session),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reactions from everyone in the room float up and fade out.
class _FloatingReactions extends StatefulWidget {
  const _FloatingReactions();

  @override
  State<_FloatingReactions> createState() => _FloatingReactionsState();
}

class _FloatingReactionsState extends State<_FloatingReactions> {
  final Set<String> _seen = {};
  final List<_Floater> _active = [];
  StreamSubscription<List<RoomMessage>>? _sub;
  final _rnd = math.Random();
  DateTime _joinedAt = DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;
    _joinedAt = DateTime.now().subtract(const Duration(seconds: 3));
    final session = context.read<RoomSession>();
    _sub = context.read<RoomsRepo>().messages(session.roomId).listen((msgs) {
      for (final m in msgs.where((m) => m.isReaction)) {
        if (_seen.add(m.id) && m.createdAt.isAfter(_joinedAt)) {
          setState(() => _active.add(_Floater(m.id, m.text, 0.15 + _rnd.nextDouble() * 0.7)));
        }
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (VyntMotion.reduced(context)) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          for (final f in _active)
            TweenAnimationBuilder<double>(
              key: ValueKey(f.id),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 2600),
              curve: Curves.easeOutCubic,
              onEnd: () => setState(() => _active.remove(f)),
              builder: (context, v, child) => Positioned(
                left: c.maxWidth * f.x + math.sin(v * math.pi * 3) * 14,
                bottom: 90 + v * c.maxHeight * 0.55,
                child: Opacity(opacity: (1 - v).clamp(0, 1), child: Transform.scale(scale: 0.8 + v * 0.6, child: child)),
              ),
              child: Text(f.emoji, style: const TextStyle(fontSize: 32)),
            ),
        ],
      ),
    );
  }
}

class _Floater {
  _Floater(this.id, this.emoji, this.x);
  final String id;
  final String emoji;
  final double x;
}
