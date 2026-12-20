import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/music_catalog.dart';
import '../../../data/music_models.dart';
import '../../../services/player_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/track_tile.dart';

/// Search the catalog and pick a track. Shows today's top tracks before you
/// type, and what you're playing right now at the top.
class TrackPicker extends StatefulWidget {
  const TrackPicker({super.key, required this.onPicked, this.hint = 'Search songs or artists'});
  final ValueChanged<Track> onPicked;
  final String hint;

  @override
  State<TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<TrackPicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  late final MusicCatalog _catalog = context.read<MusicCatalog>();
  late Future<List<Track>> _results = _catalog.topTracks(limit: 25);
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() {
        _searching = v.trim().isNotEmpty;
        _results = _searching ? _catalog.searchTracks(v) : _catalog.topTracks(limit: 25);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final current = context.read<PlayerService>().track;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
          child: TextField(
            controller: _q,
            autofocus: false,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _q.clear();
                        _onChanged('');
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(height: VyntSpace.sm),
        Expanded(
          child: FutureBuilder<List<Track>>(
            future: _results,
            builder: (context, snap) {
              if (snap.hasError) {
                return EmptyState(
                  compact: true,
                  icon: Icons.wifi_off_rounded,
                  title: 'Search isn’t reachable',
                  message: 'Check your connection and try again.',
                  actionLabel: 'Try again',
                  onAction: () => _onChanged(_q.text),
                );
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!;
              if (list.isEmpty) {
                return EmptyState(compact: true, icon: Icons.search_off_rounded, title: 'No songs match “${_q.text.trim()}”');
              }
              return ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (!_searching && current != null) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.md, VyntSpace.page, 4),
                      child: Text('Playing now', style: t.labelMedium?.copyWith(color: VyntPalette.of(context).textMuted)),
                    ),
                    TrackTile(track: current, onTap: () => widget.onPicked(current), trailing: _pick(current)),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.md, VyntSpace.page, 4),
                    child: Text(_searching ? 'Songs' : 'Top songs today',
                        style: t.labelMedium?.copyWith(color: VyntPalette.of(context).textMuted)),
                  ),
                  for (final tr in list) TrackTile(track: tr, onTap: () => widget.onPicked(tr), trailing: _pick(tr)),
                  const SizedBox(height: 40),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _pick(Track tr) => IconButton(
        tooltip: 'Preview',
        onPressed: () => context.read<PlayerService>().toggle(tr),
        icon: Icon(Icons.play_circle_outline_rounded, color: VyntPalette.of(context).textMuted),
      );
}
