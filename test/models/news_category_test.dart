import 'package:blyft/models/news_category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('existing route indices keep their meaning', () {
    expect(NewsCategory.fromIndex(0), NewsCategory.general);
    expect(NewsCategory.fromIndex(6), NewsCategory.politics);
    expect(NewsCategory.fromIndex(NewsCategory.forYou.index), NewsCategory.forYou);
  });

  test('out-of-range index falls back to general', () {
    expect(NewsCategory.fromIndex(99), NewsCategory.general);
    expect(NewsCategory.fromIndex(-1), NewsCategory.general);
  });

  test('smart feeds', () {
    expect(NewsCategory.forYou.isSmart, isTrue);
    expect(NewsCategory.trending.isSmart, isTrue);
    expect(NewsCategory.sports.isSmart, isFalse);
  });
}
