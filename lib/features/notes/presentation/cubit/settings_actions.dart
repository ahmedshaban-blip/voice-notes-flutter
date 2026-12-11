part of 'notes_cubit.dart';

mixin _SettingsActions on Cubit<NotesState>, _Selectors {
  void _scheduleSave({bool immediately = false});
  void setLocale(String localeId) {
    if (state.settings.localeId == localeId) return;
    emit(state.copyWith(settings: state.settings.copyWith(localeId: localeId)));
    _scheduleSave(immediately: true);
  }

  /// The interface language, or null to follow the phone.
  Locale? get uiLocale => switch (state.settings.uiLanguageName) {
        'ar' => const Locale('ar'),
        'en' => const Locale('en'),
        _ => null,
      };

  void setUiLanguage(String name) {
    if (state.settings.uiLanguageName == name) return;
    emit(state.copyWith(
      settings: state.settings.copyWith(uiLanguageName: name),
    ));
    _scheduleSave(immediately: true);
  }

  void setThemeMode(ThemeMode mode) {
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    if (state.settings.themeModeName == name) return;
    emit(state.copyWith(
      settings: state.settings.copyWith(themeModeName: name),
    ));
    _scheduleSave(immediately: true);
  }

  ThemeMode get themeMode => switch (state.settings.themeModeName) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
}
