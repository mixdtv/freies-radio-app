import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:radiozeit/data/model/now_playing.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/data/model/station_groups.dart';
import 'package:radiozeit/features/radio_list/radio_list_item.dart';
import 'package:radiozeit/utils/extensions.dart';

/// An aggregated station's row with its members folded underneath.
///
/// Closed until asked: the members are what the parent broadcasts, so the
/// parent is what the list leads with.
class RadioListGroup extends StatefulWidget {
  final AppRadio radio;
  final List<MemberEntry> members;
  final List<String> favorites;
  final Function(AppRadio, bool) setFavorite;
  final Function(AppRadio) openRadio;
  final NowPlaying? nowPlaying;
  final RadioMember? nowPlayingStudio;

  const RadioListGroup({
    super.key,
    required this.radio,
    required this.members,
    required this.favorites,
    required this.setFavorite,
    required this.openRadio,
    this.nowPlaying,
    this.nowPlayingStudio,
  });

  @override
  State<RadioListGroup> createState() => _RadioListGroupState();
}

class _RadioListGroupState extends State<RadioListGroup> {
  // Starts as the backend says; the listener's toggles win from then on.
  late bool _expanded = widget.radio.membersExpanded;

  @override
  Widget build(BuildContext context) {
    final radio = widget.radio;
    final isFavorite = widget.favorites.contains(radio.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioListItem(
          radio: radio,
          isFavorite: isFavorite,
          toggleFavorite: () => widget.setFavorite(radio, !isFavorite),
          openRadio: () => widget.openRadio(radio),
          nowPlaying: widget.nowPlaying,
          nowPlayingStudio: widget.nowPlayingStudio,
          toggleMembers: () => setState(() => _expanded = !_expanded),
          membersExpanded: _expanded,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in widget.members) _member(entry),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _member(MemberEntry entry) {
    final station = entry.station;
    if (station == null) return MemberListItem(member: entry.member);
    final isFavorite = widget.favorites.contains(station.id);
    return MemberListItem(
      member: entry.member,
      station: station,
      isFavorite: isFavorite,
      toggleFavorite: () => widget.setFavorite(station, !isFavorite),
      openRadio: () => widget.openRadio(station),
    );
  }
}

/// One member under its parent, indented to read as part of it.
///
/// A member without a [station] — a guest, or one the list does not carry —
/// has nothing to play, so it is shown dimmed and does not react to taps.
class MemberListItem extends StatelessWidget {
  final RadioMember member;
  final AppRadio? station;
  final bool isFavorite;
  final Function()? toggleFavorite;
  final Function()? openRadio;

  static const double _logoSize = 44;

  const MemberListItem({
    super.key,
    required this.member,
    this.station,
    this.isFavorite = false,
    this.toggleFavorite,
    this.openRadio,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = Theme.of(context).colorScheme.onBackground;
    final playable = station != null;
    // The member's own station carries a thumbnail sized for a list row; the
    // member entry only has the full logo, which is all a guest offers.
    final logo = station?.thumbnail.isNotEmpty == true
        ? station!.thumbnail
        : member.logo;
    final logoBg = station?.iconColor.isNotEmpty == true
        ? station!.iconColor
        : member.logoBgColor;

    final row = Padding(
      // Indented so the members read as belonging to the row above.
      padding: const EdgeInsets.only(left: 40, right: 6, top: 4, bottom: 4),
      child: Row(
        children: [
          Container(
            width: _logoSize,
            height: _logoSize,
            padding: const EdgeInsets.all(2),
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: CustomColor.parseCss(logoBg) ?? Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
            child: logo.isEmpty
                ? null
                : CachedNetworkImage(
                    imageUrl: logo,
                    fit: BoxFit.contain,
                    errorWidget: (context, url, error) => const SizedBox.shrink(),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              member.name,
              style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 16),
          if (playable)
            InkWell(
              onTap: toggleFavorite,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: isFavorite
                      ? SvgPicture.asset("assets/icons/ic_favorite_fill.svg", color: color)
                      : SvgPicture.asset("assets/icons/ic_favorite.svg", color: color),
                ),
              ),
            )
          else
            // Keeps the name column the same width as on playable rows.
            const SizedBox(width: 44),
        ],
      ),
    );

    if (!playable) return Opacity(opacity: 0.5, child: row);
    return InkWell(onTap: openRadio, child: row);
  }
}
