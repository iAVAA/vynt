import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/music_models.dart';
import '../../../services/uploads.dart';
import '../../../state/feed_controller.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/pressable.dart';
import '../../widgets/vinyl.dart';
import 'track_picker.dart';

/// Share a track: pick it, add a line about it, optionally a photo.
class ComposeSheet extends StatefulWidget {
  const ComposeSheet({super.key, this.initialTrack});
  final Track? initialTrack;

  @override
  State<ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<ComposeSheet> {
  late Track? _track = widget.initialTrack;
  final _caption = TextEditingController();
  Uint8List? _photo;
  bool _posting = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) setState(() => _photo = bytes);
  }

  Future<void> _post() async {
    final me = context.read<Session>().me;
    if (me == null || _track == null) return;
    setState(() => _posting = true);
    try {
      String? photoUrl;
      if (_photo != null) photoUrl = await context.read<Uploads>().postPhoto(me.uid, _photo!);
      if (!mounted) return;
      await context.read<FeedController>().publish(me: me, caption: _caption.text, track: _track, photoUrl: photoUrl);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Posted');
    } catch (e) {
      if (mounted) showToast(context, 'Couldn’t post. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final height = MediaQuery.sizeOf(context).height * 0.92;

    return SizedBox(
      height: height,
      child: AnimatedSwitcher(
        duration: VyntMotion.of(context, VyntMotion.medium),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: c),
        ),
        child: _track == null
            ? Column(
                key: const ValueKey('pick'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.lg),
                    child: Text('What are you\nlistening to?', style: t.headlineLarge),
                  ),
                  Expanded(child: TrackPicker(onPicked: (tr) => setState(() => _track = tr))),
                ],
              )
            : Padding(
                key: const ValueKey('write'),
                padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                  children: [
                    Row(
                      children: [
                        Text('New post', style: t.headlineSmall),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setState(() => _track = null),
                          style: TextButton.styleFrom(foregroundColor: muted),
                          child: const Text('Change song'),
                        ),
                      ],
                    ),
                    const SizedBox(height: VyntSpace.lg),
                    VinylSleeve(track: _track!, size: 150, out: 0.35),
                    const SizedBox(height: VyntSpace.lg),
                    Text(_track!.title, style: t.headlineSmall),
                    Text(_track!.artist, style: t.bodyMedium?.copyWith(color: muted)),
                    const SizedBox(height: VyntSpace.xl),
                    TextField(
                      controller: _caption,
                      maxLength: 2200,
                      minLines: 2,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Why this one? (optional)'),
                    ),
                    const SizedBox(height: VyntSpace.sm),
                    if (_photo == null)
                      OutlinedButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Add a photo'),
                      )
                    else
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(VyntRadii.md),
                            child: Image.memory(_photo!, height: 220, width: double.infinity, fit: BoxFit.cover, cacheHeight: 600),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Pressable(
                              onTap: () => setState(() => _photo = null),
                              semanticLabel: 'Remove photo',
                              child: const CircleAvatar(
                                radius: 16,
                                backgroundColor: Colors.black54,
                                child: Icon(Icons.close_rounded, size: 18, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: VyntSpace.xl),
                    LoadingButton(label: 'Post', loading: _posting, onPressed: _post),
                    const SizedBox(height: VyntSpace.xxl),
                  ],
                ),
              ),
      ),
    );
  }
}
