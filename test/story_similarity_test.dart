import 'package:flutter_test/flutter_test.dart';
import 'package:news_alarm/utils/story_similarity.dart';

void main() {
  test('언론사마다 다르게 쓴 같은 소식은 같은 소식으로 본다', () {
    expect(
      isSameStory(
        '[속보] 이 대통령 “가석방 없는 무기형 도입 신속 추진”',
        '[속보] 李대통령 “흉악범 영구격리 ‘가석방 없는 무기형’ 신속 추진”',
      ),
      isTrue,
    );
    expect(
      isSameStory(
        '11월 무역수지 486억달러 흑자…3개월 연속 400억달러대',
        '[속보] 11월 무역수지 486억달러 흑자…3개월 연속 400억달러↑(종합)',
      ),
      isTrue,
    );
  });

  test('다른 소식은 묶지 않는다', () {
    expect(
      isSameStory(
        '[속보] 한덕수 ‘재판관 미임명’ 1심 징역 3년…“내란 청산 방해”',
        '[속보] 이 대통령 “가석방 없는 무기형 도입 신속 추진”',
      ),
      isFalse,
    );
    // 짧은 제목끼리 우연히 겹치는 경우.
    expect(isSameStory('코스피 2% 상승 마감', '코스닥 2% 상승 마감'), isFalse);
    expect(
      isSameStory(
        '[속보] 오전 7시30분 기준 ‘강릉 산불’ 진화율 50%',
        '[속보] 법관회의 ‘사법부 독립’ 안건 현장발의…논의 시작',
      ),
      isFalse,
    );
  });

  test('머리말과 기호는 비교에서 뺀다', () {
    expect(normalizeTitle('[속보] 코스피, 2% ↑(종합)'), '코스피2');
  });
}
