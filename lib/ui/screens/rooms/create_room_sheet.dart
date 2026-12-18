import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../data/rooms_repo.dart';
import '../../../services/player_service.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import 'room_screen.dart';

class CreateRoomSheet extends StatefulWidget {
  const CreateRoomSheet({super.key, this.track});
  final Track? track;

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final _name = TextEditingController();
  bool _public = true;
  bool _everyoneDjs = false;
  bool _creating = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final me = context.read<Session>().me;
    if (me == null) return;
    setState(() => _creating = true);
    final nav = Navigator.of(context);
    try {
      final id = await context.read<RoomsRepo>().create(
            host: me,
            name: _name.text,
            track: widget.track ?? context.read<PlayerService>().track,
            isPublic: _public,
            djMode: _everyoneDjs ? DjMode.everyone : DjMode.host,
          );
      nav.pop();
      if (nav.mounted) push(nav.context, RoomScreen(roomId: id));
    } catch (_) {
      if (mounted) showToast(context, 'Couldn’t open the room. Try again.');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final me = context.read<Session>().me;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
          children: [
            Text('Start a room', style: t.headlineMedium),
            const SizedBox(height: VyntSpace.lg),
            TextField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: '${me?.displayName ?? 'My'}’s room'),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _public,
              activeTrackColor: VyntColors.magenta,
              onChanged: (v) => setState(() => _public = v),
              title: Text('Show in Live rooms', style: t.titleMedium),
              subtitle: Text(_public ? 'Anyone can find and join.' : 'Only people with your profile’s Join button.', style: t.bodySmall?.copyWith(color: muted)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _everyoneDjs,
              activeTrackColor: VyntColors.magenta,
              onChanged: (v) => setState(() => _everyoneDjs = v),
              title: Text('Everyone can DJ', style: t.titleMedium),
              subtitle: Text(_everyoneDjs ? 'Anyone in the room can play, skip and queue songs.' : 'Only you control playback. Others can queue songs.',
                  style: t.bodySmall?.copyWith(color: muted)),
            ),
            const SizedBox(height: VyntSpace.lg),
            LoadingButton(label: 'Open room', loading: _creating, onPressed: _create),
            const SizedBox(height: VyntSpace.lg),
          ],
        ),
      ),
    );
  }
}
