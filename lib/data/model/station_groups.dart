import 'package:radiozeit/data/model/radio.dart';

/// One row under an aggregated station: the member as the parent lists it,
/// and its own station when that is in the list and can be tuned to.
class MemberEntry {
  final RadioMember member;

  /// Null for a guest, which has no station of its own, and for a member
  /// whose station the current list does not carry — one outside the
  /// location filter, or hidden with `showInApp: false`.
  final AppRadio? station;

  const MemberEntry(this.member, this.station);
}

/// Folds members under the aggregated stations they belong to.
///
/// FRBB Berlin and Radiokombinat list stations that also broadcast on their
/// own. Browsing shows them once, under their parent, rather than a second
/// time at the top level. A station stays at the top level when no parent of
/// it is in the list, so a location filter that drops FRBB Berlin does not
/// make Pi Radio vanish with it. A station flagged [AppRadio.listSeparately]
/// shows in both places: under its parent and on its own row.
class StationGroups {
  /// The rows to show at the top level, in the order of the given list.
  final List<AppRadio> topLevel;

  final Map<String, AppRadio> _byPrefix;

  StationGroups._(this.topLevel, this._byPrefix);

  factory StationGroups.of(List<AppRadio> list) {
    final byPrefix = {for (final radio in list) radio.prefix: radio};
    final folded = <String>{};
    for (final parent in list) {
      for (final member in parent.members) {
        // A station listing itself must not fold itself away.
        if (member.prefix.isNotEmpty && member.prefix != parent.prefix) {
          folded.add(member.prefix);
        }
      }
    }
    final topLevel = list
        .where((r) => r.listSeparately || !folded.contains(r.prefix))
        .toList();
    return StationGroups._(topLevel, byPrefix);
  }

  /// [parent]'s members by name, each with its own station where there is one.
  ///
  /// Alphabetical rather than the order the admin keeps, so a listener
  /// scanning for a name finds it where they expect.
  List<MemberEntry> membersOf(AppRadio parent) {
    final entries = parent.members
        .map((m) => MemberEntry(
              m,
              m.prefix.isEmpty || m.prefix == parent.prefix
                  ? null
                  : _byPrefix[m.prefix],
            ))
        .toList();
    entries.sort((a, b) =>
        a.member.name.toLowerCase().compareTo(b.member.name.toLowerCase()));
    return entries;
  }
}
