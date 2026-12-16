enum SplashScene {
  orbit,
  sunrise,
  rest,
  wink;

  static SplashScene forLaunch({
    required DateTime now,
    required bool firstLaunch,
  }) {
    if (firstLaunch) return wink;
    return switch (now.hour) {
      >= 5 && < 12 => sunrise,
      >= 12 && < 20 => orbit,
      _ => rest,
    };
  }
}
