import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';
import 'package:radiozeit/data/api/repository.dart';
import 'package:radiozeit/data/api/response/city_list_response.dart';
import 'package:radiozeit/data/api/response/epg_response_response.dart';
import 'package:radiozeit/data/api/response/radio_list_response.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/data/model/radio_program.dart';
import 'package:radiozeit/features/location/model/location_city.dart';


class RadioListSearchCubit extends Cubit<RadioListSearchState> {
  final Repository repo = Repository.getInstance();

  CancelToken? loadRadio;
  CancelToken? loadCity;
  CancelToken? loadPrograms;
  RadioListSearchCubit() : super(const RadioListSearchState.init());


  @override
  close() async {
    loadRadio?.cancel();
    loadCity?.cancel();
    loadPrograms?.cancel();
    await super.close();
  }

  /// Each keystroke cancels the requests of the previous one. A cancelled
  /// request still resolves, as a failure, after the new query has already
  /// flagged its section as loading — so cancellation must not touch the
  /// loading flags, or the shimmer dies and stale rows sit there until the
  /// new answer lands.
  search(String query) {
    if(state.query == query) return;

    emit(state.copyWith(query: query));
    loadRadio?.cancel();
    loadCity?.cancel();
    loadPrograms?.cancel();

    if(query.length < 3) {
      emit(state.copyWith(
          cities: [],
          radios: [],
          programs: [],
          isCityNotFound: false,
          isRadioNotFound: false,
          isProgramNotFound: false,
          isLoadingRadio: false,
          isLoadingCity: false,
          isLoadingPrograms: false,
      ));
    } else {
      _loadRadioList(query);
      _loadCities(query);
      _loadPrograms(query);
    }
  }

  _loadRadioList(String query) async {
    emit(state.copyWith(
        isLoadingRadio: true,
        isRadioNotFound:false
    ));
    loadRadio = CancelToken();
    final RadioListResponse resp;
    try {
      resp = await repo.loadRadioList(query:query,cancel:loadRadio);
    } catch (e) {
      _failed(isLoadingRadio: false, radios: []);
      return;
    }
    if(resp.success) {
      emit(state.copyWith(
          isLoadingRadio: false,
          isRadioNotFound:  resp.radioList.isEmpty,
          radios: resp.radioList
      ));
    } else if (!resp.isCanceled) {
      _failed(isLoadingRadio: false, radios: []);
    }
  }

  /// A real failure (offline, server error, an exception the repository let
  /// through): the previous query's rows must not pass for this query's
  /// answer, so they go; whether anything matches is unknown, so the section
  /// stays blank rather than claiming "not found". Skipped once closed, as the
  /// throw may arrive after the page is gone.
  void _failed({
    bool? isLoadingRadio,
    bool? isLoadingPrograms,
    bool? isLoadingCity,
    List<AppRadio>? radios,
    List<RadioEpg>? programs,
    List<LocationCity>? cities,
  }) {
    if (isClosed) return;
    emit(state.copyWith(
      isLoadingRadio: isLoadingRadio,
      isLoadingPrograms: isLoadingPrograms,
      isLoadingCity: isLoadingCity,
      radios: radios,
      programs: programs,
      cities: cities,
    ));
  }



  /// Time window matching TimeLineCubit._lookbackDays.
  static const int _lookbackDays = 7;

  _loadPrograms(String query) async {
    emit(state.copyWith(
        isLoadingPrograms: true,
        isProgramNotFound: false,
    ));
    loadPrograms = CancelToken();
    final now = DateTime.now();
    final EpgResponseResponse resp;
    try {
      resp = await repo.searchEpg(
        query: query,
        from: now.subtract(const Duration(days: _lookbackDays)),
        to: now.add(const Duration(days: _lookbackDays)),
        cancelToken: loadPrograms,
      );
    } catch (e) {
      _failed(isLoadingPrograms: false, programs: []);
      return;
    }
    if(resp.success) {
      emit(state.copyWith(
          isLoadingPrograms: false,
          isProgramNotFound: resp.list.isEmpty,
          programs: resp.list,
      ));
    } else if (!resp.isCanceled) {
      _failed(isLoadingPrograms: false, programs: []);
    }
  }

  _loadCities(String query) async {
    emit(state.copyWith(
        isLoadingCity: true,
        isCityNotFound: false,
    ));
    loadCity = CancelToken();
    final CityListResponse resp;
    try {
      resp = await repo.loadCityList(query:query,cancel:loadCity);
    } catch (e) {
      _failed(isLoadingCity: false, cities: []);
      return;
    }
    if(resp.success) {
      emit(state.copyWith(
          isLoadingCity: false,
          isCityNotFound: resp.cityList.isEmpty,
          cities: resp.cityList
      ));
    } else if (!resp.isCanceled) {
      _failed(isLoadingCity: false, cities: []);
    }
  }
}

class RadioListSearchState {
  final List<LocationCity> cities;
  final List<AppRadio> radios;
  final List<RadioEpg> programs;
  final bool isLoadingRadio;
  final bool isRadioNotFound;
  final bool isCityNotFound;
  final bool isProgramNotFound;
  final bool isLoadingCity;
  final bool isLoadingPrograms;
  final String query;

  const RadioListSearchState({
    required this.cities,
    required this.radios,
    required this.programs,
    required this.isLoadingRadio,
    required this.isLoadingCity,
    required this.isLoadingPrograms,
    required this.query,
    required this.isRadioNotFound,
    required this.isCityNotFound,
    required this.isProgramNotFound,
  });

  const RadioListSearchState.init({
    this.cities = const [],
    this.radios = const [],
    this.programs = const [],
    this.isLoadingRadio = false,
    this.isLoadingCity = false,
    this.isLoadingPrograms = false,
    this.isCityNotFound = false,
    this.isRadioNotFound = false,
    this.isProgramNotFound = false,
    this.query = "",
  });

  RadioListSearchState copyWith({
    List<LocationCity>? cities,
    List<AppRadio>? radios,
    List<RadioEpg>? programs,
    bool? isLoadingRadio,
    bool? isRadioNotFound,
    bool? isCityNotFound,
    bool? isProgramNotFound,
    bool? isLoadingCity,
    bool? isLoadingPrograms,
    String? query,
  }) {
    return RadioListSearchState(
      cities: cities ?? this.cities,
      radios: radios ?? this.radios,
      programs: programs ?? this.programs,
      isLoadingRadio: isLoadingRadio ?? this.isLoadingRadio,
      isRadioNotFound: isRadioNotFound ?? this.isRadioNotFound,
      isCityNotFound: isCityNotFound ?? this.isCityNotFound,
      isProgramNotFound: isProgramNotFound ?? this.isProgramNotFound,
      isLoadingCity: isLoadingCity ?? this.isLoadingCity,
      isLoadingPrograms: isLoadingPrograms ?? this.isLoadingPrograms,
      query: query ?? this.query,
    );
  }
}
