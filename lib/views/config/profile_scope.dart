import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileScopeHeader extends ConsumerWidget {
  const ProfileScopeHeader(this.profileId, {super.key});

  final int profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(
      profileProvider(profileId).select((profile) => profile?.realLabel ?? ''),
    );
    return Row(
      children: [
        const GlyphIcon(AppGlyphs.profiles),
        Expanded(
          child: ListFooter(
            text: '$name · ${context.appLocalizations.profileScope}',
          ),
        ),
      ],
    );
  }
}
