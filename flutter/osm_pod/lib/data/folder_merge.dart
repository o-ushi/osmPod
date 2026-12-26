import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'library_store.dart';
import 'models.dart';

/// ルートの既定フォルダの種類。名前は言語ごとに違うが、同じものとして扱う。
enum DefaultFolderKind { favorites, listenLater, study, import }

/// 同じ階層の「同じフォルダ」を見つけ、2つを1つにまとめる。
/// 読み込み・iCloud 同期・起動時の片付けで同じものを使う。
///
/// 同じとみなすのは、同じ階層で名前が同じもの。ルートの既定フォルダ（お気に入り・あとで聴く・
/// 学習用・インポート）は、言語違いの名前（「Favorites」と「お気に入り」）や、前の読み込みで付いた
/// 「名前 (2)」も同じとみなす。
abstract final class FolderMerge {
  static final _copySuffix = RegExp(r' \(\d+\)$');

  static final Map<DefaultFolderKind, Set<String>> _defaultNames = {
    for (final kind in DefaultFolderKind.values)
      kind: {
        for (final language in AppLanguage.values)
          _defaultName(AppStrings(language), kind),
        // 英語の単数形（Swift 版の「お気に入り」の英語表示）も同じとみなす（2026-12-26 利用者の指示）。
        if (kind == DefaultFolderKind.favorites) ...['Favorite', 'Favourites'],
      },
  };

  static String _defaultName(AppStrings s, DefaultFolderKind kind) =>
      switch (kind) {
        DefaultFolderKind.favorites => s.defaultFolderFavorites,
        DefaultFolderKind.listenLater => s.defaultFolderListenLater,
        DefaultFolderKind.study => s.defaultFolderStudy,
        DefaultFolderKind.import => s.defaultFolderImport,
      };

  /// 「名前 (2)」の「 (2)」を除いた名前。
  static String baseName(String name) => name.replaceFirst(_copySuffix, '');

  /// 名前が既定フォルダのどれか（言語・「(n)」を問わない）なら、その種類。
  static DefaultFolderKind? kindOfName(String name) {
    final base = baseName(name);
    for (final MapEntry(:key, :value) in _defaultNames.entries) {
      if (value.contains(base)) return key;
    }
    return null;
  }

  /// ルートの既定フォルダなら、その種類。お気に入りは印でも見分ける。
  static DefaultFolderKind? kindOf(Folder folder) {
    if (!folder.isRoot) return null;
    if (folder.isFavoriteRoot) return DefaultFolderKind.favorites;
    return kindOfName(folder.name);
  }

  /// [siblings] の中で、名前 [name] のフォルダと同じとみなすもの。
  static Folder? find(
    Iterable<Folder> siblings,
    String name, {
    required bool atRoot,
  }) {
    final exact = siblings.where((f) => f.name == name).firstOrNull;
    if (exact != null || !atRoot) return exact;
    final kind = kindOfName(name);
    if (kind == null) return null;
    final matches = siblings.where((f) => kindOf(f) == kind).toList();
    return _preferred(matches);
  }

  /// 同じ種類の中で残すもの: お気に入りの印 → 「(n)」の無い名前 → 並びが前。
  static Folder? _preferred(List<Folder> folders) {
    if (folders.isEmpty) return null;
    int rank(Folder f) =>
        (f.isFavoriteRoot ? 0 : 2) + (_copySuffix.hasMatch(f.name) ? 1 : 0);
    return (folders.toList()..sort((a, b) {
          final r = rank(a).compareTo(rank(b));
          return r != 0 ? r : a.sortOrder.compareTo(b.sortOrder);
        }))
        .first;
  }

  /// [from] の中身（番組・回・子フォルダ・ピン）を [into] へ移し、[from] を消す。
  /// 子フォルダに同じ名前があれば、それも同じようにまとめる。
  static Future<void> mergeInto(
    LibraryStore store,
    Folder from,
    Folder into,
  ) async {
    if (from.id == into.id) return;
    for (final show in store.showsIn(from.id)) {
      await store.linkShowToFolder(show.id, into.id);
    }
    for (final episode in store.episodesIn(from.id)) {
      await store.linkEpisodeToFolder(episode.id, into.id);
    }
    for (final child in store.children(from.id)) {
      final same = find(store.children(into.id), child.name, atRoot: false);
      if (same != null) {
        await mergeInto(store, child, same);
      } else {
        child
          ..parentId = into.id
          ..sortOrder = store.children(into.id).length;
        await store.saveFolder(child);
      }
    }
    // 置き場としてのピン（お気に入りに留めたもの）を移す。先に外しておくと、消すときに⭐️が外れない。
    for (final pin in store.pinsOfHost(from.id)) {
      if (!store.pinsOfHost(into.id).any((p) => p.targetId == pin.targetId) &&
          pin.targetId != into.id) {
        await store.addPin(hostId: into.id, targetId: pin.targetId);
      }
      await store.removePins(hostId: from.id, targetId: pin.targetId);
    }
    // 留められる側としてのピンを移す。
    for (final pin in store.pinsToTarget(from.id)) {
      if (pin.hostId != into.id &&
          !store.pinsOfHost(pin.hostId).any((p) => p.targetId == into.id)) {
        await store.addPin(hostId: pin.hostId, targetId: into.id);
      }
      await store.removePins(hostId: pin.hostId, targetId: from.id);
    }
    if (from.isFavorite && !into.isFavorite) into.isFavorite = true;
    if (from.isFavoriteRoot) into.isFavoriteRoot = true;
    await store.saveFolder(into);
    await store.deleteFolder(from.id);
  }

  /// 起動時の片付け: ルートの既定フォルダが種類ごとに2つ以上あれば、1つにまとめる。
  /// 残したものの名前に「 (n)」が付いていて、外しても他とぶつからなければ外す。
  /// まとめたフォルダの数を返す。
  static Future<int> mergeDuplicateDefaultFolders(LibraryStore store) async {
    var merged = 0;
    for (final kind in DefaultFolderKind.values) {
      final same = store.rootFolders.where((f) => kindOf(f) == kind).toList();
      if (same.length < 2) continue;
      final keep = _preferred(same)!;
      for (final other in same) {
        if (other.id == keep.id) continue;
        await mergeInto(store, other, keep);
        merged++;
      }
      final base = baseName(keep.name);
      if (base != keep.name &&
          !store.rootFolders.any((f) => f.id != keep.id && f.name == base)) {
        keep.name = base;
        await store.saveFolder(keep);
      }
    }
    return merged;
  }
}
