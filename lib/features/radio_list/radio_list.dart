import 'package:flutter/material.dart';
import 'package:radiozeit/app/widgets/error_load.dart';
import 'package:radiozeit/app/widgets/shimmer.dart';
import 'package:radiozeit/data/model/now_playing.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/data/model/station_groups.dart';
import 'package:radiozeit/features/radio_list/radio_list_item.dart';
import 'package:radiozeit/features/radio_list/widget/radio_list_group.dart';
import 'package:radiozeit/features/radio_list/widget/radio_not_found_info.dart';

class RadioList extends StatelessWidget {
  final List<AppRadio> list;
  final List<String> favorites;
  final String error;
  final bool shrinkWrap;
  final bool isLoading;
  final ScrollPhysics? physics;
  final Future Function()? reload;
  final Function(AppRadio,bool) setFavorite;
  final Function(AppRadio) openRadio;

  /// Who currently has each aggregated station's stream, keyed by EPG slug.
  /// Arrives after the list itself, so rows render without it.
  final Map<String, NowPlaying> nowPlaying;

  /// Shimmer rows shown while loading.
  final int placeholderCount;

  /// Append the "station missing?" info below the last row. Off when the
  /// list is one section of a longer page that places its own footer.
  final bool showNotFoundInfo;

  /// Show members under their aggregated station instead of as rows of their
  /// own. For browsing; a search or the favourites keep every station on its
  /// own row, since there the listener is after that station by name.
  final bool foldMembers;

  const RadioList({super.key,
    required this.list,
    this.error ="",
    required this.isLoading,
    this.reload, required this.favorites, required this.setFavorite, required this.openRadio, this.shrinkWrap = false, this.physics, this.nowPlaying = const {}, this.placeholderCount = 10, this.showNotFoundInfo = true, this.foldMembers = false});


  @override
  Widget build(BuildContext context) {

    if(isLoading) {
      return Shimmer(
        child: ListView.separated(
          shrinkWrap: shrinkWrap,
          physics: physics,
          itemBuilder: (context, index) {
            return ShimmerLoading(child: RadioListItem.placeholder());
          },
          separatorBuilder: (context, index) => const SizedBox(height: 16,),
          itemCount: placeholderCount,
          padding: const EdgeInsets.all(16),
        ),
      );
    }

    if(list.isEmpty && error.isNotEmpty && reload != null) {
      return ErrorLoad(error: error, load: () => reload!(),);
    }
    if(reload != null) {
      return RefreshIndicator(
        onRefresh: reload!,
        color: Theme.of(context).colorScheme.onBackground,
        child: _content(),
      );
    } else {
      return _content();
    }

  }

  _content() {
    // Once per list, not once per row: a getter here read as free and was
    // rebuilding the whole index for every aggregated station on screen.
    final byEpgPrefix = NowPlaying.byEpgPrefix(list);
    final groups = foldMembers ? StationGroups.of(list) : null;
    final rows = groups?.topLevel ?? list;

    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemBuilder: (context, index) {
        if(index == rows.length) {
          return Padding(
            padding: const EdgeInsets.all(32.0),
            child: RadioNotFoundInfo(),
          );
        }
        var radio = rows[index];
        var isFavorite = favorites.contains(radio.id);
        var onAir = nowPlaying[radio.epgPrefix];
        if (groups != null && radio.members.isNotEmpty) {
          return RadioListGroup(
            // Keeps a group open across the rebuilds that now-playing and
            // favourite changes cause.
            key: ValueKey(radio.id),
            radio: radio,
            members: groups.membersOf(radio),
            favorites: favorites,
            setFavorite: setFavorite,
            openRadio: openRadio,
            nowPlaying: onAir,
            nowPlayingStudio: onAir?.studioOf(radio, byEpgPrefix),
          );
        }
        return RadioListItem(
          radio: radio,
          isFavorite: isFavorite,
          toggleFavorite: () => setFavorite(radio,!isFavorite),
          openRadio: () => openRadio(radio),
          nowPlaying: onAir,
          nowPlayingStudio: onAir?.studioOf(radio, byEpgPrefix),
        );
      },
      separatorBuilder: (context, index) => const SizedBox(height: 16,),
      itemCount: rows.length + (showNotFoundInfo ? 1 : 0),
      padding: const EdgeInsets.symmetric(vertical: 16),
    );
  }
}
