import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:radiozeit/app/widgets/shimmer.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/l10n/app_localizations.dart';
import 'package:radiozeit/utils/extensions.dart';

class RadioListItemBig extends StatelessWidget {
  final AppRadio radio;
  final bool isFavorite;
  final Function() toggleFavorite;
  final Function() openRadio;

  /// Shows and hides the member cards after this one; null for a station
  /// without members or a list that does not fold them.
  final Function()? toggleMembers;
  final bool membersExpanded;

  const RadioListItemBig({super.key, required this.radio, required this.isFavorite, required this.toggleFavorite, required this.openRadio, this.toggleMembers, this.membersExpanded = false});



  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        InkWell(
          onTap: openRadio,
          child: Container(
            width: 150,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
             color: isDark ? Color(0xff2B282F) : Colors.white,
             borderRadius: BorderRadius.circular(6)
           ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 126,
                  height: 126,
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                      color: CustomColor.parseCss(radio.iconColor) ?? Theme.of(context).colorScheme.onSurface,
                      borderRadius: BorderRadius.circular(4)
                  ),
                  child: CachedNetworkImage(
                    imageUrl: radio.thumbnail,
                    width: 126,
                    height: 126,
                    errorWidget: (context, url, error) => Container(
                      width: 126,
                      height: 126,
                      decoration: BoxDecoration(
                          color: Colors.grey,
                          borderRadius: BorderRadius.circular(4)
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16,),

                Text(radio.name,
                      maxLines: 1,
                      style: textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w700)),

                Text(radio.tags.join(", "),
                  maxLines:1,
                  style: textTheme.bodySmall?.copyWith(color: textTheme.bodySmall?.color?.withOpacity(0.5)),
                ),
              ],
            ),
          ),
        ),
        Positioned(
            top:0,
            right: 0,
            child:  InkWell(
          onTap: toggleFavorite,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10,horizontal: 10),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: isFavorite
                  ? SvgPicture.asset("assets/icons/ic_favorite_fill.svg",color: Theme.of(context).colorScheme.onBackground,)
                  : SvgPicture.asset("assets/icons/ic_favorite.svg",color: Theme.of(context).colorScheme.onBackground,),
            ),
          ),
        )),
        if (toggleMembers != null)
          Positioned(
            bottom: 0,
            right: 0,
            child: _membersToggle(context),
          ),
      ],
    );
  }

  Widget _membersToggle(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Its own node: merged into the row, the tap would open the station.
    return Semantics(
      container: true,
      button: true,
      expanded: membersExpanded,
      label: membersExpanded
          ? l10n.radio_list_hide_members
          : l10n.radio_list_show_members,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggleMembers,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("${radio.members.length}", style: Theme.of(context).textTheme.bodySmall),
              AnimatedRotation(
                turns: membersExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.expand_more, color: Theme.of(context).colorScheme.onBackground),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A member with no station to play: same footprint as a station card so
  /// the grid stays even, dimmed and inert.
  static Widget guest(BuildContext context, RadioMember member) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Opacity(
      opacity: 0.5,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Color(0xff2B282F) : Colors.white,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 126,
              height: 126,
              padding: const EdgeInsets.all(8),
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: CustomColor.parseCss(member.logoBgColor) ?? Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: member.logo.isEmpty
                  ? null
                  : CachedNetworkImage(
                      imageUrl: member.logo,
                      fit: BoxFit.contain,
                      errorWidget: (context, url, error) => const SizedBox.shrink(),
                    ),
            ),
            Text(member.name,
                maxLines: 1,
                style: textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w700)),
            // Matches the genre line of a station card, so heights agree.
            Text(" ", maxLines: 1, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }


  static Widget placeholder(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: isDark ? Color(0xff2B282F) : Colors.white,
          borderRadius: BorderRadius.circular(6)
      ),
      child: ShimmerLoading(
        child: Column(
          children: [
            Container(
              width: 126,
              height: 126,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4)
              ),
            ),
            const SizedBox(width: 16,),
            const SizedBox(height: 5,),
            Container(
                width: Random().nextInt(100) + 50,
                height: 16,
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2)
                )
            ),
            const SizedBox(height: 5,),
            Container(
                width: Random().nextInt(150) + 50,
                height: 10,
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2)
                )
            ),

          ],
        ),
      ),
    );
  }

}
