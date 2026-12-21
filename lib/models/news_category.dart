enum NewsCategory {
  general,
  technology,
  sports,
  entertainment,
  business,
  health,
  politics,
  // Added at the end so existing /home/<index> routes keep their meaning.
  forYou,
  trending;

  /// Personalised and story-ranked feeds (not plain categories).
  bool get isSmart => this == forYou || this == trending;

  static NewsCategory fromIndex(int index) {
    if (index < 0 || index >= NewsCategory.values.length) return general;
    return NewsCategory.values[index];
  }
}

