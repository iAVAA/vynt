import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../theme/tokens.dart';
import 'cover_art.dart';

/// Profile picture, or initials on a tinted disc. A magenta ring marks people
/// who are listening to something right now.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.user, this.size = 40, this.showLive = false});

  final AppUser? user;
  final double size;
  final bool showLive;

  @override
  Widget build(BuildContext context) {
    final u = user;
    final live = showLive && (u?.nowPlaying?.isFresh ?? false);
    final initials = (u?.displayName.trim().isNotEmpty ?? false)
        ? u!.displayName.trim().characters.first.toUpperCase()
        : '•';
    final inner = u?.photoUrl != null
        ? CoverArt(url: u!.photoUrl, size: size, circle: true, seed: u.uid)
        : Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: HSLColor.fromAHSL(1, 262 + ((u?.uid.hashCode ?? 0) % 70).abs().toDouble(), 0.42, 0.4).toColor(),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(
                fontFamily: VyntFonts.display,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.4,
                color: Colors.white,
                height: 1,
              ),
            ),
          );
    if (!live) return Semantics(label: u?.displayName, child: inner);
    return Semantics(
      label: '${u?.displayName}, listening now',
      child: Container(
        padding: EdgeInsets.all(size * 0.06),
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: VyntColors.brandGradient),
        child: Container(
          padding: EdgeInsets.all(size * 0.05),
          decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).scaffoldBackgroundColor),
          child: inner,
        ),
      ),
    );
  }
}
