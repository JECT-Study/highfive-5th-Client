import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';

/// Figma 공고 상세(1958:19035) 예시 값. 상태만 바꿔 세 화면(내 공고·타 팀·마감)을 만든다.
RecruitPostDetail recruitPostDetailSample({
  int recruitPostId = 5,
  bool closed = false,
  bool favorite = false,
  bool mine = false,
  bool? canInquire,
  bool isFixture = false,
  String deadline = '2026-12-31',
}) => RecruitPostDetail(
  recruitPostId: recruitPostId,
  closed: closed,
  deadline: deadline,
  careerLevel: RecruitCareerLevel.oneToThreeYears,
  teamTypes: const [
    RecruitTeamType.firstPerformance,
    RecruitTeamType.active,
    RecruitTeamType.experienced,
  ],
  description: '홍대 놀이터에서 4팀이 함께하는 락 공연을 준비해요.\n셋리스트는 팀별 30분 정도로 생각하고 있어요.',
  joinedTeamCount: 2,
  recruitTeamCount: 3,
  concert: const RecruitPostConcert(
    concertId: 12,
    title: '소음공장 합동공연',
    genres: ['록', '인디'],
    performDate: '2026-10-12',
    startTime: '19:00:00',
    endTime: '21:00:00',
    place: '홍대 놀이터',
    address: '서울 마포구 와우산로 00 지하 1층',
    region: '서울 마포구',
    rentalFee: 600000,
  ),
  teams: const [
    RecruitPostTeam(bandId: 1, name: '소음공장', host: true),
    RecruitPostTeam(bandId: 2, name: '오프비트', host: false),
  ],
  favorite: favorite,
  mine: mine,
  canInquire: canInquire ?? !closed,
  isFixture: isFixture,
);
