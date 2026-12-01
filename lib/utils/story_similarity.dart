/// 두 기사 제목이 '같은 소식'인지 본다.
///
/// 여러 언론사가 같은 일을 각자 보도하면 제목은 조금씩 다르다. 예:
///   KBS    '[속보] 이 대통령 "가석방 없는 무기형 도입 신속 추진"'
///   중앙일보 '[속보] 李대통령 "흉악범 영구격리 \'가석방 없는 무기형\' 신속 추진"'
/// 키워드 알림이 이런 기사마다 따로 오지 않게 하려고 쓴다 (목록에는 모두 남긴다).
///
/// 방법: 머리말([속보], (종합) 등)과 기호·공백을 지운 뒤 두 글자씩 쪼갠 조각이
/// 짧은 쪽 제목의 60% 이상 겹치고, 겹친 조각이 [minShared]개 이상이면 같은 소식으로 본다.
/// 조각 수 하한은 짧은 제목끼리 우연히 겹치는 경우('코스피 2% 상승 마감' vs
/// '코스닥 2% 상승 마감')를 막기 위해서다.
/// 기준값은 2026-12-01 실제 피드 1,300여 건으로 맞췄다: 50%·8개로는
/// '김성제 의왕시장 송치'와 '우상호 도지사 송치'처럼 다른 사람 기사가 묶였다.
/// 다른 소식을 묶어 알림을 놓치는 쪽이 더 나쁘므로 엄격하게 둔다.
bool isSameStory(
  String a,
  String b, {
  double minOverlap = 0.6,
  int minShared = 9,
}) {
  final ga = titleBigrams(a);
  final gb = titleBigrams(b);
  if (ga.isEmpty || gb.isEmpty) return false;
  final shared = ga.intersection(gb).length;
  if (shared < minShared) return false;
  final smaller = ga.length < gb.length ? ga.length : gb.length;
  return shared / smaller >= minOverlap;
}

/// 제목을 비교용으로 다듬어 두 글자 조각 집합으로 만든다.
Set<String> titleBigrams(String title) {
  final text = normalizeTitle(title);
  final runes = text.runes.toList();
  final grams = <String>{};
  for (var i = 0; i + 1 < runes.length; i++) {
    grams.add(String.fromCharCodes(runes.sublist(i, i + 2)));
  }
  return grams;
}

/// [속보]·[단독]·(종합)·<사진> 같은 꾸밈과 기호·공백을 지우고 소문자로 바꾼다.
/// 한자 '李'처럼 언론사마다 다르게 쓰는 표기는 그대로 둔다 (나머지 조각으로 충분히 겹친다).
String normalizeTitle(String title) {
  var t = title.toLowerCase();
  t = t.replaceAll(
    RegExp(r'\[[^\]]*\]|【[^】]*】|<[^>]*>|\((종합|속보|단독|1보|2보|3보|사진|영상|상보)[^)]*\)'),
    ' ',
  );
  // 글자(한글·한자·영문)와 숫자만 남긴다.
  t = t.replaceAll(RegExp(r'[^0-9a-z가-힣一-鿿]'), '');
  return t;
}
