import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../data/users_repo.dart';
import '../../../services/uploads.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../auth/profile_setup_screen.dart';
import '../compose/track_picker.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.user});
  final AppUser user;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _username = TextEditingController(text: widget.user.username);
  late final _bio = TextEditingController(text: widget.user.bio ?? '');
  late Track? _favorite = widget.user.favoriteTrack;
  Uint8List? _photo;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, maxHeight: 800, imageQuality: 85);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (mounted) setState(() => _photo = bytes);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final users = context.read<UsersRepo>();
    try {
      final username = _username.text.trim().toLowerCase();
      if (username != widget.user.username && !await users.isUsernameAvailable(username, exceptUid: widget.user.uid)) {
        if (mounted) showToast(context, '@$username is taken. Try another.');
        return;
      }
      String? photoUrl;
      if (_photo != null && mounted) photoUrl = await context.read<Uploads>().avatar(widget.user.uid, _photo!);
      await users.update(
        widget.user.uid,
        name: _name.text,
        username: username,
        bio: _bio.text,
        photoUrl: photoUrl,
        favoriteTrack: _favorite,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Profile saved');
    } catch (_) {
      if (mounted) showToast(context, 'Couldn’t save your profile. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(VyntSpace.page),
          children: [
            Center(
              child: Pressable(
                onTap: _pickPhoto,
                semanticLabel: 'Change profile photo',
                child: Column(
                  children: [
                    _photo != null
                        ? ClipOval(child: Image.memory(_photo!, width: 104, height: 104, fit: BoxFit.cover, cacheWidth: 312))
                        : Avatar(user: widget.user, size: 104),
                    const SizedBox(height: 10),
                    Text('Change photo', style: t.labelLarge?.copyWith(color: VyntColors.magenta)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: VyntSpace.xl),
            _Label('Name'),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v ?? '').trim().isEmpty ? 'Add your name.' : null,
            ),
            const SizedBox(height: VyntSpace.lg),
            _Label('Username'),
            TextFormField(
              controller: _username,
              autocorrect: false,
              decoration: const InputDecoration(prefixText: '@'),
              validator: (v) => usernamePattern.hasMatch((v ?? '').trim().toLowerCase())
                  ? null
                  : '3–20 characters: letters, numbers, dots and underscores.',
            ),
            const SizedBox(height: VyntSpace.lg),
            _Label('Bio'),
            TextFormField(
              controller: _bio,
              maxLength: 160,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'What do you listen to?'),
            ),
            const SizedBox(height: VyntSpace.md),
            _Label('On repeat'),
            Pressable(
              onTap: () => sheet(
                context,
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.85,
                  child: TrackPicker(
                    hint: 'Search for your song right now',
                    onPicked: (tr) {
                      Navigator.pop(context);
                      setState(() => _favorite = tr);
                    },
                  ),
                ),
                full: true,
              ),
              semanticLabel: 'Choose the song you have on repeat',
              child: Container(
                padding: const EdgeInsets.all(VyntSpace.md),
                decoration: BoxDecoration(
                  border: Border.all(color: VyntPalette.of(context).line),
                  borderRadius: BorderRadius.circular(VyntRadii.md),
                ),
                child: Row(
                  children: [
                    if (_favorite != null) ...[
                      CoverArt(url: _favorite!.thumb, size: 44, seed: _favorite!.title),
                      const SizedBox(width: VyntSpace.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_favorite!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                          Text(_favorite!.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                        ]),
                      ),
                    ] else
                      Expanded(child: Text('Pick a song for your profile', style: t.bodyMedium?.copyWith(color: muted))),
                    Icon(Icons.chevron_right_rounded, color: muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: VyntSpace.xxl),
            LoadingButton(label: 'Save', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, left: 4),
        child: Text(text, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: VyntPalette.of(context).textMuted)),
      );
}
