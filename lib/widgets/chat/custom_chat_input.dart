import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:vynt/models/track_catalog.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Callbacks typedefs
// ─────────────────────────────────────────────────────────────────────────────
typedef OnSendText = void Function(String text);
typedef OnSendAudio = void Function(String path, int durationMs);
typedef OnSendImage = void Function(String path);
typedef OnSendFile = void Function(String path, String name, String? mimeType);
typedef OnSendTrack = void Function(TrackItem track);

// ─────────────────────────────────────────────────────────────────────────────
// CustomChatInput
// ─────────────────────────────────────────────────────────────────────────────
class CustomChatInput extends StatefulWidget {
  final OnSendText onSendText;
  final OnSendAudio onSendAudio;
  final OnSendImage onSendImage;
  final OnSendFile onSendFile;
  final OnSendTrack onSendTrack;

  const CustomChatInput({
    super.key,
    required this.onSendText,
    required this.onSendAudio,
    required this.onSendImage,
    required this.onSendFile,
    required this.onSendTrack,
  });

  @override
  State<CustomChatInput> createState() => _CustomChatInputState();
}

enum _Mode { idle, typing, recording }

class _CustomChatInputState extends State<CustomChatInput>
    with TickerProviderStateMixin {
  // ── Controllers ──────────────────────────────────────────────────────────
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final AudioRecorder _recorder = AudioRecorder();

  // ── State ─────────────────────────────────────────────────────────────────
  _Mode _mode = _Mode.idle;

  // Recording
  Duration _recDuration = Duration.zero;
  Timer? _recTimer;

  // ── Animations ────────────────────────────────────────────────────────────
  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  late final Animation<double> _pulseAnim =
      Tween<double>(begin: 0.8, end: 1.2).animate(
    CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
  );

  // Waveform animation
  late final AnimationController _waveCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      final next = _text.text.isEmpty ? _Mode.idle : _Mode.typing;
      if (_mode != _Mode.recording && _mode != next) {
        setState(() => _mode = next);
      }
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _recorder.dispose();
    _recTimer?.cancel();
    _pulseCtrl.dispose();
    _waveCtrl.dispose();
    super.dispose();
  }

  // ── Recording ─────────────────────────────────────────────────────────────
  Future<void> _startRecording() async {
    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) return;

    HapticFeedback.mediumImpact();
    _focus.unfocus();

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
      path: path,
    );

    _recDuration = Duration.zero;
    _recTimer =
        Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recDuration += const Duration(seconds: 1));
    });

    setState(() => _mode = _Mode.recording);
  }

  Future<void> _stopRecording({bool cancel = false}) async {
    _recTimer?.cancel();
    _recTimer = null;

    final path = await _recorder.stop();
    setState(() => _mode = _Mode.idle);

    if (!cancel && path != null && _recDuration.inSeconds >= 1) {
      HapticFeedback.lightImpact();
      widget.onSendAudio(path, _recDuration.inMilliseconds);
    } else if (path != null) {
      try {
        File(path).deleteSync();
      } catch (_) {}
    }
  }

  // ── Send text ─────────────────────────────────────────────────────────────
  void _sendText() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    widget.onSendText(t);
    HapticFeedback.lightImpact();
  }

  // ── Track picker sheet ────────────────────────────────────────────────────
  Future<void> _showTrackPicker() async {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final chosen = await showModalBottomSheet<TrackItem>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: cs.secondary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              'Send a Song',
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 300,
              child: ListView.builder(
                itemCount: kSampleTracks.length,
                itemBuilder: (_, index) {
                  final track = kSampleTracks[index];
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        track.coverAsset,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                    title: Text(
                      track.title,
                      style: TextStyle(
                        color: tt.bodyLarge?.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      track.artist,
                      style: TextStyle(color: tt.bodySmall?.color),
                    ),
                    trailing: Icon(
                      Icons.send_rounded,
                      color: cs.tertiary,
                      size: 18,
                    ),
                    onTap: () => Navigator.pop(sheetCtx, track),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      widget.onSendTrack(chosen);
      HapticFeedback.lightImpact();
    }
  }

  // ── Attachment sheet ──────────────────────────────────────────────────────
  Future<void> _showAttachments() async {
    _focus.unfocus();
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (_) => _AttachmentSheet(
        onSong: _showTrackPicker,
        onPhoto: () async {
          final img = await ImagePicker()
              .pickImage(source: ImageSource.gallery, imageQuality: 85);
          if (img != null) widget.onSendImage(img.path);
        },
        onCamera: () async {
          final img = await ImagePicker()
              .pickImage(source: ImageSource.camera, imageQuality: 85);
          if (img != null) widget.onSendImage(img.path);
        },
        onVideo: () async {
          final v = await ImagePicker()
              .pickVideo(source: ImageSource.gallery);
          if (v != null) widget.onSendFile(v.path, v.name, 'video/mp4');
        },
        onFile: () async {
          final files = await FilePicker.pickFiles();
          if (files.isNotEmpty) {
            final f = files.first;
            if (f.path != null) {
              widget.onSendFile(f.path!, f.name,
                  f.extension != null ? 'application/${f.extension}' : null);
            }
          }
        },
        onAudio: () async {
          final files = await FilePicker.pickFiles(
              type: FileType.audio);
          if (files.isNotEmpty) {
            final f = files.first;
            if (f.path != null) {
              widget.onSendFile(
                  f.path!, f.name, 'audio/${f.extension ?? 'mp3'}');
            }
          }
        },
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  String _fmtDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: cs.secondary,
          border: Border(
            top: BorderSide(
              color: cs.onSurface.withValues(alpha: 0.08),
              width: 0.5,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) =>
              FadeTransition(opacity: anim, child: child),
          child: _mode == _Mode.recording
              ? _buildRecordingRow(cs, tt)
              : _buildNormalRow(cs, tt),
        ),
      ),
    );
  }

  // ── Normal row ────────────────────────────────────────────────────────────
  Widget _buildNormalRow(ColorScheme cs, TextTheme tt) {
    return Row(
      key: const ValueKey('normal'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // ── + button ──────────────────────────────────────────────────────
        _CircleButton(
          onTap: _showAttachments,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.tertiary, cs.tertiary.withValues(alpha: 0.7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(Icons.add_rounded, color: Colors.white, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // ── Text field ────────────────────────────────────────────────────
        Expanded(
          child: Container(
            constraints: const BoxConstraints(maxHeight: 130),
            decoration: BoxDecoration(
              color: cs.surface.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: cs.onSurface.withValues(alpha: 0.1),
                width: 0.5,
              ),
            ),
            child: TextField(
              controller: _text,
              focusNode: _focus,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                color: tt.bodyLarge?.color,
                fontSize: 15,
                decoration: TextDecoration.none,
              ),
              decoration: InputDecoration(
                hintText: 'Message…',
                hintStyle: TextStyle(
                  color: tt.bodySmall?.color?.withValues(alpha: 0.55),
                  fontSize: 15,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                isDense: true,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // ── Mic ↔ Send ────────────────────────────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: anim,
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: _mode == _Mode.typing
              ? _CircleButton(
                  key: const ValueKey('send'),
                  onTap: _sendText,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [cs.tertiary, cs.tertiary.withValues(alpha: 0.75)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                )
              : _CircleButton(
                  key: const ValueKey('mic'),
                  onTap: _startRecording,
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.55),
                      border: Border.all(
                        color: cs.onSurface.withValues(alpha: 0.15),
                        width: 0.5,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.mic_none_rounded,
                        color: tt.bodyLarge?.color,
                        size: 22,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  // ── Recording row ─────────────────────────────────────────────────────────
  Widget _buildRecordingRow(ColorScheme cs, TextTheme tt) {
    return Row(
      key: const ValueKey('recording'),
      children: [
        // Cancel button
        GestureDetector(
          onTap: () => _stopRecording(cancel: true),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.red.withValues(alpha: 0.15),
              border: Border.all(color: Colors.red.withValues(alpha: 0.5), width: 1),
            ),
            child: const Icon(
              CupertinoIcons.xmark,
              color: Colors.red,
              size: 18,
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Waveform + timer
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: cs.tertiary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: cs.tertiary.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated waveform
                AnimatedBuilder(
                  animation: _waveCtrl,
                  builder: (_, _) => _AnimatedWaveform(
                    animation: _waveCtrl,
                    color: cs.tertiary,
                  ),
                ),
                const SizedBox(width: 10),
                // Pulsing red dot
                ScaleTransition(
                  scale: _pulseAnim,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _fmtDuration(_recDuration),
                  style: TextStyle(
                    color: tt.bodyLarge?.color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Stop & send button
        GestureDetector(
          onTap: () => _stopRecording(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [cs.tertiary, cs.tertiary.withValues(alpha: 0.7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.send_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

class _CircleButton extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const _CircleButton({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(width: 40, height: 40, child: child),
    );
  }
}

/// Animated waveform bars for the recording mode.
class _AnimatedWaveform extends StatelessWidget {
  final Animation<double> animation;
  final Color color;

  static const _barHeights = [6.0, 14.0, 20.0, 16.0, 24.0, 18.0, 12.0, 20.0, 16.0, 10.0];

  const _AnimatedWaveform({required this.animation, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(_barHeights.length, (i) {
        final phase = (animation.value + i * 0.15) % 1.0;
        final h = 4.0 + _barHeights[i] * (0.4 + 0.6 * math.sin(phase * math.pi));
        return AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          width: 3,
          height: h,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Attachment bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

class _AttachmentSheet extends StatelessWidget {
  final VoidCallback onSong;
  final VoidCallback onPhoto;
  final VoidCallback onCamera;
  final VoidCallback onVideo;
  final VoidCallback onFile;
  final VoidCallback onAudio;

  const _AttachmentSheet({
    required this.onSong,
    required this.onPhoto,
    required this.onCamera,
    required this.onVideo,
    required this.onFile,
    required this.onAudio,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final options = [
      _AttachOption(
        icon: CupertinoIcons.music_note_2,
        label: 'Song',
        color: cs.tertiary,
        onTap: () { Navigator.pop(context); onSong(); },
      ),
      _AttachOption(
        icon: CupertinoIcons.photo_on_rectangle,
        label: 'Photo',
        color: const Color(0xFF4FBBFF),
        onTap: () { Navigator.pop(context); onPhoto(); },
      ),
      _AttachOption(
        icon: CupertinoIcons.camera_fill,
        label: 'Camera',
        color: const Color(0xFF34C759),
        onTap: () { Navigator.pop(context); onCamera(); },
      ),
      _AttachOption(
        icon: CupertinoIcons.video_camera_solid,
        label: 'Video',
        color: const Color(0xFFFF3B30),
        onTap: () { Navigator.pop(context); onVideo(); },
      ),
      _AttachOption(
        icon: CupertinoIcons.folder_fill,
        label: 'File',
        color: const Color(0xFFFF9500),
        onTap: () { Navigator.pop(context); onFile(); },
      ),
      _AttachOption(
        icon: CupertinoIcons.music_note,
        label: 'Audio',
        color: const Color(0xFFAF52DE),
        onTap: () { Navigator.pop(context); onAudio(); },
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: cs.secondary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 20),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Share',
            style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          // Grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Wrap(
              spacing: 20,
              runSpacing: 20,
              alignment: WrapAlignment.center,
              children: options
                  .map((o) => _AttachTile(option: o))
                  .toList(),
            ),
          ),
          const SizedBox(height: 24),
          // Cancel
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: tt.bodyLarge?.color,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(top: false, child: const SizedBox.shrink()),
        ],
      ),
    );
  }
}

class _AttachOption {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _AttachOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}

class _AttachTile extends StatelessWidget {
  final _AttachOption option;

  const _AttachTile({required this.option});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: option.onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: option.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: option.color.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Icon(option.icon, color: option.color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              option.label,
              style: TextStyle(
                color: tt.bodyMedium?.color,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
