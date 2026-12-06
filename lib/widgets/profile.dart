import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/mock_data.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/auth_view_model.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context) {
    // v8 GET me 응답(이메일·닉네임·가입일) 표시 (ProfileScreen이 member가 있을 때만 그림)
    // 프로필 수정 후 AuthViewModel.member가 바뀌면 바로 새 값으로 보임
    final member = context.watch<AuthViewModel>().member;
    if (member == null) return const SizedBox.shrink();
    return Column(
      children: [
        // 사진은 기존 디자인 예시 (GET me 응답에 없음)
        Container(
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.violet,
          ),
          child: ClipOval(
            child: Image.asset(
              profileImage,
              width: 124,
              height: 124,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          member.nickname,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          formatJoinedDate(member.createdAt),
          style: const TextStyle(fontSize: 13, color: AppColors.gray),
        ),
        const SizedBox(height: 4),
        Text(
          member.email,
          style: const TextStyle(fontSize: 13, color: AppColors.gray),
        ),
      ],
    );
  }
}

/// 가입일 → "2026.10.10 가입" (기기 시간대 기준 날짜)
String formatJoinedDate(DateTime createdAt) {
  final local = createdAt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}.${two(local.month)}.${two(local.day)} 가입';
}

class ProfileStats extends StatelessWidget {
  const ProfileStats({super.key});

  @override
  Widget build(BuildContext context) {
    // 시안: 화면 좌우 16 여백 안에 카드 3개, 카드 사이 8
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < profileStats.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: StatItem(
              label: profileStats[i].label,
              value: profileStats[i].value,
            ),
          ),
        ],
      ],
    );
  }
}

class FavoriteGenres extends StatelessWidget {
  const FavoriteGenres({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '선호하는 장르',
          style: TextStyle(
            fontSize: 18,
            color: AppColors.black,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: favoriteGenres.map((genre) {
            // 시안: 높이 33의 연보라 알약 모양
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.lightViolet,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Text(
                genre,
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.violet,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class EditProfileButton extends StatelessWidget {
  const EditProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    // 내 정보를 불러온 뒤에만 켬 (이메일·현재 닉네임이 있어야 수정 화면을 채울 수 있음)
    final hasMember = context.select<AuthViewModel, bool>(
      (a) => a.member != null,
    );
    // 시안: 128×40, 보라 테두리, 그림자 없음
    return SizedBox(
      width: 128,
      height: 40,
      child: OutlinedButton(
        onPressed: hasMember ? () => context.push('/my/profile/edit') : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.violet,
          backgroundColor: AppColors.white,
          padding: EdgeInsets.zero,
          side: const BorderSide(color: AppColors.violet, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          '프로필 수정',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class StatItem extends StatelessWidget {
  const StatItem({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 시안: 높이 86, 배경은 화면과 같은 색 + 연보라 테두리
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lightViolet),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.titleLarge.copyWith(
              color: AppColors.violet,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
