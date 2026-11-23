import 'package:flutter/material.dart';
import 'package:radiozeit/app/widgets/error_load.dart';
import 'package:radiozeit/app/widgets/shimmer.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/data/model/station_groups.dart';
import 'package:radiozeit/features/radio_list/radio_list_item.dart';
import 'package:radiozeit/features/radio_list/radio_list_item_big.dart';
import 'package:radiozeit/features/radio_list/widget/radio_not_found_info.dart';

class RadioListBig extends StatefulWidget {
  final List<AppRadio> list;
  final List<String> favorites;
  final String error;
  final bool isLoading;
  final Future Function()? reload;
  final Function(AppRadio,bool) setFavorite;
  final Function(AppRadio) openRadio;

  /// Show members as cards after their aggregated station, on request,
  /// instead of as cards of their own — see [RadioList.foldMembers].
  final bool foldMembers;

  const RadioListBig({super.key,
    required this.list,
    this.error = "",
    required this.isLoading,
    this.reload, required this.favorites, required this.setFavorite, required this.openRadio, this.foldMembers = false});

  @override
  State<RadioListBig> createState() => _RadioListBigState();
}

class _RadioListBigState extends State<RadioListBig> {
  /// Ids of the aggregated stations the listener has opened or closed against
  /// their [AppRadio.membersExpanded] default. Kept as a difference rather
  /// than the open set, so a station that arrives later still starts as the
  /// backend says.
  final Set<String> _toggled = {};

  List<AppRadio> get list => widget.list;
  List<String> get favorites => widget.favorites;
  String get error => widget.error;
  bool get isLoading => widget.isLoading;
  Future Function()? get reload => widget.reload;

  @override
  Widget build(BuildContext context) {

    if(isLoading) {
      return Column(
        children: [
          Container(

            padding: const EdgeInsets.only(top: 45),
            child: Shimmer(
              child:  SizedBox(
                width: 649,
                child: Wrap(
                    runSpacing: 16,
                    spacing: 16,
                    children: List.generate(8, (index) => RadioListItemBig.placeholder(context)),
                ),

            )),
          ),
        ],
      );
    }

    if(list.isEmpty && error.isNotEmpty && reload != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 45),
        child: ErrorLoad(error: error, load: () => reload!(),),
      );
    }
    if(reload != null) {
      return RefreshIndicator(
        onRefresh: reload!,
        color: Theme.of(context).colorScheme.onBackground,
        child: _content(),
      );
    }
    return _content();

  }

  Widget _content() {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 45,horizontal: 16),
        child: Column(
          children: [
            SizedBox(
              width: 649,
              child: Wrap(
                alignment: WrapAlignment.start,
                runSpacing: 16,
                spacing: 16,
                children: _cards(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: RadioNotFoundInfo(),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _cards(BuildContext context) {
    if (!widget.foldMembers) return list.map((e) => _rowItem(e)).toList();

    final groups = StationGroups.of(list);
    final cards = <Widget>[];
    for (final radio in groups.topLevel) {
      if (radio.members.isEmpty) {
        cards.add(_rowItem(radio));
        continue;
      }
      final expanded = radio.membersExpanded != _toggled.contains(radio.id);
      cards.add(_rowItem(
        radio,
        membersExpanded: expanded,
        toggleMembers: () => setState(() {
          if (!_toggled.remove(radio.id)) _toggled.add(radio.id);
        }),
      ));
      if (!expanded) continue;
      for (final entry in groups.membersOf(radio)) {
        final station = entry.station;
        cards.add(station == null
            ? RadioListItemBig.guest(context, entry.member)
            : _rowItem(station));
      }
    }
    return cards;
  }

  Widget _rowItem(AppRadio radio, {Function()? toggleMembers, bool membersExpanded = false}) {
    var isFavorite = favorites.contains(radio.id);
    return RadioListItemBig(
      radio: radio,
      isFavorite: isFavorite,
      toggleFavorite: () => widget.setFavorite(radio,!isFavorite),
      openRadio: () => widget.openRadio(radio),
      toggleMembers: toggleMembers,
      membersExpanded: membersExpanded,
    );
  }
}
