import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/broadcast.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'anime.freezed.dart';
part 'anime.g.dart';

Object? _readStartYear(Map<dynamic, dynamic> json, String key) {
  final stored = json[key];
  if (stored is int) return stored;
  final date = json['start_date'];
  if (date is String && date.length >= 4) {
    final year = int.tryParse(date.substring(0, 4));
    if (year != null) return year;
  }
  final season = json['start_season'];
  return season is Map ? season['year'] : null;
}

@freezed
sealed class Anime with _$Anime {
  const factory({
    required int id,
    required String title,
    @JsonKey(name: 'main_picture') MainPicture? mainPicture,
    double? mean,
    int? rank,
    int? popularity,
    @JsonKey(name: 'num_episodes') int? numEpisodes,
    String? status,
    String? rating,
    @JsonKey(name: 'media_type') String? mediaType,
    Broadcast? broadcast,
    @JsonKey(name: 'alternative_titles') AlternativeTitles? alternativeTitles,
    @Default([]) List<Genre> genres,
    @JsonKey(name: 'my_list_status') MyListStatus? myListStatus,
    @JsonKey(name: 'start_year', readValue: _readStartYear) int? startYear,
  }) = _Anime;

  factory fromJson(Map<String, dynamic> json) => _$AnimeFromJson(json);
}

@freezed
sealed class MainPicture with _$MainPicture {
  const factory({String? medium, String? large}) = _MainPicture;

  factory fromJson(Map<String, dynamic> json) => _$MainPictureFromJson(json);
}

@freezed
sealed class AlternativeTitles with _$AlternativeTitles {
  const factory({String? en, String? ja, @Default([]) List<String> synonyms}) =
      _AlternativeTitles;

  factory fromJson(Map<String, dynamic> json) =>
      _$AlternativeTitlesFromJson(json);
}
